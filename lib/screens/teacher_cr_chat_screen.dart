import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../services/chat_service.dart';
import '../widgets/chat_screen_widget.dart';

/// Teacher-side chat: pick a class ID → see all CR-Teacher rooms for that class
/// → open a room to chat with the CR.
class TeacherCRChatScreen extends StatefulWidget {
  const TeacherCRChatScreen({super.key, required this.profile});
  final UserProfile profile;

  @override
  State<TeacherCRChatScreen> createState() => _TeacherCRChatScreenState();
}

class _TeacherCRChatScreenState extends State<TeacherCRChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _classCtrl = TextEditingController();

  static const _accent = Color(0xFF00A896);

  String _searchedClassId = '';

  @override
  void initState() {
    super.initState();
    // Pre-fill with first assigned class if available
    if (widget.profile.classIds.isNotEmpty) {
      _classCtrl.text = widget.profile.classIds.first;
      _searchedClassId = widget.profile.classIds.first;
    }
  }

  @override
  void dispose() {
    _classCtrl.dispose();
    super.dispose();
  }

  void _search() {
    final id = _classCtrl.text.trim().toUpperCase();
    if (id.isEmpty) return;
    setState(() => _searchedClassId = id);
  }

  Future<void> _openOrCreateChat(String classId, {String? courseId}) async {
    try {
      final chatId = courseId != null
          ? await _chatService.getOrCreateCRTeacherCourseChat(classId, courseId)
          : await _chatService.getOrCreateCRTeacherChat(classId);
      if (!mounted) return;
      final title = courseId != null
          ? 'CR Chat — $classId / $courseId'
          : 'CR Chat — $classId';
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _TeacherChatPage(
            chatId: chatId,
            title: title,
            profile: widget.profile,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        // ── Class ID search bar ──────────────────────────────────────────
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _accent,
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Message CR',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('Enter a class ID to find or start a chat with its CR.',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _classCtrl,
                    textCapitalization: TextCapitalization.characters,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: 'Class ID (e.g. CSE-A)',
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _search,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _accent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                  child: const Text('Search'),
                ),
              ]),
              // Quick-access chips for assigned classes
              if (widget.profile.classIds.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: widget.profile.classIds.map((id) {
                    final selected = _searchedClassId == id;
                    return ActionChip(
                      label: Text(id,
                          style: TextStyle(
                              fontSize: 12,
                              color: selected ? _accent : Colors.white,
                              fontWeight: FontWeight.w600)),
                      backgroundColor:
                          selected ? Colors.white : Colors.white24,
                      onPressed: () {
                        _classCtrl.text = id;
                        setState(() => _searchedClassId = id);
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),

        // ── Chat rooms for searched class ────────────────────────────────
        Expanded(
          child: _searchedClassId.isEmpty
              ? const Center(
                  child: Text('Enter a class ID above to find CR chats.',
                      style: TextStyle(color: Colors.grey)))
              : StreamBuilder<List<ChatRoom>>(
                  stream: _chatService
                      .streamCRTeacherRoomsForClass(_searchedClassId),
                  builder: (context, snap) {
                    final rooms = snap.data ?? [];
                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        // ── Start new general chat ──────────────────────
                        _RoomTile(
                          icon: Icons.chat_rounded,
                          title: 'General CR Chat',
                          subtitle: 'Class: $_searchedClassId',
                          color: _accent,
                          onTap: () =>
                              _openOrCreateChat(_searchedClassId),
                        ),
                        const SizedBox(height: 8),
                        // ── Existing course-specific rooms ──────────────
                        if (rooms.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text('Course Chats',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: Colors.grey.shade600)),
                          ),
                          ...rooms
                              .where((r) => r.courseId != null)
                              .map((r) => Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: 8),
                                    child: _RoomTile(
                                      icon: Icons.menu_book_rounded,
                                      title:
                                          'Course: ${r.courseId}',
                                      subtitle: r.lastMessage ??
                                          'No messages yet',
                                      color: const Color(0xFF00A896),
                                      trailing: r.lastMessageTime != null
                                          ? DateFormat('dd MMM')
                                              .format(r.lastMessageTime!)
                                          : null,
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => _TeacherChatPage(
                                            chatId: r.id,
                                            title:
                                                'CR Chat — ${r.courseId}',
                                            profile: widget.profile,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )),
                        ],
                        // ── Start a course-specific chat ────────────────
                        const SizedBox(height: 8),
                        _NewCourseChatTile(
                          classId: _searchedClassId,
                          onOpen: (courseId) =>
                              _openOrCreateChat(_searchedClassId,
                                  courseId: courseId),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: 0.2))),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12)),
        trailing: trailing != null
            ? Text(trailing!,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500))
            : const Icon(Icons.arrow_forward_ios_rounded,
                size: 14, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }
}

class _NewCourseChatTile extends StatefulWidget {
  const _NewCourseChatTile(
      {required this.classId, required this.onOpen});
  final String classId;
  final void Function(String courseId) onOpen;

  @override
  State<_NewCourseChatTile> createState() => _NewCourseChatTileState();
}

class _NewCourseChatTileState extends State<_NewCourseChatTile> {
  final _ctrl = TextEditingController();
  bool _expanded = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.grey.shade300)),
      child: Column(children: [
        ListTile(
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.add_rounded, color: Colors.grey, size: 22),
          ),
          title: const Text('New Course Chat',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          subtitle: const Text('Start a course-specific chat with CR',
              style: TextStyle(fontSize: 12)),
          trailing: Icon(
              _expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: Colors.grey),
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    hintText: 'Course code (e.g. CS301)',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  if (_ctrl.text.trim().isNotEmpty) {
                    widget.onOpen(_ctrl.text.trim().toUpperCase());
                    _ctrl.clear();
                    setState(() => _expanded = false);
                  }
                },
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF00A896)),
                child: const Text('Open'),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// Full-screen chat page used by teacher
class _TeacherChatPage extends StatelessWidget {
  const _TeacherChatPage({
    required this.chatId,
    required this.title,
    required this.profile,
  });
  final String chatId;
  final String title;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: const Color(0xFF00A896),
        foregroundColor: Colors.white,
      ),
      body: ChatScreenWidget(
        chatId: chatId,
        currentUserEmail: profile.email,
        currentUserName: profile.name,
        accentColor: const Color(0xFF00A896),
        title: title,
      ),
    );
  }
}
