# SAM – Firebase Backend Design

> Updated implementation note: the active production schema now uses `classIds` (array) and role `fa` (instead of `advisor`) to support multi-class assignment and consistent role handling across admin + Flutter clients.

## Overview

Scalable Firestore + Firebase Authentication backend for **SAM – Student Automation Manager** with role-based academic hierarchy and centralized admin control.

---

## 1. Firestore Collections Structure

### `users` (collection)

Document ID = **email** (ensures uniqueness).

| Field     | Type     | Required | Description                              |
|-----------|----------|----------|------------------------------------------|
| email     | string   | ✓        | Same as doc ID (redundant for queries)   |
| name      | string   | ✓        | Display name                             |
| roles     | array    | ✓        | `["student","cr"]` or `["mentor","fa"]`  |
| classId   | string?  | *        | Required for students; e.g. `23AIE-A`    |
| createdAt | timestamp| ✓        | Creation time                            |
| updatedAt | timestamp| ✓        | Last update                              |

**Role values:** `student`, `cr`, `mentor`, `advisor` (or `fa`), `admin`

**Examples:**
```
bl.en.u4aie23046@bl.students.amrita.edu → roles: ["student", "cr"], classId: "23AIE-A"
name@blr.amrita.edu                     → roles: ["mentor", "fa"], classId: null
admin@amrita.edu                        → roles: ["admin"], classId: null
```

---

### `classes` (collection)

Document ID = **classId** (e.g. `23AIE-A`).

| Field     | Type   | Required | Description                        |
|-----------|--------|----------|------------------------------------|
| classId   | string | ✓        | e.g. `23AIE-A`                     |
| batch     | string | ✓        | Year: `23`, `24`                   |
| branch    | string | ✓        | Branch: `AIE`, `CSE`               |
| section   | string | ✓        | Section: `A`, `B`                  |
| advisorId | string | ✓        | Faculty advisor email (one per class) |
| mentorIds | array  | ✓        | Mentor emails (many per class)     |
| crIds     | array  | ✓        | CR student emails (many per class) |
| createdAt | timestamp | ✓      | Creation time                      |
| updatedAt | timestamp | ✓      | Last update                        |

**Example:**
```json
{
  "classId": "23AIE-A",
  "batch": "23",
  "branch": "AIE",
  "section": "A",
  "advisorId": "advisor@blr.amrita.edu",
  "mentorIds": ["mentor1@blr.amrita.edu", "mentor2@blr.amrita.edu"],
  "crIds": ["bl.en.u4aie23046@bl.students.amrita.edu"],
  "createdAt": "<timestamp>",
  "updatedAt": "<timestamp>"
}
```

---

### `batches` (collection) – optional, for scalability

Document ID = batch year (e.g. `23`).

| Field   | Type   | Description              |
|---------|--------|--------------------------|
| batch   | string | e.g. `23`                |
| branches| array  | e.g. `["AIE","CSE","ECE"]` |

---

### `branches` (collection) – optional, for lookup

Document ID = branch code (e.g. `AIE`).

| Field | Type   | Description        |
|-------|--------|--------------------|
| name  | string | Full name          |
| code  | string | e.g. `AIE`         |

---

## 2. Academic Structure

### Class ID format: `{batch}{branch}-{section}`

Examples: `23AIE-A`, `23AIE-B`, `24CSE-A`

- **Batch:** 2-digit year (23 = 2023)
- **Branch:** Code (AIE, CSE, ECE, etc.)
- **Section:** A, B, C, etc.

### Constraints

- Each user has **exactly one** `classId` (students must have it; faculty may have it for context).
- Each class has:
  - **One** advisor (`advisorId`)
  - **Many** mentors (`mentorIds`)
  - **Many** CRs (`crIds`)

---

## 3. Role Hierarchy & Responsibilities

| Role     | Assigner      | Responsibilities                                |
|----------|---------------|-------------------------------------------------|
| **admin**| (first admin) | Add users, assign classes, assign advisors/mentors |
| **advisor** | Admin     | One per class; assigns CRs from that class      |
| **mentor**  | Admin     | Many per class; manages activities/events       |
| **cr**   | Advisor       | Class rep; assists class-level tasks            |
| **student**| Admin     | Member of a class; leave, events, etc.          |

---

## 4. Authorization Logic (Post-Login)

```
1. Authenticate with Firebase Auth (email/password)
2. If success → fetch users/{email}
3. If !doc.exists → signOut() immediately, deny access
4. Parse roles, classId
5. If roles empty or invalid → signOut(), deny access
6. Store UserProfile (email, name, roles, classId)
7. Route to dashboard based on highest/selected role
8. Enforce feature access by role + classId
```

---

## 5. Firestore Security Rules

See `firestore.rules` in the project root.

**Deploy rules:**
```bash
firebase deploy --only firestore
```

Summary:
- **users:** Read own doc if authenticated; write only by admin (enforce via Admin SDK/Cloud Functions).
- **classes:** Read by authenticated users; write only by admin.
- **batches/branches:** Read by authenticated; write by admin.

---

## 6. Scalability Best Practices

### Indexes
- Composite index: `users` where `classId == X` (for class rosters)
- Composite index: `classes` where `advisorId == X` (advisor’s classes)
- Composite index: `classes` where `mentorIds array-contains X`

### Denormalization
- Store `classId` on users to avoid joins for class-based queries.
- Store `advisorId`, `mentorIds`, `crIds` on classes for fast lookups.

### Pagination
- Use `startAfterDocument()` / `limit()` for class rosters and user lists.
- Use `QueryCursor` for large result sets.

### Subcollections (optional)
- `classes/{classId}/students` – student refs for very large classes.
- `classes/{classId}/events` – events per class.

### Cloud Functions (recommended)
- **createUser:** Admin triggers user creation in both Auth and Firestore.
- **assignClass:** Validate class exists and update user + class.
- **assignAdvisor/Mentor/CR:** Validate roles and update classes.
- Prevents client-side abuse and keeps auth/firestore in sync.

---

## 7. Data Flow

### Admin adds student
1. Create user in Firebase Auth (email/password).
2. Create/update `users/{email}` with `roles: ["student"]`, `classId`.
3. Add email to `classes/{classId}` student list if using subcollection.

### Admin assigns advisor
1. Ensure user has `advisor` (or `fa`) in roles.
2. Update `classes/{classId}.advisorId = email`.
3. Optionally set `users/{email}.classId` for context.

### Advisor assigns CR
1. Ensure student is in same class.
2. Add `cr` to student’s roles.
3. Add student email to `classes/{classId}.crIds`.

---

## 8. Sample Seed Data

### Create first admin (run once via Firebase Console or script)
```javascript
// Firebase Auth: Create user admin@amrita.edu with password
// Firestore users/admin@amrita.edu:
{
  "email": "admin@amrita.edu",
  "name": "System Admin",
  "roles": ["admin"],
  "createdAt": serverTimestamp(),
  "updatedAt": serverTimestamp()
}
```

### Create class
```javascript
// classes/23AIE-A
{
  "classId": "23AIE-A",
  "batch": "23",
  "branch": "AIE",
  "section": "A",
  "advisorId": "",
  "mentorIds": [],
  "crIds": [],
  "createdAt": serverTimestamp(),
  "updatedAt": serverTimestamp()
}
```

---

## 9. Flutter Integration

- Use `AuthService` for login and to load `UserProfile`.
- Use `UserProfile` (email, name, roles, classId) across the app.
- Gate features with `userProfile.roles.contains('admin')` etc.
- Filter data by `userProfile.classId` for class-scoped views.
