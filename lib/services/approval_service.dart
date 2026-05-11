import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/approval_request.dart';
import '../models/user_profile.dart';

class SelectedRequestFile {
  const SelectedRequestFile({
    required this.docType,
    required this.fileName,
    required this.bytes,
  });

  final String docType;
  final String fileName; // original name from device
  final Uint8List bytes;
}

class ApprovalService {
  ApprovalService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  // ── Required document slots per request type ──────────────────────────────
  static const Map<RequestType, List<String>> requiredDocTypes =
      <RequestType, List<String>>{
    RequestType.medicalLeave: ['Medical Certificate', 'Leave Application'],
    RequestType.od: ['Letter', 'Faculty Recommendation', 'Presentation Certificate'],
    RequestType.internship: ['Offer Letter', 'Student Letter', 'CIR Letter'],
    RequestType.projectPass: ['Student Letter', 'Internship Letter'],
    RequestType.hostelWithdrawal: [
      'Address Proof',
      'Parent Aadhar',
      'Student Letter',
      'Parent Letter',
    ],
    RequestType.others: [],
  };

  // ── File picker — PDF only, one file per docType ──────────────────────────
  /// Opens a native file picker restricted to PDF.
  /// Returns null if the user cancelled or picked a non-PDF.
  Future<SelectedRequestFile?> pickSinglePdf(String docType) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
      dialogTitle: 'Select PDF for $docType',
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    if (file.bytes == null || file.bytes!.isEmpty) return null;

    // Enforce PDF magic bytes (%PDF) as a second safety check.
    final magic = file.bytes!.take(4).toList();
    final isPdf = magic.length == 4 &&
        magic[0] == 0x25 && // %
        magic[1] == 0x50 && // P
        magic[2] == 0x44 && // D
        magic[3] == 0x46;   // F
    if (!isPdf) return null; // silently reject non-PDF

    return SelectedRequestFile(
      docType: docType,
      fileName: file.name,
      bytes: file.bytes!,
    );
  }

  // kept for backward compat with resubmit sheet
  Future<List<SelectedRequestFile>> pickPdfDocuments({
    required List<String> allowedDocTypes,
  }) async {
    final picked = <SelectedRequestFile>[];
    for (final docType in allowedDocTypes) {
      final f = await pickSinglePdf(docType);
      if (f != null) picked.add(f);
    }
    return picked;
  }

  // ── User record helpers ───────────────────────────────────────────────────
  Future<Map<String, dynamic>?> fetchStudentRecordByAuthUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final email = user.email;
    if (email == null || email.isEmpty) return null;
    final doc = await _firestore.collection('users').doc(email).get();
    if (!doc.exists || doc.data() == null) return null;
    return <String, dynamic>{'email': email, ...doc.data()!};
  }

  Future<Map<String, dynamic>> requireStudentRecordForCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not logged in');
    final email = user.email;
    if (email == null || email.isEmpty) throw Exception('User not logged in');

    final doc = await _firestore.collection('users').doc(email).get();
    if (!doc.exists || doc.data() == null) {
      throw Exception('Student profile not found. Contact admin.');
    }

    final data = <String, dynamic>{'email': email, ...doc.data()!};
    final rawClassIds = data['classIds'];
    final classIds = rawClassIds is List
        ? rawClassIds.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    if (classIds.isEmpty) {
      throw Exception('Class not assigned to your account. Contact admin.');
    }
    data['classId'] = classIds.first;
    return data;
  }

  // ── Submit request — stores PDFs in subcollection (avoids 1MB Firestore limit) ─
  Future<String> submitRequest({
    required UserProfile student,
    required RequestType type,
    required Map<String, dynamic> details,
    required List<SelectedRequestFile> files,
    String? parentRequestId,
    void Function(String docType, double progress)? onProgress,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) throw Exception('User not logged in');

    final studentData = await requireStudentRecordForCurrentUser();
    final classId = studentData['classId'].toString().trim();

    final admissionNo =
        (studentData['admissionNo']?.toString().trim().isNotEmpty == true
                ? studentData['admissionNo'].toString().trim()
                : student.admissionNo?.trim()) ??
            '';
    if (admissionNo.isEmpty) {
      throw StateError('Admission number is mandatory. Set it in your Profile tab first.');
    }

    // Find FA — single arrayContains only, role filter client-side
    String facultyAdvisorId = '';
    try {
      final q = await _firestore
          .collection('users')
          .where('roles', arrayContains: 'fa')
          .where('classIds', arrayContains: classId)
          .limit(1)
          .get();
      if (q.docs.isNotEmpty) facultyAdvisorId = q.docs.first.id;
    } catch (_) {}

    if (facultyAdvisorId.isEmpty) {
      final all = await _firestore
          .collection('users')
          .where('roles', arrayContains: 'fa')
          .get();
      for (final doc in all.docs) {
        final ids = doc.data()['classIds'];
        if (ids is List && ids.map((e) => e.toString()).contains(classId)) {
          facultyAdvisorId = doc.id;
          break;
        }
      }
    }

    if (facultyAdvisorId.isEmpty) {
      throw StateError('No Faculty Advisor assigned to class $classId. Contact admin.');
    }

    // ── Create the request document first (no base64 here) ────────────────
    final requestRef = _firestore.collection('requests').doc();
    final now = DateTime.now();
    final parentVersion = (details['parentVersion'] as num?)?.toInt();

    // Build lightweight document metadata list (no base64)
    final docMeta = <Map<String, dynamic>>[];
    for (final file in files) {
      final safeName = _safeDocName(file.docType);
      final storedName = '${admissionNo}_$safeName.pdf';
      docMeta.add({
        'docType': file.docType,
        'originalFileName': file.fileName,
        'storedFileName': storedName,
        'uploadedAt': Timestamp.fromDate(now),
      });
    }

    await requestRef.set(<String, dynamic>{
      'studentEmail': student.email,
      'studentName': student.name,
      'phoneNumber': student.phoneNumber ?? '',
      'admissionNo': admissionNo,
      'classId': classId,
      'studentId': currentUser.uid,
      'facultyAdvisorId': facultyAdvisorId,
      'facultyId': facultyAdvisorId,
      'type': type.key,
      'requestType': type.key,
      'requestTypeLabel': type.label,
      'notes': (details['customReason'] as String?) ?? '',
      'status': RequestStatus.submitted.key,
      'workflowStatus': 'pending',
      'commentsByFA': '',
      'submittedAt': Timestamp.fromDate(now),
      'createdAt': Timestamp.fromDate(now),
      'updatedAt': Timestamp.fromDate(now),
      'version': parentRequestId == null ? 1 : (parentVersion ?? 1) + 1,
      'isResubmission': parentRequestId != null,
      'parentRequestId': parentRequestId,
      'details': details,
      if (details['internshipFrom'] != null) 'internshipFrom': details['internshipFrom'],
      if (details['internshipTo'] != null) 'internshipTo': details['internshipTo'],
      if (details['distanceFromCollegeKm'] != null)
        'distanceFromCollegeKm': details['distanceFromCollegeKm'],
      'facultyOnly': <String, dynamic>{},
      // Metadata only — actual base64 stored in subcollection
      'documents': docMeta,
    }).timeout(
      const Duration(seconds: 60),
      onTimeout: () => throw StateError('Request save timed out. Please retry.'),
    );

    // ── Store each PDF in its own subcollection document ──────────────────
    // Each subcollection doc is ~1 file, well under 1MB for typical PDFs.
    final total = files.length.toDouble();
    for (var i = 0; i < files.length; i++) {
      final file = files[i];
      onProgress?.call(file.docType, i / total);

      final safeName = _safeDocName(file.docType);
      final storedName = '${admissionNo}_$safeName.pdf';
      final b64 = base64Encode(file.bytes);

      // Warn if a single file is close to 1MB
      if (file.bytes.length > 900 * 1024) {
        throw StateError(
          '"${file.docType}" is too large (${(file.bytes.length / 1024).toStringAsFixed(0)} KB). '
          'Please compress the PDF to under 900 KB and try again.',
        );
      }

      await requestRef.collection('documents').add({
        'docType': file.docType,
        'originalFileName': file.fileName,
        'storedFileName': storedName,
        'base64Data': b64,
        'fileSize': file.bytes.length,
        'uploadedAt': Timestamp.fromDate(now),
      });

      onProgress?.call(file.docType, (i + 1) / total);
    }

    // ── Notify Faculty Advisor ─────────────────────────────────────────────
    await _notify(
      toId: facultyAdvisorId,
      fromId: student.email,
      requestId: requestRef.id,
      type: parentRequestId == null ? 'request_submitted' : 'request_resubmitted',
      title: parentRequestId == null
          ? 'New ${type.label} Request'
          : '${type.label} Resubmitted',
      message: '${student.name} ($admissionNo, $classId) submitted a ${type.label} request.',
    );

    return requestRef.id;
  }

  /// Fetches the base64 PDF data for a specific document from the subcollection.
  Future<Map<String, dynamic>?> fetchDocumentData(
      String requestId, String docType) async {
    final snap = await _firestore
        .collection('requests')
        .doc(requestId)
        .collection('documents')
        .where('docType', isEqualTo: docType)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return snap.docs.first.data();
  }

  /// Stream all document metadata for a request (no base64).
  Stream<QuerySnapshot<Map<String, dynamic>>> streamDocuments(String requestId) {
    return _firestore
        .collection('requests')
        .doc(requestId)
        .collection('documents')
        .snapshots();
  }

  // ── Streams ───────────────────────────────────────────────────────────────
  Stream<List<ApprovalRequest>> streamStudentRequests(String studentEmail) {
    return _firestore
        .collection('requests')
        .where('studentEmail', isEqualTo: studentEmail)
        .snapshots()
        .map((s) {
      final list = s.docs.map(ApprovalRequest.fromDoc).toList();
      list.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
      return list;
    });
  }

  Stream<List<ApprovalRequest>> streamFacultyRequests(String facultyId) {
    return _firestore
        .collection('requests')
        .where('facultyId', isEqualTo: facultyId)
        .snapshots()
        .map((s) {
      final list = s.docs.map(ApprovalRequest.fromDoc).toList();
      list.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
      return list;
    });
  }

  // ── Faculty action ────────────────────────────────────────────────────────
  Future<void> facultyAction({
    required ApprovalRequest request,
    required RequestStatus status,
    required String comment,
    bool? calledParents,
  }) async {
    final updatedFaculty = Map<String, dynamic>.from(request.facultyOnly);
    if (calledParents != null) updatedFaculty['calledParents'] = calledParents;

    await _firestore.collection('requests').doc(request.id).update(<String, dynamic>{
      'status': status.key,
      'commentsByFA': comment.trim(),
      'facultyOnly': updatedFaculty,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _notify(
      toId: request.studentEmail,
      fromId: request.facultyId,
      requestId: request.id,
      type: status == RequestStatus.approved ? 'request_approved' : 'request_rejected',
      title: '${request.type.label} ${status.label}',
      message:
          'Your ${request.type.label} request has been ${status.label.toLowerCase()} by your Faculty Advisor.',
    );
  }

  // ── Profile helpers ───────────────────────────────────────────────────────
  Future<void> updateStudentProfile({
    required String email,
    required String name,
    required String phoneNumber,
    required String admissionNo,
  }) async {
    await _firestore.collection('users').doc(email).set(<String, dynamic>{
      'name': name.trim(),
      'phoneNumber': phoneNumber.trim(),
      'admissionNo': admissionNo.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<UserProfile?> fetchStudentProfile(String email) async {
    final doc = await _firestore.collection('users').doc(email).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return UserProfile.fromFirestore(data, email);
  }

  // ── Notifications ─────────────────────────────────────────────────────────
  Stream<QuerySnapshot<Map<String, dynamic>>> streamNotifications(String userId) {
    return _firestore
        .collection('notifications')
        .where('toId', isEqualTo: userId)
        .snapshots();
  }

  Future<void> markNotificationRead(String id) async {
    await _firestore
        .collection('notifications')
        .doc(id)
        .update(<String, dynamic>{'read': true});
  }

  Future<void> _notify({
    required String toId,
    required String fromId,
    required String requestId,
    required String type,
    required String title,
    required String message,
  }) async {
    if (toId.trim().isEmpty) return;
    await _firestore.collection('notifications').add(<String, dynamic>{
      'toId': toId,
      'fromId': fromId,
      'requestId': requestId,
      'type': type,
      'title': title,
      'message': message,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  /// Removes spaces and special chars for use in file names.
  /// "Medical Certificate" → "MedicalCertificate"
  String _safeDocName(String input) {
    return input
        .split(' ')
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase() + w.substring(1))
        .join()
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
  }
}
