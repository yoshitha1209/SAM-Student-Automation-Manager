
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum PinnedItemType {
  announcement,
  chatMessage,
  notification,
  document,
}

class PinnedItem {
  const PinnedItem({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.content,
    required this.timestamp,
    this.chatId,
    this.fileName,
    this.mimeType,
    this.fileData,
    this.senderName,
    this.sourceId,
  });

  final String id;
  final String userId;
  final PinnedItemType type;
  final String title;
  final String content;
  final DateTime timestamp;
  final String? chatId;
  final String? fileName;
  final String? mimeType;
  final String? fileData;
  final String? senderName;
  final String? sourceId;

  factory PinnedItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return PinnedItem(
      id: doc.id,
      userId: (d['userId'] as String?) ?? '',
      type: PinnedItemType.values.firstWhere(
        (type) => type.name == (d['type'] as String? ?? ''),
        orElse: () => PinnedItemType.announcement,
      ),
      title: (d['title'] as String?) ?? '',
      content: (d['content'] as String?) ?? '',
      timestamp: (d['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      chatId: d['chatId'] as String?,
      fileName: d['fileName'] as String?,
      mimeType: d['mimeType'] as String?,
      fileData: d['fileData'] as String?,
      senderName: d['senderName'] as String?,
      sourceId: d['sourceId'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'type': type.name,
    'title': title,
    'content': content,
    'timestamp': Timestamp.fromDate(timestamp),
    if (chatId != null) 'chatId': chatId,
    if (fileName != null) 'fileName': fileName,
    if (mimeType != null) 'mimeType': mimeType,
    if (fileData != null) 'fileData': fileData,
    if (senderName != null) 'senderName': senderName,
    if (sourceId != null) 'sourceId': sourceId,
  };
}

class PinnedService {
  PinnedService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _currentUserEmail => _auth.currentUser?.email ?? '';

  /// Pin an item by source ID (announcement id, message id, etc.)
  Future<void> pinItem(PinnedItem item) async {
    // Use the source item's id as the document id so we can look it up easily
    final docId = '${_currentUserEmail}_${item.id}';
    await _db.collection('pinned_items').doc(docId).set({
      ...item.toMap(),
      'userId': _currentUserEmail,
      'sourceId': item.id,
    });
  }

  /// Unpin an item — pass the full document ID (as stored in item.id)
  Future<void> unpinItemById(String docId) async {
    await _db.collection('pinned_items').doc(docId).delete();
  }

  /// Unpin an item by source ID (announcement/message id)
  Future<void> unpinItem(String sourceId) async {
    final docId = '${_currentUserEmail}_$sourceId';
    await _db.collection('pinned_items').doc(docId).delete();
  }

  /// Stream user's pinned items — no orderBy to avoid composite index requirement
  Stream<List<PinnedItem>> streamUserPinnedItems() {
    return _db
        .collection('pinned_items')
        .where('userId', isEqualTo: _currentUserEmail)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) => PinnedItem.fromDoc(doc)).toList();
      // Sort client-side: newest first
      list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return list;
    });
  }

  /// Check if an item is pinned by source ID
  Future<bool> isItemPinned(String sourceId) async {
    final docId = '${_currentUserEmail}_$sourceId';
    final doc = await _db.collection('pinned_items').doc(docId).get();
    return doc.exists;
  }
}
