import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';

// ─── Models ───────────────────────────────────────────────────────────────────

enum CRAnnouncementCategory { hackathon, cultural, techTalk, classAnnouncement, poll }

extension CRAnnouncementCategoryX on CRAnnouncementCategory {
  String get key => switch (this) {
        CRAnnouncementCategory.hackathon => 'hackathon',
        CRAnnouncementCategory.cultural => 'cultural',
        CRAnnouncementCategory.techTalk => 'tech_talk',
        CRAnnouncementCategory.classAnnouncement => 'class_announcement',
        CRAnnouncementCategory.poll => 'poll',
      };
  String get label => switch (this) {
        CRAnnouncementCategory.hackathon => 'Hackathons & Competitions',
        CRAnnouncementCategory.cultural => 'Cultural Events',
        CRAnnouncementCategory.techTalk => 'Tech Talks',
        CRAnnouncementCategory.classAnnouncement => 'Class Announcements',
        CRAnnouncementCategory.poll => 'Polls & Surveys',
      };
  static CRAnnouncementCategory fromKey(String k) {
    for (final v in CRAnnouncementCategory.values) {
      if (v.key == k) return v;
    }
    return CRAnnouncementCategory.hackathon;
  }
}

class CRAttachment {
  const CRAttachment({
    required this.fileName,
    required this.mimeType,
    required this.base64Data,
    required this.sizeBytes,
  });
  final String fileName;
  final String mimeType;
  final String base64Data;
  final int sizeBytes;

  Map<String, dynamic> toMap() => {
        'fileName': fileName,
        'mimeType': mimeType,
        'base64Data': base64Data,
        'sizeBytes': sizeBytes,
      };

  factory CRAttachment.fromMap(Map<String, dynamic> m) => CRAttachment(
        fileName: (m['fileName'] as String?) ?? '',
        mimeType: (m['mimeType'] as String?) ?? 'application/octet-stream',
        base64Data: (m['base64Data'] as String?) ?? '',
        sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
      );
}

class CRAnnouncement {
  const CRAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.classId,
    required this.postedBy,
    required this.createdAt,
    this.attachments = const [],
    this.pollOptions = const [],
    this.isPinned = false,
  });
  final String id;
  final String title;
  final String body;
  final CRAnnouncementCategory category;
  final String classId;
  final String postedBy;
  final DateTime createdAt;
  final List<CRAttachment> attachments;
  final List<PollOption> pollOptions;
  final bool isPinned;

  factory CRAnnouncement.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final rawAtt = d['attachments'];
    final atts = rawAtt is List
        ? rawAtt.whereType<Map<String, dynamic>>().map(CRAttachment.fromMap).toList()
        : <CRAttachment>[];
    
    final rawPollOptions = d['pollOptions'];
    final pollOpts = rawPollOptions is List
        ? rawPollOptions.whereType<Map<String, dynamic>>().map(PollOption.fromMap).toList()
        : <PollOption>[];
    
    return CRAnnouncement(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      body: (d['body'] as String?) ?? '',
      category: CRAnnouncementCategoryX.fromKey((d['category'] as String?) ?? ''),
      classId: (d['classId'] as String?) ?? '',
      postedBy: (d['postedBy'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      attachments: atts,
      pollOptions: pollOpts,
      isPinned: (d['isPinned'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'title': title,
    'body': body,
    'category': category.key,
    'classId': classId,
    'postedBy': postedBy,
    'createdAt': Timestamp.fromDate(createdAt),
    'attachments': attachments.map((a) => a.toMap()).toList(),
    'pollOptions': pollOptions.map((p) => p.toMap()).toList(),
    'isPinned': isPinned,
  };
}

class PollOption {
  const PollOption({
    required this.id,
    required this.text,
    this.votes = 0,
  });
  final String id;
  final String text;
  final int votes;

  factory PollOption.fromMap(Map<String, dynamic> m) => PollOption(
    id: (m['id'] as String?) ?? '',
    text: (m['text'] as String?) ?? '',
    votes: (m['votes'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'text': text,
    'votes': votes,
  };
}

enum StudentRequestStatus { open, resolvedByCR, forwardedToFA, closedByFA }

extension StudentRequestStatusX on StudentRequestStatus {
  String get key => switch (this) {
        StudentRequestStatus.open => 'open',
        StudentRequestStatus.resolvedByCR => 'resolved_by_cr',
        StudentRequestStatus.forwardedToFA => 'forwarded_to_fa',
        StudentRequestStatus.closedByFA => 'closed_by_fa',
      };
  String get label => switch (this) {
        StudentRequestStatus.open => 'Open',
        StudentRequestStatus.resolvedByCR => 'Resolved by CR',
        StudentRequestStatus.forwardedToFA => 'Forwarded to FA',
        StudentRequestStatus.closedByFA => 'Closed by FA',
      };
  static StudentRequestStatus fromKey(String k) {
    for (final v in StudentRequestStatus.values) {
      if (v.key == k) return v;
    }
    return StudentRequestStatus.open;
  }
}

class StudentRequest {
  const StudentRequest({
    required this.id,
    required this.title,
    required this.description,
    required this.classId,
    required this.studentEmail,
    required this.studentName,
    required this.status,
    required this.createdAt,
    this.crComment = '',
    this.faComment = '',
    this.faAcknowledged = false,
  });
  final String id;
  final String title;
  final String description;
  final String classId;
  final String studentEmail;
  final String studentName;
  final StudentRequestStatus status;
  final DateTime createdAt;
  final String crComment;
  final String faComment;
  final bool faAcknowledged;

  factory StudentRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return StudentRequest(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      description: (d['description'] as String?) ?? '',
      classId: (d['classId'] as String?) ?? '',
      studentEmail: (d['studentEmail'] as String?) ?? '',
      studentName: (d['studentName'] as String?) ?? '',
      status: StudentRequestStatusX.fromKey((d['status'] as String?) ?? 'open'),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      crComment: (d['crComment'] as String?) ?? '',
      faComment: (d['faComment'] as String?) ?? '',
      faAcknowledged: (d['faAcknowledged'] as bool?) ?? false,
    );
  }
}

// ─── Service ──────────────────────────────────────────────────────────────────
class CRService {
  CRService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _me => _auth.currentUser?.email ?? '';

  // ── CR Assignment (FA manages) ────────────────────────────────────────────

  /// Assign a user as CR for a class. Adds 'cr' role to their users doc.
  Future<void> assignCR({
    required String email,
    required String classId,
    String phoneNumber = '',
    String name = '',
  }) async {
    final ref = _db.collection('users').doc(email.trim());
    final snap = await ref.get();
    if (!snap.exists) throw Exception('No user found with email "$email".');

    final data = snap.data()!;
    final roles = List<String>.from((data['roles'] as List?) ?? []);
    if (!roles.contains('cr')) roles.add('cr');

    final classIds = List<String>.from((data['classIds'] as List?) ?? []);
    final cls = classId.trim().toUpperCase();
    if (!classIds.contains(cls)) classIds.add(cls);

    await ref.set({
      'roles': roles,
      'classIds': classIds,
      if (phoneNumber.trim().isNotEmpty) 'phoneNumber': phoneNumber.trim(),
      if (name.trim().isNotEmpty) 'name': name.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Notify the CR
    await _db.collection('notifications').add({
      'toId': email.trim(),
      'fromId': _me,
      'requestId': '',
      'type': 'cr_assigned',
      'title': '🎖️ You are now CR',
      'message': 'You have been assigned as Class Representative for $cls.',
      'read': false,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  /// Remove CR role from a user.
  Future<void> removeCR({required String email, required String classId}) async {
    final ref = _db.collection('users').doc(email.trim());
    final snap = await ref.get();
    if (!snap.exists) throw Exception('No user found with email "$email".');

    final data = snap.data()!;
    final roles = List<String>.from((data['roles'] as List?) ?? [])
      ..remove('cr');

    await ref.set({'roles': roles, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true));
  }

  /// Stream all users with 'cr' role in a given class.
  Stream<List<Map<String, dynamic>>> streamCRsForClass(String classId) {
    return _db
        .collection('users')
        .where('classIds', arrayContains: classId.trim().toUpperCase())
        .snapshots()
        .map((s) => s.docs
            .where((d) {
              final roles = d.data()['roles'];
              return roles is List && roles.contains('cr');
            })
            .map((d) => {'email': d.id, ...d.data()})
            .toList());
  }

  // ── CR Announcements ──────────────────────────────────────────────────────

  Future<List<PlatformFile>> pickAttachments() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
    );
    if (result == null) return [];
    return result.files.where((f) => f.bytes != null && f.bytes!.isNotEmpty).toList();
  }

  Future<void> postAnnouncement({
    required String title,
    required String body,
    required CRAnnouncementCategory category,
    required String classId,
    List<PlatformFile> attachments = const [],
  }) async {
    final cls = classId.trim().toUpperCase();
    final now = DateTime.now();

    final encodedAtts = attachments.map((f) {
      final mime = _guessMime(f.name);
      return CRAttachment(
        fileName: f.name,
        mimeType: mime,
        base64Data: base64Encode(f.bytes!),
        sizeBytes: f.bytes!.length,
      ).toMap();
    }).toList();

    await _db.collection('cr_announcements').add({
      'title': title.trim(),
      'body': body.trim(),
      'category': category.key,
      'classId': cls,
      'postedBy': _me,
      'createdAt': Timestamp.fromDate(now),
      'attachments': encodedAtts,
    });

    // Notify students
    final students = await _db
        .collection('users')
        .where('classIds', arrayContains: cls)
        .get();
    final batch = _db.batch();
    for (final s in students.docs) {
      final roles = s.data()['roles'];
      if (roles is! List || !roles.contains('student')) continue;
      final ref = _db.collection('notifications').doc();
      batch.set(ref, {
        'toId': s.id,
        'fromId': _me,
        'requestId': '',
        'type': 'cr_announcement',
        'title': '📢 ${category.label}: $title',
        'message': body.length > 80 ? '${body.substring(0, 80)}…' : body,
        'read': false,
        'createdAt': Timestamp.fromDate(now),
      });
    }
    await batch.commit();
  }

  /// Get poll results for a specific poll (accessible to all students)
  Future<Map<String, int>> getPollResults(String pollId) async {
    final messages = await _db
        .collection('chat_messages')
        .where('chatId', isEqualTo: pollId)
        .get();
    
    Map<String, int> results = {};
    
    for (final doc in messages.docs) {
      final message = doc.data();
      final content = message['content'] as String? ?? '';
      
      // Parse poll option from message content
      if (content.startsWith('Voted for: ')) {
        final option = content.replaceFirst('Voted for: ', '').trim();
        results[option] = (results[option] ?? 0) + 1;
      }
    }
    
    return results;
  }

  Stream<List<CRAnnouncement>> streamAnnouncementsForClass(String classId) {
    return _db
        .collection('cr_announcements')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(CRAnnouncement.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<CRAnnouncement>> streamAnnouncementsByCategory(
      String classId, CRAnnouncementCategory category) {
    return _db
        .collection('cr_announcements')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .where('category', isEqualTo: category.key)
        .snapshots()
        .map((s) {
      final list = s.docs.map(CRAnnouncement.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> deleteAnnouncement(String id) =>
      _db.collection('cr_announcements').doc(id).delete();

  // ── Student Requests ──────────────────────────────────────────────────────

  Future<void> submitStudentRequest({
    required String title,
    required String description,
    required String classId,
    required String studentName,
  }) async {
    final cls = classId.trim().toUpperCase();
    await _db.collection('student_requests').add({
      'title': title.trim(),
      'description': description.trim(),
      'classId': cls,
      'studentEmail': _me,
      'studentName': studentName,
      'status': StudentRequestStatus.open.key,
      'crComment': '',
      'faComment': '',
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });

    // Notify CRs of this class
    final crs = await _db
        .collection('users')
        .where('classIds', arrayContains: cls)
        .get();
    final batch = _db.batch();
    for (final u in crs.docs) {
      final roles = u.data()['roles'];
      if (roles is! List || !roles.contains('cr')) continue;
      final ref = _db.collection('notifications').doc();
      batch.set(ref, {
        'toId': u.id,
        'fromId': _me,
        'requestId': '',
        'type': 'student_request',
        'title': '📩 New Student Request',
        'message': '$studentName raised: $title',
        'read': false,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
    }
    await batch.commit();
  }

  Stream<List<StudentRequest>> streamRequestsForClass(String classId) {
    return _db
        .collection('student_requests')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .snapshots()
        .map((s) {
      final list = s.docs.map(StudentRequest.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<StudentRequest>> streamMyRequests(String studentEmail) {
    return _db
        .collection('student_requests')
        .where('studentEmail', isEqualTo: studentEmail)
        .snapshots()
        .map((s) {
      final list = s.docs.map(StudentRequest.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// CR resolves a request.
  Future<void> resolveRequest(String id, String comment) async {
    await _db.collection('student_requests').doc(id).update({
      'status': StudentRequestStatus.resolvedByCR.key,
      'crComment': comment.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// CR forwards a request to FA.
  Future<void> forwardToFA({
    required StudentRequest request,
    required String crComment,
    required String faEmail,
  }) async {
    await _db.collection('student_requests').doc(request.id).update({
      'status': StudentRequestStatus.forwardedToFA.key,
      'crComment': crComment.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // Notify FA
    await _db.collection('notifications').add({
      'toId': faEmail,
      'fromId': _me,
      'requestId': request.id,
      'type': 'student_request_forwarded',
      'title': '📨 Request Forwarded by CR',
      'message': '${request.studentName}: ${request.title}',
      'read': false,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });
    // Notify student
    await _db.collection('notifications').add({
      'toId': request.studentEmail,
      'fromId': _me,
      'requestId': request.id,
      'type': 'student_request_forwarded',
      'title': 'Your request was forwarded to Faculty Advisor',
      'message': request.title,
      'read': false,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  /// FA closes a forwarded request (marks as done, notifies CR and student).
  Future<void> closeRequest(String id, String faComment) async {
    final doc = await _db.collection('student_requests').doc(id).get();
    final data = doc.data() ?? {};
    await _db.collection('student_requests').doc(id).update({
      'status': StudentRequestStatus.closedByFA.key,
      'faComment': faComment.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // Notify CR
    final classId = (data['classId'] as String?) ?? '';
    final studentEmail = (data['studentEmail'] as String?) ?? '';
    final title = (data['title'] as String?) ?? 'Request';
    if (classId.isNotEmpty) {
      final crs = await _db.collection('users')
          .where('classIds', arrayContains: classId).get();
      final batch = _db.batch();
      for (final cr in crs.docs) {
        final roles = cr.data()['roles'];
        if (roles is! List || !roles.contains('cr')) continue;
        batch.set(_db.collection('notifications').doc(), {
          'toId': cr.id, 'fromId': _me, 'requestId': id,
          'type': 'request_closed',
          'title': '✅ Request Closed by FA',
          'message': 'FA has closed: $title',
          'read': false,
          'createdAt': Timestamp.fromDate(DateTime.now()),
        });
      }
      // Notify student
      if (studentEmail.isNotEmpty) {
        batch.set(_db.collection('notifications').doc(), {
          'toId': studentEmail, 'fromId': _me, 'requestId': id,
          'type': 'request_closed',
          'title': '✅ Your request was resolved',
          'message': 'FA resolved: $title. Comment: ${faComment.trim()}',
          'read': false,
          'createdAt': Timestamp.fromDate(DateTime.now()),
        });
      }
      await batch.commit();
    }
  }

  /// FA acknowledges a request — "Will Look Into It" — notifies CR without closing.
  Future<void> willLookIntoIt(String id) async {
    final doc = await _db.collection('student_requests').doc(id).get();
    final data = doc.data() ?? {};
    final classId = (data['classId'] as String?) ?? '';
    final title = (data['title'] as String?) ?? 'Request';
    await _db.collection('student_requests').doc(id).update({
      'faAcknowledged': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (classId.isNotEmpty) {
      final crs = await _db.collection('users')
          .where('classIds', arrayContains: classId).get();
      final batch = _db.batch();
      for (final cr in crs.docs) {
        final roles = cr.data()['roles'];
        if (roles is! List || !roles.contains('cr')) continue;
        batch.set(_db.collection('notifications').doc(), {
          'toId': cr.id, 'fromId': _me, 'requestId': id,
          'type': 'request_acknowledged',
          'title': '👀 FA is looking into it',
          'message': 'FA acknowledged: $title',
          'read': false,
          'createdAt': Timestamp.fromDate(DateTime.now()),
        });
      }
      await batch.commit();
    }
  }

  /// Create a new poll
  Future<void> createPoll({
    required String title,
    required String description,
    required String classId,
    required List<String> options,
    bool isPinned = false,
  }) async {
    final cls = classId.trim().toUpperCase();
    final now = DateTime.now();
    final pollOptions = options.asMap().entries.map((entry) {
      return PollOption(
        id: '${now.millisecondsSinceEpoch}_${entry.key}',
        text: entry.value,
        votes: 0,
      );
    }).toList();

    await _db.collection('cr_announcements').add({
      'title': title,
      'body': description,
      'category': CRAnnouncementCategory.poll.key,
      'classId': cls,
      'postedBy': _me,
      'createdAt': Timestamp.fromDate(now),
      'attachments': [],
      'pollOptions': pollOptions.map((p) => p.toMap()).toList(),
      'isPinned': isPinned,
    });

    // Notify students about the new poll
    final students = await _db.collection('users').where('classIds', arrayContains: cls).get();
    final batch = _db.batch();
    for (final s in students.docs) {
      final roles = s.data()['roles'];
      if (roles is! List || !roles.contains('student')) continue;
      final ref = _db.collection('notifications').doc();
      batch.set(ref, {
        'toId': s.id,
        'fromId': _me,
        'requestId': '',
        'type': 'cr_announcement',
        'title': '📊 New Poll: $title',
        'message': description.length > 80 ? '${description.substring(0, 80)}…' : description,
        'read': false,
        'createdAt': Timestamp.fromDate(now),
      });
    }
    await batch.commit();
  }

  /// Vote in a poll
  Future<void> voteInPoll({
    required String announcementId,
    required String optionId,
    required String voterEmail,
  }) async {
    final announcementRef = _db.collection('cr_announcements').doc(announcementId);
    final announcement = await announcementRef.get();
    
    if (!announcement.exists) {
      throw Exception('Poll not found');
    }

    final data = announcement.data()!;
    final pollOptions = (data['pollOptions'] as List?)
        ?.map((p) => PollOption.fromMap(p as Map<String, dynamic>))
        .toList() ?? [];

    // Check if user has already voted
    final votersRef = announcementRef.collection('voters').doc(voterEmail);
    final voterDoc = await votersRef.get();
    
    if (voterDoc.exists) {
      throw Exception('You have already voted in this poll');
    }

    // Update vote count
    final updatedOptions = pollOptions.map((option) {
      if (option.id == optionId) {
        return PollOption(id: option.id, text: option.text, votes: option.votes + 1);
      }
      return option;
    }).toList();

    // Record the vote
    await votersRef.set({
      'optionId': optionId,
      'votedAt': Timestamp.fromDate(DateTime.now()),
    });

    // Update poll options
    await announcementRef.update({
      'pollOptions': updatedOptions.map((p) => p.toMap()).toList(),
    });
  }

  /// Get user's vote in a poll
  Future<String?> getUserVote(String announcementId, String voterEmail) async {
    final voterDoc = await _db
        .collection('cr_announcements')
        .doc(announcementId)
        .collection('voters')
        .doc(voterEmail)
        .get();
    
    if (!voterDoc.exists) return null;
    return voterDoc.data()?['optionId'] as String?;
  }

  /// Stream voter list for a poll (for CR dashboard)
  Stream<List<Map<String, dynamic>>> streamPollVoters(String announcementId) {
    return _db
        .collection('cr_announcements')
        .doc(announcementId)
        .collection('voters')
        .snapshots()
        .map((s) => s.docs.map((d) => {'email': d.id, ...d.data()}).toList());
  }

  /// Pin/unpin announcement
  Future<void> togglePin(String announcementId, bool isPinned) async {
    await _db.collection('cr_announcements').doc(announcementId).update({
      'isPinned': isPinned,
    });
  }

  String _guessMime(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'gif' => 'image/gif',
      'doc' => 'application/msword',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'ppt' || 'pptx' => 'application/vnd.ms-powerpoint',
      'xls' || 'xlsx' => 'application/vnd.ms-excel',
      'mp4' => 'video/mp4',
      'mp3' => 'audio/mpeg',
      _ => 'application/octet-stream',
    };
  }
}
