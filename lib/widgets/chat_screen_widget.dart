import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/chat_service.dart';
import '../services/pinned_service.dart';
import '../widgets/file_viewer_tile.dart';

/// Fully self-contained chat widget.
/// Starring is per-user (stored in user_starred_messages collection).
/// Long-press OR tap the ⭐ button to star/unstar any message.
class ChatScreenWidget extends StatefulWidget {
  const ChatScreenWidget({
    super.key,
    required this.chatId,
    required this.currentUserEmail,
    required this.currentUserName,
    required this.accentColor,
    required this.title,
  });

  final String chatId;
  final String currentUserEmail;
  final String currentUserName;
  final Color accentColor;
  final String title;

  @override
  State<ChatScreenWidget> createState() => _ChatScreenWidgetState();
}

class _ChatScreenWidgetState extends State<ChatScreenWidget> {
  final ChatService _chatService = ChatService();
  final PinnedService _pinnedService = PinnedService();
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _sending = false;
  String? _replyingTo;
  bool _showStarred = false;

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await _chatService.sendMessage(
        chatId: widget.chatId,
        content: text,
        replyTo: _replyingTo,
      );
      _msgCtrl.clear();
      setState(() => _replyingTo = null);
      _scrollToBottom();
    } catch (e) {
      if (mounted) _snack('$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _attach() async {
    final attachments = await _chatService.pickAttachments();
    if (attachments.isEmpty) return;
    setState(() => _sending = true);
    try {
      for (final att in attachments) {
        await _chatService.sendMessage(
          chatId: widget.chatId,
          content: att.fileName,
          attachment: att,
        );
      }
      if (mounted) _snack('${attachments.length} file(s) sent');
      _scrollToBottom();
    } catch (e) {
      if (mounted) _snack('$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleStar(String messageId, bool currentlyStarred) async {
    try {
      await _chatService.toggleStar(messageId, !currentlyStarred);
      if (mounted) {
        _snack(!currentlyStarred ? '⭐ Message starred' : 'Star removed');
      }
    } catch (e) {
      if (mounted) _snack('Could not star: $e');
    }
  }

  Future<void> _pin(ChatMessage msg) async {
    try {
      await _pinnedService.pinItem(PinnedItem(
        id: msg.id,
        userId: '',
        type: PinnedItemType.chatMessage,
        title: 'Message from ${msg.senderName}',
        content: msg.content,
        timestamp: msg.timestamp,
        chatId: msg.chatId,
        senderName: msg.senderName,
        sourceId: msg.id,
      ));
      if (mounted) _snack('📌 Message pinned');
    } catch (e) {
      if (mounted) _snack('$e');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    final msgStream = _showStarred
        ? _chatService.streamStarredMessages(widget.chatId)
        : _chatService.streamMessages(widget.chatId);

    return Column(children: [
      // ── Starred banner ─────────────────────────────────────────────────
      if (_showStarred)
        Container(
          color: Colors.amber.shade50,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
            const SizedBox(width: 8),
            const Expanded(
                child: Text('Starred messages',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
            TextButton(
              onPressed: () => setState(() => _showStarred = false),
              child: const Text('Show all'),
            ),
          ]),
        ),

      // ── Messages + per-user star state ─────────────────────────────────
      Expanded(
        child: StreamBuilder<Set<String>>(
          // Stream the current user's starred message IDs
          stream: _chatService.streamStarredIds(widget.chatId),
          builder: (context, starSnap) {
            final starredIds = starSnap.data ?? {};
            return StreamBuilder<List<ChatMessage>>(
              stream: msgStream,
              builder: (context, snapshot) {
                if (!snapshot.hasData &&
                    snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data ?? [];
                if (messages.isEmpty) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                        _showStarred
                            ? Icons.star_outline_rounded
                            : Icons.chat_bubble_outline_rounded,
                        size: 56,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _showStarred
                            ? 'No starred messages yet.\nTap ⭐ on any message to star it.'
                            : 'No messages yet. Say hello! 👋',
                        style: const TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ]),
                  );
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollCtrl.hasClients &&
                      _scrollCtrl.position.maxScrollExtent > 0) {
                    _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
                  }
                });
                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final msg = messages[i];
                    final isOwn = msg.senderId == widget.currentUserEmail;
                    final isStarred = starredIds.contains(msg.id);
                    return _Bubble(
                      message: msg,
                      isOwn: isOwn,
                      isStarred: isStarred,
                      accentColor: widget.accentColor,
                      onReply: (id) => setState(() => _replyingTo = id),
                      onStar: () => _toggleStar(msg.id, isStarred),
                      onPin: () => _pin(msg),
                    );
                  },
                );
              },
            );
          },
        ),
      ),

      // ── Input bar ──────────────────────────────────────────────────────
      _InputBar(
        controller: _msgCtrl,
        sending: _sending,
        replyingTo: _replyingTo,
        accentColor: widget.accentColor,
        onCancelReply: () => setState(() => _replyingTo = null),
        onSend: _send,
        onAttach: _attach,
        onToggleStarred: () => setState(() => _showStarred = !_showStarred),
        showingStarred: _showStarred,
      ),
    ]);
  }
}

// ─── Message bubble ───────────────────────────────────────────────────────────
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.isOwn,
    required this.isStarred,
    required this.accentColor,
    required this.onReply,
    required this.onStar,
    required this.onPin,
  });

  final ChatMessage message;
  final bool isOwn;
  final bool isStarred; // per-user star state, NOT from message.isStarred
  final Color accentColor;
  final void Function(String) onReply;
  final VoidCallback onStar;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment:
            isOwn ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          // Sender name (others only)
          if (!isOwn)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 2),
              child: Text(message.senderName,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      color: accentColor)),
            ),

          // Bubble row: star button + bubble
          Row(
            mainAxisAlignment:
                isOwn ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Star button on the LEFT for own messages
              if (isOwn)
                _StarButton(isStarred: isStarred, onTap: onStar),

              // Bubble
              Flexible(
                child: GestureDetector(
                  onLongPress: () => _showActions(context),
                  child: Container(
                    constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.72),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isOwn ? accentColor : Colors.grey.shade200,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: Radius.circular(isOwn ? 18 : 4),
                        bottomRight: Radius.circular(isOwn ? 4 : 18),
                      ),
                    ),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (message.attachment != null) ...[
                            FileViewerTile(
                              fileName: message.attachment!.fileName,
                              mimeType: message.attachment!.mimeType,
                              fileSizeBytes: message.attachment!.sizeBytes,
                              base64Data: message.attachment!.base64Data,
                              accentColor: isOwn ? Colors.white : accentColor,
                            ),
                            if (message.content.isNotEmpty &&
                                message.content != message.attachment!.fileName)
                              const SizedBox(height: 4),
                          ],
                          if (message.content.isNotEmpty &&
                              message.content != message.attachment?.fileName)
                            Text(message.content,
                                style: TextStyle(
                                    color: isOwn ? Colors.white : Colors.black87,
                                    fontSize: 14)),
                        ]),
                  ),
                ),
              ),

              // Star button on the RIGHT for others' messages
              if (!isOwn)
                _StarButton(isStarred: isStarred, onTap: onStar),
            ],
          ),

          // Timestamp + star indicator
          Padding(
            padding: EdgeInsets.only(
                left: isOwn ? 0 : 12,
                right: isOwn ? 12 : 0,
                top: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isStarred)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(Icons.star_rounded, color: Colors.amber, size: 12),
                  ),
                Text(
                  DateFormat('hh:mm a').format(message.timestamp),
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 36, height: 4,
            margin: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
          ListTile(
            leading: const Icon(Icons.reply_rounded),
            title: const Text('Reply'),
            onTap: () { Navigator.pop(context); onReply(message.id); },
          ),
          ListTile(
            leading: Icon(
              isStarred ? Icons.star_rounded : Icons.star_outline_rounded,
              color: Colors.amber,
            ),
            title: Text(isStarred ? 'Unstar' : 'Star message'),
            onTap: () { Navigator.pop(context); onStar(); },
          ),
          ListTile(
            leading: const Icon(Icons.push_pin_outlined),
            title: const Text('Pin message'),
            onTap: () { Navigator.pop(context); onPin(); },
          ),
        ]),
      ),
    );
  }
}

/// Small tappable star icon shown beside each bubble
class _StarButton extends StatelessWidget {
  const _StarButton({required this.isStarred, required this.onTap});
  final bool isStarred;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Icon(
          isStarred ? Icons.star_rounded : Icons.star_outline_rounded,
          color: isStarred ? Colors.amber : Colors.grey.shade400,
          size: 18,
        ),
      ),
    );
  }
}

// ─── Input bar ────────────────────────────────────────────────────────────────
class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.replyingTo,
    required this.accentColor,
    required this.onCancelReply,
    required this.onSend,
    required this.onAttach,
    required this.onToggleStarred,
    required this.showingStarred,
  });

  final TextEditingController controller;
  final bool sending;
  final String? replyingTo;
  final Color accentColor;
  final VoidCallback onCancelReply;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final VoidCallback onToggleStarred;
  final bool showingStarred;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (replyingTo != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(children: [
              Icon(Icons.reply, size: 14, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                  child: Text('Replying to message',
                      style: TextStyle(fontSize: 12, color: accentColor))),
              GestureDetector(
                onTap: onCancelReply,
                child: const Icon(Icons.close, size: 14, color: Colors.grey),
              ),
            ]),
          ),
        Row(children: [
          // Starred filter toggle
          IconButton(
            onPressed: onToggleStarred,
            icon: Icon(
              showingStarred ? Icons.star_rounded : Icons.star_outline_rounded,
              color: showingStarred ? Colors.amber : Colors.grey.shade500,
            ),
            tooltip: showingStarred ? 'Show all' : 'Show starred',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              controller: controller,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Type a message…',
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: sending ? null : onAttach,
            icon: sending
                ? const SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.attach_file_rounded),
            color: Colors.grey.shade600,
            tooltip: 'Attach files',
          ),
          IconButton(
            onPressed: sending ? null : onSend,
            icon: const Icon(Icons.send_rounded),
            style: IconButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
            ),
          ),
        ]),
      ]),
    );
  }
}
