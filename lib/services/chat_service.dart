import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';

// ─── Models ───────────────────────────────────────────────────────────────────

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.timestamp,
    required this.chatId,
    this.attachment,
    this.replyTo,
    this.isStarred = false,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String content;
  final DateTime timestamp;
  final String chatId;
  final ChatAttachment? attachment;
  final String? replyTo;
  final bool isStarred;

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final attachmentData = d['attachment'] as Map<String, dynamic>?;
    
    return ChatMessage(
      id: doc.id,
      senderId: (d['senderId'] as String?) ?? '',
      senderName: (d['senderName'] as String?) ?? '',
      content: (d['content'] as String?) ?? '',
      timestamp: (d['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      chatId: (d['chatId'] as String?) ?? '',
      attachment: attachmentData != null ? ChatAttachment.fromMap(attachmentData) : null,
      replyTo: d['replyTo'] as String?,
      isStarred: (d['isStarred'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'senderId': senderId,
    'senderName': senderName,
    'content': content,
    'timestamp': Timestamp.fromDate(timestamp),
    'chatId': chatId,
    if (attachment != null) 'attachment': attachment!.toMap(),
    if (replyTo != null) 'replyTo': replyTo,
    'isStarred': isStarred,
  };
}

class ChatAttachment {
  const ChatAttachment({
    required this.fileName,
    required this.mimeType,
    required this.base64Data,
    required this.sizeBytes,
  });

  final String fileName;
  final String mimeType;
  final String base64Data;
  final int sizeBytes;

  factory ChatAttachment.fromMap(Map<String, dynamic> m) => ChatAttachment(
    fileName: (m['fileName'] as String?) ?? '',
    mimeType: (m['mimeType'] as String?) ?? 'application/octet-stream',
    base64Data: (m['base64Data'] as String?) ?? '',
    sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toMap() => {
    'fileName': fileName,
    'mimeType': mimeType,
    'base64Data': base64Data,
    'sizeBytes': sizeBytes,
  };
}

class ChatRoom {
  const ChatRoom({
    required this.id,
    required this.participants,
    required this.classId,
    this.courseId,
    required this.type,
    required this.createdAt,
    this.lastMessage,
    this.lastMessageTime,
  });

  final String id;
  final List<String> participants;
  final String classId;
  final String? courseId;
  final ChatType type;
  final DateTime createdAt;
  final String? lastMessage;
  final DateTime? lastMessageTime;

  factory ChatRoom.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ChatRoom(
      id: doc.id,
      participants: (d['participants'] as List?)?.map((e) => e.toString()).toList() ?? [],
      classId: (d['classId'] as String?) ?? '',
      courseId: d['courseId'] as String?,
      type: ChatType.values.firstWhere(
        (type) => type.key == (d['type'] as String? ?? ''),
        orElse: () => ChatType.crTeacher,
      ),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastMessage: d['lastMessage'] as String?,
      lastMessageTime: (d['lastMessageTime'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
    'participants': participants,
    'classId': classId,
    if (courseId != null) 'courseId': courseId,
    'type': type.key,
    'createdAt': Timestamp.fromDate(createdAt),
    'lastMessage': lastMessage,
    'lastMessageTime': lastMessageTime != null ? Timestamp.fromDate(lastMessageTime!) : null,
  };
}

enum ChatType {
  crTeacher('cr_teacher'),
  studentClass('student_class'),
  mentorCR('mentor_cr');

  const ChatType(this.key);
  final String key;

  String get displayName => switch (this) {
        ChatType.crTeacher   => 'CR-Teacher Chat',
        ChatType.studentClass => 'Class Chat',
        ChatType.mentorCR    => 'Mentor-CR Chat',
      };
}

// ─── Service ───────────────────────────────────────────────────────────────────

class ChatService {
  ChatService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _currentUserEmail => _auth.currentUser?.email ?? '';

  /// Create or get a chat room between CR and teachers for a specific course
  Future<String> getOrCreateCRTeacherCourseChat(String classId, String courseId) async {
    // Check if chat room already exists for this course
    final existingRoom = await _db
        .collection('chat_rooms')
        .where('classId', isEqualTo: classId)
        .where('courseId', isEqualTo: courseId)
        .where('type', isEqualTo: ChatType.crTeacher.key)
        .limit(1)
        .get();

    if (existingRoom.docs.isNotEmpty) {
      // Ensure current user is a participant
      final roomId = existingRoom.docs.first.id;
      await _db.collection('chat_rooms').doc(roomId).update({
        'participants': FieldValue.arrayUnion([_currentUserEmail]),
      });
      return roomId;
    }

    // Create new chat room for this course
    final roomRef = _db.collection('chat_rooms').doc();
    await roomRef.set({
      'participants': [_currentUserEmail],
      'classId': classId,
      'courseId': courseId,
      'type': ChatType.crTeacher.key,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });

    return roomRef.id;
  }

  /// Create or get a general CR-teacher chat room
  Future<String> getOrCreateCRTeacherChat(String classId, [String? crEmail]) async {
    // Check if chat room already exists (no courseId = general)
    final existingRoom = await _db
        .collection('chat_rooms')
        .where('classId', isEqualTo: classId)
        .where('type', isEqualTo: ChatType.crTeacher.key)
        .limit(1)
        .get();

    // Filter to rooms without courseId (general chat)
    final generalRooms = existingRoom.docs
        .where((d) => d.data()['courseId'] == null)
        .toList();

    if (generalRooms.isNotEmpty) {
      final roomId = generalRooms.first.id;
      await _db.collection('chat_rooms').doc(roomId).update({
        'participants': FieldValue.arrayUnion([_currentUserEmail]),
      });
      return roomId;
    }

    // Create new general chat room
    final roomRef = _db.collection('chat_rooms').doc();
    await roomRef.set({
      'participants': [_currentUserEmail],
      'classId': classId,
      'type': ChatType.crTeacher.key,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });

    return roomRef.id;
  }

  /// Create or get a class chat room for students
  Future<String> getOrCreateStudentClassChat(String classId) async {
    // Check if chat room already exists
    final existingRoom = await _db
        .collection('chat_rooms')
        .where('classId', isEqualTo: classId)
        .where('type', isEqualTo: ChatType.studentClass.key)
        .limit(1)
        .get();

    if (existingRoom.docs.isNotEmpty) {
      return existingRoom.docs.first.id;
    }

    // Create new chat room
    final roomRef = _db.collection('chat_rooms').doc();
    await roomRef.set({
      'participants': [], // Will be populated as students join
      'classId': classId,
      'type': ChatType.studentClass.key,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });

    return roomRef.id;
  }

  /// Send a message
  Future<void> sendMessage({
    required String chatId,
    required String content,
    String? replyTo,
    ChatAttachment? attachment,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final messageRef = _db.collection('chat_messages').doc();
    await messageRef.set({
      'senderId': user.email,
      'senderName': user.displayName ?? user.email?.split('@').first ?? 'User',
      'content': content,
      'timestamp': Timestamp.fromDate(DateTime.now()),
      'chatId': chatId,
      'replyTo': ?replyTo,
      if (attachment != null) 'attachment': attachment.toMap(),
    });

    // Update last message in chat room
    await _db.collection('chat_rooms').doc(chatId).update({
      'lastMessage': content.length > 50 ? '${content.substring(0, 50)}...' : content,
      'lastMessageTime': Timestamp.fromDate(DateTime.now()),
    });
  }

  /// Pick and create attachments (supports multiple files)
  Future<List<ChatAttachment>> pickAttachments() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return [];

      final attachments = <ChatAttachment>[];
      
      for (final file in result.files) {
        if (file.bytes != null) {
          attachments.add(ChatAttachment(
            fileName: file.name,
            mimeType: _guessMimeType(file.name),
            base64Data: base64Encode(file.bytes!),
            sizeBytes: file.bytes!.length,
          ));
        }
      }
      
      return attachments;
    } catch (e) {
      print('Error picking files: $e');
      return [];
    }
  }

  /// Pick and create attachment (single file)
  Future<ChatAttachment?> pickAttachment() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return null;

      final file = result.files.first;
      if (file.bytes == null) return null;

      return ChatAttachment(
        fileName: file.name,
        mimeType: _guessMimeType(file.name),
        base64Data: base64Encode(file.bytes!),
        sizeBytes: file.bytes!.length,
      );
    } catch (e) {
      print('Error picking file: $e');
      return null;
    }
  }

  /// Star or unstar a message — stored per-user so each user has independent stars
  Future<void> toggleStar(String messageId, bool star) async {
    final userEmail = _currentUserEmail;
    if (userEmail.isEmpty) return;
    final ref = _db
        .collection('user_starred_messages')
        .doc('${userEmail}_$messageId');
    if (star) {
      await ref.set({
        'userId': userEmail,
        'messageId': messageId,
        'starredAt': Timestamp.fromDate(DateTime.now()),
      });
    } else {
      await ref.delete();
    }
  }

  /// Stream the set of message IDs starred by the current user (for a given chat)
  Stream<Set<String>> streamStarredIds(String chatId) {
    final userEmail = _currentUserEmail;
    if (userEmail.isEmpty) return Stream.value({});
    return _db
        .collection('user_starred_messages')
        .where('userId', isEqualTo: userEmail)
        .snapshots()
        .map((s) => s.docs
            .map((d) => (d.data()['messageId'] as String?) ?? '')
            .where((id) => id.isNotEmpty)
            .toSet());
  }

  /// Stream starred messages for a specific chat room (per current user)
  Stream<List<ChatMessage>> streamStarredMessages(String chatId) {
    final userEmail = _currentUserEmail;
    if (userEmail.isEmpty) return Stream.value([]);
    return _db
        .collection('user_starred_messages')
        .where('userId', isEqualTo: userEmail)
        .snapshots()
        .asyncMap((starSnap) async {
      final ids = starSnap.docs
          .map((d) => (d.data()['messageId'] as String?) ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      if (ids.isEmpty) return <ChatMessage>[];
      final messages = <ChatMessage>[];
      // Firestore whereIn limit = 10
      for (var i = 0; i < ids.length; i += 10) {
        final batch = ids.sublist(i, (i + 10).clamp(0, ids.length));
        final snap = await _db
            .collection('chat_messages')
            .where(FieldPath.documentId, whereIn: batch)
            .get();
        messages.addAll(snap.docs.map(ChatMessage.fromDoc));
      }
      messages.retainWhere((m) => m.chatId == chatId);
      messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return messages;
    });
  }

  /// Stream messages for a chat room (oldest first so ListView shows them in order)
  Stream<List<ChatMessage>> streamMessages(String chatId) {
    return _db
        .collection('chat_messages')
        .where('chatId', isEqualTo: chatId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) => ChatMessage.fromDoc(doc)).toList();
      // Sort client-side oldest first — avoids composite index requirement
      list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return list;
    });
  }

  /// Get chat room by ID
  Future<ChatRoom?> getChatRoom(String chatId) async {
    final doc = await _db.collection('chat_rooms').doc(chatId).get();
    if (!doc.exists) return null;
    return ChatRoom.fromDoc(doc);
  }

  /// Stream chat rooms for current user
  Stream<List<ChatRoom>> streamUserChatRooms() {
    return _db
        .collection('chat_rooms')
        .where('participants', arrayContains: _currentUserEmail)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) => ChatRoom.fromDoc(doc)).toList();
      // Sort client-side: most recent first
      list.sort((a, b) {
        final ta = a.lastMessageTime ?? a.createdAt;
        final tb = b.lastMessageTime ?? b.createdAt;
        return tb.compareTo(ta);
      });
      return list;
    });
  }

  /// Create or get a Mentor-CR chat room for a specific course.
  /// Uses the SAME room type as CR-Teacher so both sides see the same messages.
  Future<String> getOrCreateMentorCRCourseChat(String classId, String courseCode) async {
    // Reuse the same cr_teacher course chat so CR and Mentor share one room
    return getOrCreateCRTeacherCourseChat(classId, courseCode);
  }

  /// Create or get a Mentor-CR chat room for a class (general, no course)
  Future<String> getOrCreateMentorCRChat(String classId) async {
    // Reuse the same cr_teacher general chat
    return getOrCreateCRTeacherChat(classId);
  }

  /// Stream all CR-Teacher chat rooms for a given class (for teacher to find CR chats)
  Stream<List<ChatRoom>> streamCRTeacherRoomsForClass(String classId) {
    return _db
        .collection('chat_rooms')
        .where('classId', isEqualTo: classId.trim().toUpperCase())
        .where('type', isEqualTo: ChatType.crTeacher.key)
        .snapshots()
        .map((s) => s.docs.map(ChatRoom.fromDoc).toList());
  }

  /// Add participant to class chat
  Future<void> joinClassChat(String chatId) async {
    await _db.collection('chat_rooms').doc(chatId).update({
      'participants': FieldValue.arrayUnion([_currentUserEmail]),
    });
  }

  /// Remove participant from class chat
  Future<void> leaveClassChat(String chatId) async {
    await _db.collection('chat_rooms').doc(chatId).update({
      'participants': FieldValue.arrayRemove([_currentUserEmail]),
    });
  }

  String _guessMimeType(String fileName) {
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
      'mov' => 'video/quicktime',
      'mp3' => 'audio/mpeg',
      'wav' => 'audio/wav',
      'zip' => 'application/zip',
      'rar' => 'application/x-rar-compressed',
      _ => 'application/octet-stream',
    };
  }
}
