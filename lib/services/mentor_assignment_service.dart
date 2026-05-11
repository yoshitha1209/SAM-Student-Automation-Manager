import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MentorAssignment {
  const MentorAssignment({
    required this.id,
    required this.mentorEmail,
    required this.classId,
    required this.courseCode,
    required this.courseName,
    required this.assignedAt,
  });

  final String id;
  final String mentorEmail;
  final String classId;
  final String courseCode;
  final String courseName;
  final DateTime assignedAt;

  factory MentorAssignment.fromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return MentorAssignment(
      id: doc.id,
      mentorEmail: (d['mentorEmail'] as String?) ?? '',
      classId: (d['classId'] as String?) ?? '',
      courseCode: (d['courseCode'] as String?) ?? '',
      courseName: (d['courseName'] as String?) ?? '',
      assignedAt:
          (d['assignedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class MentorAssignmentService {
  MentorAssignmentService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// Validates that [email] exists in the `users` collection (proxy for Auth).
  Future<bool> userExists(String email) async {
    final doc = await _db.collection('users').doc(email.trim()).get();
    return doc.exists;
  }

  /// Assigns a mentor. Throws if user not found or duplicate.
  Future<void> assign({
    required String mentorEmail,
    required String classId,
    required String courseCode,
    required String courseName,
  }) async {
    final email = mentorEmail.trim();
    final cls = classId.trim().toUpperCase();
    final code = courseCode.trim().toUpperCase();
    final name = courseName.trim();

    if (!(await userExists(email))) {
      throw Exception('No user found with email "$email". '
          'Ensure the mentor is registered first.');
    }

    // Duplicate check: same mentor + class + courseCode
    final dup = await _db
        .collection('mentor_assignments')
        .where('mentorEmail', isEqualTo: email)
        .where('classId', isEqualTo: cls)
        .where('courseCode', isEqualTo: code)
        .get();

    if (dup.docs.isNotEmpty) {
      throw Exception(
          'Assignment already exists for $email — $cls — $code.');
    }

    final now = DateTime.now();
    await _db.collection('mentor_assignments').add({
      'mentorEmail': email,
      'classId': cls,
      'courseCode': code,
      'courseName': name,
      'assignedAt': Timestamp.fromDate(now),
    });

    // Notify the mentor
    await _db.collection('notifications').add({
      'toId': email,
      'fromId': _auth.currentUser?.email ?? 'admin',
      'requestId': '',
      'type': 'mentor_assigned',
      'title': 'New Course Assigned',
      'message': 'You have been assigned to $name ($code) for class $cls.',
      'read': false,
      'createdAt': Timestamp.fromDate(now),
    });
  }

  /// Stream all assignments (for admin view).
  Stream<List<MentorAssignment>> streamAll() {
    return _db
        .collection('mentor_assignments')
        .snapshots()
        .map((s) {
      final list = s.docs.map(MentorAssignment.fromDoc).toList();
      list.sort((a, b) => b.assignedAt.compareTo(a.assignedAt));
      return list;
    });
  }

  /// Stream assignments for a specific mentor.
  Stream<List<MentorAssignment>> streamForMentor(String email) {
    return _db
        .collection('mentor_assignments')
        .where('mentorEmail', isEqualTo: email)
        .snapshots()
        .map((s) {
      final list = s.docs.map(MentorAssignment.fromDoc).toList();
      list.sort((a, b) => b.assignedAt.compareTo(a.assignedAt));
      return list;
    });
  }

  /// Stream all assignments for a class (used by student/CR course dashboard).
  Stream<List<MentorAssignment>> streamForClass(String classId) {
    return _db
        .collection('mentor_assignments')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(MentorAssignment.fromDoc).toList();
      list.sort((a, b) => a.courseCode.compareTo(b.courseCode));
      return list;
    });
  }

  Future<void> delete(String id) async {
    await _db.collection('mentor_assignments').doc(id).delete();
  }
}
