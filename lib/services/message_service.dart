import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CourseMessage {
  const CourseMessage({
    required this.id,
    required this.text,
    required this.classId,
    required this.courseCode,
    required this.senderEmail,
    required this.senderName,
    required this.createdAt,
  });

  final String id;
  final String text;
  final String classId;
  final String courseCode;
  final String senderEmail;
  final String senderName;
  final DateTime createdAt;

  factory CourseMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return CourseMessage(
      id: doc.id,
      text: (d['text'] as String?) ?? '',
      classId: (d['classId'] as String?) ?? '',
      courseCode: (d['courseCode'] as String?) ?? '',
      senderEmail: (d['senderEmail'] as String?) ?? '',
      senderName: (d['senderName'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class MessageService {
  MessageService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _me => _auth.currentUser?.email ?? '';

  Future<void> sendMessage({
    required String text,
    required String classId,
    required String courseCode,
    required String senderName,
  }) async {
    final cls = classId.trim().toUpperCase();
    final code = courseCode.trim().toUpperCase();
    final now = DateTime.now();

    await _db.collection('messages').add({
      'text': text.trim(),
      'classId': cls,
      'courseCode': code,
      'senderEmail': _me,
      'senderName': senderName,
      'createdAt': Timestamp.fromDate(now),
    });

    // Notify all students AND CRs in the class.
    final students = await _db
        .collection('users')
        .where('classIds', arrayContains: cls)
        .get();

    if (students.docs.isEmpty) return;
    final batch = _db.batch();
    for (final s in students.docs) {
      final roles = s.data()['roles'];
      if (roles is! List) continue;
      // Notify students and CRs
      if (!roles.contains('student') && !roles.contains('cr')) continue;
      final ref = _db.collection('notifications').doc();
      batch.set(ref, {
        'toId': s.id,
        'fromId': _me,
        'requestId': '',
        'type': 'course_message',
        'title': '💬 Message in $code',
        'message': text.length > 80 ? '${text.substring(0, 80)}…' : text,
        'read': false,
        'createdAt': Timestamp.fromDate(now),
      });
    }
    await batch.commit();
  }

  /// Stream messages for a specific class + course, newest first.
  Stream<List<CourseMessage>> streamMessages(
      String classId, String courseCode) {
    return _db
        .collection('messages')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .where('courseCode', isEqualTo: courseCode.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(CourseMessage.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> deleteMessage(String id) =>
      _db.collection('messages').doc(id).delete();
}
