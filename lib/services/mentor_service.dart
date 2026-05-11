import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';

// ─── Models ───────────────────────────────────────────────────────────────────

class StudyMaterial {
  const StudyMaterial({
    required this.id,
    required this.fileName,
    required this.classId,
    required this.courseCode,
    required this.uploadedBy,
    required this.uploadedAt,
    this.base64Data = '',
    this.fileSize = 0,
  });

  final String id;
  final String fileName;
  final String classId;
  final String courseCode;
  final String uploadedBy;
  final DateTime uploadedAt;
  final String base64Data;
  final int fileSize; // bytes

  factory StudyMaterial.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return StudyMaterial(
      id: doc.id,
      fileName: (d['fileName'] as String?) ?? '',
      classId: (d['classId'] as String?) ?? '',
      courseCode: (d['courseCode'] as String?) ?? '',
      uploadedBy: (d['uploadedBy'] as String?) ?? '',
      uploadedAt: (d['uploadedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      base64Data: (d['base64Data'] as String?) ?? '',
      fileSize: (d['fileSize'] as num?)?.toInt() ?? 0,
    );
  }
}

class Assignment {
  const Assignment({
    required this.id,
    required this.title,
    required this.description,
    required this.deadline,
    required this.classId,
    required this.courseCode,
    required this.createdBy,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final DateTime deadline;
  final String classId;
  final String courseCode;
  final String createdBy;
  final DateTime createdAt;

  bool get isUpcoming => deadline.isAfter(DateTime.now());
  bool get isDueSoon =>
      isUpcoming &&
      deadline.difference(DateTime.now()).inDays <= 3;

  factory Assignment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Assignment(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      description: (d['description'] as String?) ?? '',
      deadline: (d['deadline'] as Timestamp?)?.toDate() ?? DateTime.now(),
      classId: (d['classId'] as String?) ?? '',
      courseCode: (d['courseCode'] as String?) ?? '',
      createdBy: (d['createdBy'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class Evaluation {
  const Evaluation({
    required this.id,
    required this.classId,
    required this.courseCode,
    required this.date,
    required this.fromTime,
    required this.toTime,
    required this.venue,
    required this.type,
    required this.createdAt,
    this.quizNumber,
    this.syllabusText = '',
    this.syllabusFileName = '',
    this.materials = const [],
    this.comments = '',
  });

  final String id;
  final String classId;
  final String courseCode;
  final DateTime date;
  final String fromTime;
  final String toTime;
  final String venue;
  final String type;
  final DateTime createdAt;
  final String? quizNumber;
  final String syllabusText;
  final String syllabusFileName;
  /// List of {fileName, base64Data, size} maps
  final List<Map<String, String>> materials;
  final String comments;

  factory Evaluation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final rawMats = d['materials'];
    final mats = rawMats is List
        ? rawMats.whereType<Map>().map((m) => {
              'fileName': (m['fileName'] as String?) ?? '',
              'base64Data': (m['base64Data'] as String?) ?? '',
              'size': (m['size'] as String?) ?? '0',
            }).toList()
        : <Map<String, String>>[];
    return Evaluation(
      id: doc.id,
      classId: (d['classId'] as String?) ?? '',
      courseCode: (d['courseCode'] as String?) ?? '',
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      fromTime: (d['fromTime'] as String?) ?? '',
      toTime: (d['toTime'] as String?) ?? '',
      venue: (d['venue'] as String?) ?? '',
      type: (d['type'] as String?) ?? 'quiz',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      quizNumber: d['quizNumber'] as String?,
      syllabusText: (d['syllabusText'] as String?) ?? '',
      syllabusFileName: (d['syllabusFileName'] as String?) ?? '',
      materials: mats,
      comments: (d['comments'] as String?) ?? '',
    );
  }
}

// ─── Service ──────────────────────────────────────────────────────────────────

class MentorService {
  MentorService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _me => _auth.currentUser?.email ?? '';

  // ── File picker (all types) ───────────────────────────────────────────────
  Future<PlatformFile?> pickAnyFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final f = result.files.single;
    if (f.bytes == null || f.bytes!.isEmpty) return null;
    return f;
  }

  // ── Study Materials ───────────────────────────────────────────────────────

  // Firestore hard limit is 1 048 576 bytes per document.
  // We store metadata in the parent doc and split base64 data into
  // chunks of ≤ 700 000 chars each in a `chunks` subcollection.
  static const int _chunkSize = 700000; // chars of base64

  /// Uploads a study material of any size. [onProgress] reports 0.0–1.0.
  Future<void> uploadMaterial({
    required String classId,
    required String courseCode,
    required PlatformFile file,
    void Function(double)? onProgress,
  }) async {
    onProgress?.call(0.05);
    final bytes = file.bytes!;
    final b64   = base64Encode(bytes);
    final cls   = classId.trim().toUpperCase();
    final code  = courseCode.trim().toUpperCase();
    final now   = DateTime.now();

    // Write metadata doc (no base64 here — stays well under 1 MB)
    final docRef = await _db.collection('study_materials').add({
      'fileName':   file.name,
      'classId':    cls,
      'courseCode': code,
      'uploadedBy': _me,
      'uploadedAt': Timestamp.fromDate(now),
      'fileSize':   bytes.length,
      'chunkCount': (b64.length / _chunkSize).ceil(),
    });
    onProgress?.call(0.2);

    // Write chunks into subcollection
    final totalChunks = (b64.length / _chunkSize).ceil();
    for (var i = 0; i < totalChunks; i++) {
      final start = i * _chunkSize;
      final end   = (start + _chunkSize).clamp(0, b64.length);
      await docRef.collection('chunks').doc('$i').set({
        'index': i,
        'data':  b64.substring(start, end),
      });
      onProgress?.call(0.2 + 0.75 * (i + 1) / totalChunks);
    }
    onProgress?.call(1.0);

    await _notifyClass(
      classId: cls,
      title: '📚 New Study Material',
      message: '${file.name} uploaded for $code.',
      type: 'study_material',
    );
  }

  /// Reassembles base64 from chunks subcollection and returns raw bytes.
  Future<Uint8List?> downloadMaterial(String docId) async {
    final chunksSnap = await _db
        .collection('study_materials')
        .doc(docId)
        .collection('chunks')
        .get();
    if (chunksSnap.docs.isEmpty) return null;
    final sorted = chunksSnap.docs.toList()
      ..sort((a, b) => (a.data()['index'] as int).compareTo(b.data()['index'] as int));
    final b64 = sorted.map((d) => d.data()['data'] as String).join();
    return base64Decode(b64);
  }

  Stream<List<StudyMaterial>> streamMaterials(
      String classId, String courseCode) {
    return _db
        .collection('study_materials')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .where('courseCode', isEqualTo: courseCode.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(StudyMaterial.fromDoc).toList();
      list.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
      return list;
    });
  }

  Stream<List<StudyMaterial>> streamMaterialsByMentor(String email) {
    return _db
        .collection('study_materials')
        .where('uploadedBy', isEqualTo: email)
        .snapshots()
        .map((s) {
      final list = s.docs.map(StudyMaterial.fromDoc).toList();
      list.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
      return list;
    });
  }

  Future<void> deleteMaterial(String id) =>
      _db.collection('study_materials').doc(id).delete();

  /// Stream all materials for a class (used by student dashboard).
  Stream<List<StudyMaterial>> streamMaterialsByClass(String classId) {
    return _db
        .collection('study_materials')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(StudyMaterial.fromDoc).toList();
      list.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
      return list;
    });
  }

  // ── Assignments ───────────────────────────────────────────────────────────

  Future<void> createAssignment({
    required String title,
    required String description,
    required DateTime deadline,
    required String classId,
    required String courseCode,
  }) async {
    final now = DateTime.now();
    final cls = classId.trim().toUpperCase();
    final code = courseCode.trim().toUpperCase();

    await _db.collection('assignments').add({
      'title': title.trim(),
      'description': description.trim(),
      'deadline': Timestamp.fromDate(deadline),
      'classId': cls,
      'courseCode': code,
      'createdBy': _me,
      'createdAt': Timestamp.fromDate(now),
    });

    await _notifyClass(
      classId: cls,
      title: '📝 New Assignment: $title',
      message:
          '$code — Due ${_fmt(deadline)}',
      type: 'assignment',
    );
  }

  Stream<List<Assignment>> streamAssignments(
      String classId, String courseCode) {
    return _db
        .collection('assignments')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .where('courseCode', isEqualTo: courseCode.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(Assignment.fromDoc).toList();
      list.sort((a, b) => a.deadline.compareTo(b.deadline));
      return list;
    });
  }

  Stream<List<Assignment>> streamAssignmentsByMentor(String email) {
    return _db
        .collection('assignments')
        .where('createdBy', isEqualTo: email)
        .snapshots()
        .map((s) {
      final list = s.docs.map(Assignment.fromDoc).toList();
      list.sort((a, b) => a.deadline.compareTo(b.deadline));
      return list;
    });
  }

  Future<void> deleteAssignment(String id) =>
      _db.collection('assignments').doc(id).delete();

  /// Stream all assignments for a class (used by student dashboard).
  Stream<List<Assignment>> streamAssignmentsByClass(String classId) {
    return _db
        .collection('assignments')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(Assignment.fromDoc).toList();
      list.sort((a, b) => a.deadline.compareTo(b.deadline));
      return list;
    });
  }

  // ── Evaluations ───────────────────────────────────────────────────────────

  Future<void> createEvaluation({
    required String classId,
    required String courseCode,
    required DateTime date,
    required String fromTime,
    required String toTime,
    required String venue,
    required String type,
    String? quizNumber,
    String syllabusText = '',
    List<PlatformFile> materialFiles = const [],
    String comments = '',
    void Function(double)? onProgress,
  }) async {
    final now = DateTime.now();
    final cls = classId.trim().toUpperCase();
    final code = courseCode.trim().toUpperCase();

    // Encode each uploaded file as base64
    final encodedFiles = <Map<String, String>>[];
    for (var i = 0; i < materialFiles.length; i++) {
      final f = materialFiles[i];
      if (f.bytes != null && f.bytes!.isNotEmpty) {
        onProgress?.call(i / materialFiles.length * 0.8);
        encodedFiles.add({
          'fileName': f.name,
          'base64Data': base64Encode(f.bytes!),
          'size': '${f.bytes!.length}',
        });
      }
    }

    await _db.collection('evaluations').add({
      'classId': cls,
      'courseCode': code,
      'date': Timestamp.fromDate(date),
      'fromTime': fromTime,
      'toTime': toTime,
      'venue': venue.trim(),
      'type': type,
      'quizNumber': ?quizNumber,
      'syllabusText': syllabusText.trim(),
      'materials': encodedFiles,
      'comments': comments.trim(),
      'createdBy': _me,
      'createdAt': Timestamp.fromDate(now),
    });
    onProgress?.call(1.0);

    await _notifyClass(
      classId: cls,
      title: '📅 ${_evalLabel(type)} Scheduled',
      message: '$code — ${_fmtDate(date)}, $fromTime–$toTime @ $venue',
      type: 'evaluation',
    );
  }

  Stream<List<Evaluation>> streamEvaluations(
      String classId, String courseCode) {
    return _db
        .collection('evaluations')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .where('courseCode', isEqualTo: courseCode.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(Evaluation.fromDoc).toList();
      list.sort((a, b) => a.date.compareTo(b.date));
      return list;
    });
  }

  Stream<List<Evaluation>> streamEvaluationsByMentor(String email) {
    return _db
        .collection('evaluations')
        .where('createdBy', isEqualTo: email)
        .snapshots()
        .map((s) {
      final list = s.docs.map(Evaluation.fromDoc).toList();
      list.sort((a, b) => a.date.compareTo(b.date));
      return list;
    });
  }

  Future<void> deleteEvaluation(String id) =>
      _db.collection('evaluations').doc(id).delete();

  /// Stream all evaluations for a class (used by student dashboard).
  Stream<List<Evaluation>> streamEvaluationsByClass(String classId) {
    return _db
        .collection('evaluations')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(Evaluation.fromDoc).toList();
      list.sort((a, b) => a.date.compareTo(b.date));
      return list;
    });
  }

  // ── Deadline Reminders ────────────────────────────────────────────────────

  /// Call this on app open for a student. Sends notifications for assignments
  /// and evaluations that are exactly 3, 2, or 1 day(s) away.
  Future<void> sendDeadlineReminders(String studentEmail, String classId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cls = classId.trim().toUpperCase();

    // Check assignments
    final assignments = await _db
        .collection('assignments')
        .where('classId', isEqualTo: cls)
        .get();

    for (final doc in assignments.docs) {
      final a = Assignment.fromDoc(doc);
      final deadline = DateTime(a.deadline.year, a.deadline.month, a.deadline.day);
      final daysLeft = deadline.difference(today).inDays;
      if (daysLeft == 3 || daysLeft == 2 || daysLeft == 1) {
        // Only send if not already sent today
        final key = 'reminder_assignment_${doc.id}_$daysLeft';
        final existing = await _db
            .collection('notifications')
            .where('toId', isEqualTo: studentEmail)
            .where('reminderKey', isEqualTo: key)
            .limit(1)
            .get();
        if (existing.docs.isEmpty) {
          await _db.collection('notifications').add({
            'toId': studentEmail,
            'fromId': 'system',
            'requestId': doc.id,
            'type': 'deadline_reminder',
            'reminderKey': key,
            'title': '⏰ Assignment Due in $daysLeft day${daysLeft == 1 ? '' : 's'}',
            'message': '${a.title} (${a.courseCode}) — Due ${_fmt(a.deadline)}',
            'read': false,
            'createdAt': Timestamp.fromDate(now),
          });
        }
      }
    }

    // Check evaluations
    final evaluations = await _db
        .collection('evaluations')
        .where('classId', isEqualTo: cls)
        .get();

    for (final doc in evaluations.docs) {
      final e = Evaluation.fromDoc(doc);
      final evalDate = DateTime(e.date.year, e.date.month, e.date.day);
      final daysLeft = evalDate.difference(today).inDays;
      if (daysLeft == 3 || daysLeft == 2 || daysLeft == 1) {
        final key = 'reminder_eval_${doc.id}_$daysLeft';
        final existing = await _db
            .collection('notifications')
            .where('toId', isEqualTo: studentEmail)
            .where('reminderKey', isEqualTo: key)
            .limit(1)
            .get();
        if (existing.docs.isEmpty) {
          await _db.collection('notifications').add({
            'toId': studentEmail,
            'fromId': 'system',
            'requestId': doc.id,
            'type': 'deadline_reminder',
            'reminderKey': key,
            'title': '📅 ${_evalLabel(e.type)} in $daysLeft day${daysLeft == 1 ? '' : 's'}',
            'message': '${e.courseCode} — ${_fmtDate(e.date)}, ${e.fromTime}–${e.toTime} @ ${e.venue}',
            'read': false,
            'createdAt': Timestamp.fromDate(now),
          });
        }
      }
    }
  }

  // ── Shared helpers ────────────────────────────────────────────────────────

  Future<void> _notifyClass({
    required String classId,
    required String title,
    required String message,
    required String type,
  }) async {
    // Firestore forbids two arrayContains on different fields — filter role client-side.
    final users = await _db
        .collection('users')
        .where('classIds', arrayContains: classId.trim().toUpperCase())
        .get();

    if (users.docs.isEmpty) return;

    final now = Timestamp.fromDate(DateTime.now());
    final batch = _db.batch();
    for (final s in users.docs) {
      final roles = s.data()['roles'];
      if (roles is! List || !roles.contains('student')) continue;
      final ref = _db.collection('notifications').doc();
      batch.set(ref, {
        'toId': s.id,
        'fromId': _me,
        'requestId': '',
        'type': type,
        'title': title,
        'message': message,
        'read': false,
        'createdAt': now,
      });
    }
    await batch.commit();
  }

  String _fmt(DateTime dt) {
    final months = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _fmtDate(DateTime dt) => _fmt(dt);

  String _evalLabel(String type) {
    switch (type) {
      case 'quiz': return 'Quiz';
      case 'lab': return 'Lab Evaluation';
      case 'project': return 'Project Evaluation';
      default: return 'Evaluation';
    }
  }
}
