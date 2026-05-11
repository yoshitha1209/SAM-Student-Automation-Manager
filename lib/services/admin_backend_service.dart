import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:excel/excel.dart';

class BulkRowResult {
  const BulkRowResult({
    required this.email,
    required this.status,
    this.error,
    this.code,
  });

  final String email;
  final String status;
  final String? error;
  final String? code;
}

class BulkUploadResult {
  const BulkUploadResult({
    required this.total,
    required this.created,
    required this.failed,
    required this.rows,
  });

  final int total;
  final int created;
  final int failed;
  final List<BulkRowResult> rows;
}

/// Admin operations implemented ONLY with Firebase Authentication + Firestore.
///
/// Important: `createUserWithEmailAndPassword()` automatically signs in the newly created
/// user. This class signs the new user out and signs back in as the admin.
class AdminBackendService {
  static String formatAuthError(Object e) {
    if (e is FirebaseAuthException) {
      return '${e.code} — ${e.message ?? e.code}';
    }
    return e.toString();
  }

  /// Creates a user and writes the profile to Firestore.
  ///
  /// REQUIRED workaround:
  /// - When calling `createUserWithEmailAndPassword`, Firebase switches the current user
  ///   to the newly created user.
  /// - We sign out the newly created user and sign back in as the original admin.
  ///
  /// NOTE: `adminPassword` MUST come from the UI (cannot be read from Firebase).
  Future<void> createUser({
    required String name,
    required String email,
    required String password,
    required List<String> roles,
    required List<String> classIds,
    required String section,
    String? mentorId,
    String? facultyId,
    required String adminPassword,
  }) async {
    final currentAdmin = FirebaseAuth.instance.currentUser;
    final adminEmail = currentAdmin?.email;
    final adminPasswordToUse = adminPassword;

    if (adminEmail == null || adminEmail.isEmpty) {
      throw StateError('Admin is not signed in.');
    }
    if (adminPasswordToUse.isEmpty) {
      throw ArgumentError('adminPassword is required to sign back in as admin.');
    }

    // Step 2: Create new user (auto-signs into newly created user).
    await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    // Step 3: Store Firestore profile for the created user.
    final docData = <String, dynamic>{
      'name': name,
      'roles': roles,
      'classIds': classIds,
      'section': section,
    };
    if (mentorId != null && mentorId.trim().isNotEmpty) {
      docData['mentorId'] = mentorId.trim();
    }
    if (facultyId != null && facultyId.trim().isNotEmpty) {
      docData['facultyId'] = facultyId.trim();
    }

    await FirebaseFirestore.instance.collection('users').doc(email).set(
          docData,
        );

    // Step 4: Sign out newly created user.
    await FirebaseAuth.instance.signOut();

    // Step 5: Log back in as admin.
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: adminEmail,
      password: adminPasswordToUse,
    );
  }

  Future<BulkUploadResult> bulkCreateUsers(
    List<int> excelBytes, {
    required String adminPassword,
  }) async {
    final excel = Excel.decodeBytes(excelBytes);
    final sheet = excel.tables['Sheet1'] ?? excel.tables.values.first;
    if (sheet.rows.isEmpty) {
      return const BulkUploadResult(
        total: 0,
        created: 0,
        failed: 0,
        rows: [],
      );
    }

    // Map `headerName -> columnIndex` for robust parsing.
    final headerCells = sheet.rows[0];
    final headerToIndex = <String, int>{};
    for (var col = 0; col < headerCells.length; col++) {
      final header = headerCells[col]?.value.toString().trim().toLowerCase();
      if (header != null && header.isNotEmpty) {
        headerToIndex[header] = col;
      }
    }

    final results = <BulkRowResult>[];
    var created = 0;
    var failed = 0;

    for (var rowIndex = 1; rowIndex < sheet.rows.length; rowIndex++) {
      final row = sheet.rows[rowIndex];

      String cellString(String header) {
        final idx = headerToIndex[header.toLowerCase()];
        if (idx == null || idx < 0 || idx >= row.length) return '';
        return row[idx]?.value.toString().trim() ?? '';
      }

      final email = cellString('email');
      final password = cellString('password');
      final name = cellString('name');
      final rolesRaw = cellString('roles');
      final classIdsRaw = cellString('classIds');
      final section = cellString('section');
      final mentorId = cellString('mentorId');
      final facultyId = cellString('facultyId');

      if (email.isEmpty && password.isEmpty) continue;

      try {
        final roles = rolesRaw
            .split(',')
            .map((e) => e.trim().toLowerCase())
            .where((e) => e.isNotEmpty)
            .map((r) => r == 'advisor' ? 'fa' : r)
            .toList();

        final classIds = classIdsRaw
            .split(',')
            .map((e) => e.trim().toUpperCase())
            .where((e) => e.isNotEmpty)
            .toList();

        await createUser(
          name: name,
          email: email,
          password: password,
          roles: roles,
          classIds: classIds,
          section: section,
          mentorId: mentorId.isEmpty ? null : mentorId,
          facultyId: facultyId.isEmpty ? null : facultyId,
          adminPassword: adminPassword,
        );

        created++;
        results.add(BulkRowResult(email: email, status: 'created'));
      } catch (e) {
        failed++;
        results.add(
          BulkRowResult(
            email: email,
            status: 'failed',
            error: formatAuthError(e),
          ),
        );
      }
    }

    final total = results.length;
    return BulkUploadResult(
      total: total,
      created: created,
      failed: failed,
      rows: results,
    );
  }

  Future<void> assignUserClasses({
    required String email,
    required List<String> classIds,
  }) async {
    await FirebaseFirestore.instance.collection('users').doc(email).set(
          {'classIds': classIds},
          SetOptions(merge: true),
        );
  }

  Future<void> assignMentorToClasses({
    required String email,
    required List<String> classIds,
  }) async {
    await FirebaseFirestore.instance.collection('users').doc(email).set(
          {'classIds': classIds},
          SetOptions(merge: true),
        );
  }

  Future<void> assignFaToClass({
    required String email,
    required String classId,
  }) async {
    final doc = FirebaseFirestore.instance.collection('users').doc(email);
    final snap = await doc.get();
    final current = (snap.data()?['classIds'] as List?)
            ?.map((e) => e.toString().trim().toUpperCase())
            .where((e) => e.isNotEmpty)
            .toList() ??
        <String>[];
    final next = {...current, classId.trim().toUpperCase()}.toList()..sort();

    await doc.set({'classIds': next}, SetOptions(merge: true));
  }
}
