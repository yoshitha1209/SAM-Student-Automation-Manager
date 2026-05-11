const admin = require("firebase-admin");
const functions = require("firebase-functions");
const logger = require("firebase-functions/logger");
const XLSX = require("xlsx");

admin.initializeApp();
const db = admin.firestore();

const ROLES = new Set(["student", "cr", "mentor", "fa", "admin"]);

function normalizeEmail(email) {
  return String(email || "").trim().toLowerCase();
}

function normalizeRoles(value) {
  let roles = [];
  if (Array.isArray(value)) {
    roles = value;
  } else if (typeof value === "string") {
    roles = value.split(",").map((r) => r.trim());
  }

  const normalized = [...new Set(
    roles
      .map((r) => String(r).trim().toLowerCase())
      .filter(Boolean)
      .map((r) => (r === "advisor" ? "fa" : r)),
  )];

  for (const role of normalized) {
    if (!ROLES.has(role)) {
      throw new functions.https.HttpsError(
        "invalid-argument",
        `Unsupported role: ${role}`,
      );
    }
  }
  return normalized;
}

function normalizeClassIds(value) {
  let classIds = [];
  if (Array.isArray(value)) {
    classIds = value;
  } else if (typeof value === "string") {
    classIds = value.split(",").map((c) => c.trim());
  }

  return [...new Set(classIds.map((c) => String(c).trim().toUpperCase()).filter(Boolean))];
}

function normalizeOptionalId(value) {
  const s = String(value || "").trim();
  return s || "";
}

async function getCallerProfile(context) {
  const email = normalizeEmail(context.auth?.token?.email);
  if (!context.auth || !email) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "Authentication required.",
    );
  }

  const snap = await db.collection("users").doc(email).get();
  if (!snap.exists) {
    throw new functions.https.HttpsError(
      "permission-denied",
      "Caller profile not found in users collection.",
    );
  }

  const data = snap.data() || {};
  const roles = normalizeRoles(data.roles || []);
  return {email, roles};
}

async function assertAdmin(context) {
  const caller = await getCallerProfile(context);
  if (!caller.roles.includes("admin")) {
    throw new functions.https.HttpsError(
      "permission-denied",
      "Admin role required.",
    );
  }
  return caller;
}

function validateUserPayload(payload) {
  const email = normalizeEmail(payload.email);
  const password = String(payload.password || "");
  const name = String(payload.name || "").trim();
  const roles = normalizeRoles(payload.roles || []);
  const classIds = normalizeClassIds(payload.classIds || []);
  const section = String(payload.section || "").trim();
  const mentorId = normalizeOptionalId(payload.mentorId);
  const facultyId = normalizeOptionalId(payload.facultyId);

  if (!email) {
    throw new functions.https.HttpsError("invalid-argument", "email is required");
  }
  if (!password || password.length < 6) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "password is required and must be at least 6 characters",
    );
  }
  if (!name) {
    throw new functions.https.HttpsError("invalid-argument", "name is required");
  }
  if (roles.length === 0) {
    throw new functions.https.HttpsError("invalid-argument", "roles is required");
  }

  const onlyAdmin = roles.length === 1 && roles[0] === "admin";
  if (onlyAdmin) {
    // Admin profile: empty classIds array, optional section/ids
  } else if (roles.includes("student") && classIds.length === 0) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "student must have at least one classId",
    );
  } else if (
    (roles.includes("mentor") || roles.includes("fa")) &&
    !roles.includes("student") &&
    classIds.length === 0
  ) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "mentor/fa must have at least one classId",
    );
  }

  return {
    email,
    password,
    profile: {
      name,
      roles,
      classIds,
      section,
      mentorId,
      facultyId,
    },
  };
}

/**
 * Allowed Firestore user fields only (plus server timestamps).
 */
function buildUserFirestoreData(profile) {
  const data = {
    name: profile.name,
    roles: profile.roles,
    classIds: profile.classIds,
    section: profile.section || "",
  };
  if (profile.mentorId) {
    data.mentorId = profile.mentorId;
  }
  if (profile.facultyId) {
    data.facultyId = profile.facultyId;
  }
  return data;
}

exports.createUserByAdmin = functions.https.onCall(async (data, context) => {
  await assertAdmin(context);
  let validated;
  try {
    validated = validateUserPayload(data || {});
  } catch (e) {
    logger.error("createUserByAdmin validation failed", {error: String(e), data});
    throw e;
  }
  const {email, password, profile} = validated;

  let authRecord;
  try {
    authRecord = await admin.auth().createUser({
      email,
      password,
      displayName: profile.name,
    });
  } catch (error) {
    logger.error("createUserByAdmin auth createUser", {email, error: error.code || error});
    if (error.code !== "auth/email-already-exists") {
      throw error;
    }
    authRecord = await admin.auth().getUserByEmail(email);
  }

  try {
    await db.collection("users").doc(email).set({
      ...buildUserFirestoreData(profile),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    }, {merge: true});
  } catch (error) {
    logger.error("createUserByAdmin firestore set", {email, error: String(error)});
    throw new functions.https.HttpsError(
      "internal",
      "Failed to write user profile",
      {originalError: String(error)},
    );
  }

  return {
    ok: true,
    uid: authRecord.uid,
    email,
  };
});

function parseUsersFromBase64Excel(base64File) {
  const buffer = Buffer.from(String(base64File || ""), "base64");
  const workbook = XLSX.read(buffer, {type: "buffer"});
  const firstSheetName = workbook.SheetNames[0];
  if (!firstSheetName) {
    throw new functions.https.HttpsError("invalid-argument", "Excel has no sheets.");
  }

  const rows = XLSX.utils.sheet_to_json(workbook.Sheets[firstSheetName], {
    defval: "",
    raw: false,
  });

  return rows.map((row) => ({
    name: row.name,
    email: row.email,
    password: row.password,
    roles: row.roles,
    classIds: row.classIds,
    section: row.section,
    mentorId: row.mentorId,
    facultyId: row.facultyId,
  }));
}

exports.bulkCreateUsersByAdmin = functions.https.onCall(async (data, context) => {
  await assertAdmin(context);

  const rows = parseUsersFromBase64Excel(data?.excelBase64);
  if (rows.length === 0) {
    throw new functions.https.HttpsError("invalid-argument", "Excel has no data rows.");
  }

  const results = [];
  for (const row of rows) {
    const rowEmail = normalizeEmail(row.email);
    try {
      if (!row.email || String(row.email).trim() === "") {
        throw new Error("Missing email");
      }
      if (!row.password || String(row.password).trim() === "") {
        throw new Error("Missing password");
      }

      const {email, password, profile} = validateUserPayload(row);

      try {
        await admin.auth().createUser({
          email,
          password,
          displayName: profile.name,
        });
      } catch (error) {
        logger.warn("bulkCreateUsers auth", {email, code: error.code});
        if (error.code !== "auth/email-already-exists") {
          throw error;
        }
      }

      await db.collection("users").doc(email).set({
        ...buildUserFirestoreData(profile),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      }, {merge: true});

      results.push({email, status: "created"});
    } catch (error) {
      const code = error.code || error.errorInfo?.code || "";
      const message = error.message || String(error);
      logger.error("bulkCreateUsers row failed", {
        email: rowEmail,
        code,
        message,
      });
      results.push({email: rowEmail || "(no email)", status: "failed", error: message, code});
    }
  }

  return {
    ok: true,
    total: rows.length,
    created: results.filter((r) => r.status === "created").length,
    failed: results.filter((r) => r.status === "failed").length,
    results,
  };
});

exports.assignUserClassesByAdmin = functions.https.onCall(async (data, context) => {
  await assertAdmin(context);

  const email = normalizeEmail(data?.email);
  const classIds = normalizeClassIds(data?.classIds);
  if (!email) {
    throw new functions.https.HttpsError("invalid-argument", "email is required");
  }

  await db.collection("users").doc(email).set({
    classIds,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});

  return {ok: true, email, classIds};
});

exports.assignMentorToClassesByAdmin = functions.https.onCall(async (data, context) => {
  await assertAdmin(context);

  const email = normalizeEmail(data?.email);
  const classIds = normalizeClassIds(data?.classIds);
  if (!email || classIds.length === 0) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "email and classIds are required",
    );
  }

  const userRef = db.collection("users").doc(email);
  const snap = await userRef.get();
  if (!snap.exists) {
    throw new functions.https.HttpsError("not-found", "User not found");
  }
  const currentRoles = normalizeRoles((snap.data() || {}).roles || []);
  if (!currentRoles.includes("mentor")) {
    throw new functions.https.HttpsError("failed-precondition", "User is not a mentor");
  }

  await userRef.set({
    classIds,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});

  for (const classId of classIds) {
    await db.collection("classes").doc(classId).set({
      mentorEmails: admin.firestore.FieldValue.arrayUnion(email),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, {merge: true});
  }

  return {ok: true, email, classIds};
});

exports.assignFaToClassByAdmin = functions.https.onCall(async (data, context) => {
  await assertAdmin(context);

  const email = normalizeEmail(data?.email);
  const classId = String(data?.classId || "").trim().toUpperCase();
  if (!email || !classId) {
    throw new functions.https.HttpsError("invalid-argument", "email and classId are required");
  }

  const userRef = db.collection("users").doc(email);
  const snap = await userRef.get();
  if (!snap.exists) {
    throw new functions.https.HttpsError("not-found", "User not found");
  }
  const currentRoles = normalizeRoles((snap.data() || {}).roles || []);
  if (!currentRoles.includes("fa")) {
    throw new functions.https.HttpsError("failed-precondition", "User is not FA");
  }

  const currentClassIds = normalizeClassIds((snap.data() || {}).classIds || []);
  await userRef.set({
    classIds: [...new Set([...currentClassIds, classId])],
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});

  await db.collection("classes").doc(classId).set({
    faEmail: email,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});

  return {ok: true, email, classId};
});

exports.assignCrByFa = functions.https.onCall(async (data, context) => {
  const caller = await getCallerProfile(context);
  if (!caller.roles.includes("fa")) {
    throw new functions.https.HttpsError("permission-denied", "FA role required.");
  }

  const studentEmail = normalizeEmail(data?.studentEmail);
  const classId = String(data?.classId || "").trim().toUpperCase();
  if (!studentEmail || !classId) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "studentEmail and classId are required",
    );
  }

  const classSnap = await db.collection("classes").doc(classId).get();
  const classData = classSnap.data() || {};
  if (normalizeEmail(classData.faEmail) !== caller.email) {
    throw new functions.https.HttpsError(
      "permission-denied",
      "You are not FA for this class.",
    );
  }

  const studentRef = db.collection("users").doc(studentEmail);
  const studentSnap = await studentRef.get();
  if (!studentSnap.exists) {
    throw new functions.https.HttpsError("not-found", "Student not found");
  }
  const studentData = studentSnap.data() || {};
  const studentRoles = normalizeRoles(studentData.roles || []);
  const studentClassIds = normalizeClassIds(studentData.classIds || []);
  if (!studentRoles.includes("student")) {
    throw new functions.https.HttpsError("failed-precondition", "Target is not a student");
  }
  if (!studentClassIds.includes(classId)) {
    throw new functions.https.HttpsError(
      "failed-precondition",
      "Student is not part of this class.",
    );
  }

  await studentRef.set({
    roles: [...new Set([...studentRoles, "cr"])],
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});

  await db.collection("classes").doc(classId).set({
    crEmails: admin.firestore.FieldValue.arrayUnion(studentEmail),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});

  return {ok: true, classId, studentEmail};
});
