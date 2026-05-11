import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.description,
    required this.classId,
    required this.createdBy,
    required this.createdAt,
    this.priority = 'normal',
    this.isCancelled = false,
  });
  final String id;
  final String title;
  final String description;
  final String classId;
  final String createdBy;
  final DateTime createdAt;
  final String priority;   // normal / important / urgent
  final bool isCancelled;

  factory Announcement.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Announcement(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      description: (d['description'] as String?) ?? '',
      classId: (d['classId'] as String?) ?? '',
      createdBy: (d['createdBy'] as String?) ?? '',
      createdAt:
          (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      priority: (d['priority'] as String?) ?? 'normal',
      isCancelled: (d['isCancelled'] as bool?) ?? false,
    );
  }
}

class AnnouncementService {
  AnnouncementService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// Creates an announcement and notifies all students in [classId].
  Future<void> create({
    required String title,
    required String description,
    required String classId,
  }) => createWithPriority(
        title: title,
        description: description,
        classId: classId,
        priority: 'normal',
      );

  /// Creates an announcement with priority and optional class-cancelled flag.
  Future<void> createWithPriority({
    required String title,
    required String description,
    required String classId,
    String priority = 'normal',
    bool isCancelled = false,
  }) async {
    final now = DateTime.now();
    final author = _auth.currentUser?.email ?? 'faculty';
    final cls = classId.trim().toUpperCase();

    // Write announcement
    final ref = await _db.collection('announcements').add({
      'title': title.trim(),
      'description': description.trim(),
      'classId': cls,
      'createdBy': author,
      'priority': priority,
      'isCancelled': isCancelled,
      'createdAt': Timestamp.fromDate(now),
    });

    // Notify all students in this class (single arrayContains, filter role client-side)
    final students = await _db
        .collection('users')
        .where('classIds', arrayContains: cls)
        .get();

    final batch = _db.batch();
    for (final s in students.docs) {
      final roles = s.data()['roles'];
      if (roles is! List || !roles.contains('student')) continue;
      final notifRef = _db.collection('notifications').doc();
      final emoji = isCancelled ? '🚫' : priority == 'urgent' ? '🔴' : priority == 'important' ? '🟡' : '📢';
      batch.set(notifRef, {
        'toId': s.id,
        'fromId': author,
        'requestId': ref.id,
        'type': isCancelled ? 'class_cancelled' : 'announcement',
        'title': '$emoji $title',
        'message': description.length > 80
            ? '${description.substring(0, 80)}…'
            : description,
        'read': false,
        'createdAt': Timestamp.fromDate(now),
      });
    }
    await batch.commit();
  }

  /// Stream announcements for a specific class, newest first.
  Stream<List<Announcement>> streamForClass(String classId) {
    return _db
        .collection('announcements')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(Announcement.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Stream all announcements (for faculty — their own classes).
  Stream<List<Announcement>> streamByAuthor(String email) {
    return _db
        .collection('announcements')
        .where('createdBy', isEqualTo: email)
        .snapshots()
        .map((s) {
      final list = s.docs.map(Announcement.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> delete(String id) async {
    await _db.collection('announcements').doc(id).delete();
  }
}
