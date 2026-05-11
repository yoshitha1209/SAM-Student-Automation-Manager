import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/mentor_assignment_service.dart';
import '../screens/cr_teacher_chat_screen.dart';
import '../screens/student_class_chat_screen.dart';

/// Public widget used in CRDashboard for the Chat tab.
/// Tab 1: Class Chat with students.
/// Tab 2: Mentor/Teacher chats — only shows mentors assigned to the CR's classId.
class CRChatOptions extends StatefulWidget {
  const CRChatOptions({super.key, required this.profile});
  final UserProfile profile;

  @override
  State<CRChatOptions> createState() => _CRChatOptionsState();
}

class _CRChatOptionsState extends State<CRChatOptions>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: const Color(0xFF00A896),
          child: TabBar(
            controller: _tab,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(icon: Icon(Icons.groups_rounded), text: 'Class Chat'),
              Tab(icon: Icon(Icons.school_rounded), text: 'Mentor Chats'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
              StudentClassChatScreen(
                profile: widget.profile,
                authService: AuthService(),
              ),
              _CRMentorChatList(profile: widget.profile),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lists mentors assigned to the CR's class — CR taps one to open/create a chat
class _CRMentorChatList extends StatefulWidget {
  const _CRMentorChatList({required this.profile});
  final UserProfile profile;

  @override
  State<_CRMentorChatList> createState() => _CRMentorChatListState();
}

class _CRMentorChatListState extends State<_CRMentorChatList> {
  final ChatService _chatService = ChatService();
  final MentorAssignmentService _assignSvc = MentorAssignmentService();

  Future<void> _openChat(MentorAssignment assignment) async {
    if (widget.profile.classIds.isEmpty) return;
    try {
      final chatId = await _chatService.getOrCreateCRTeacherCourseChat(
        assignment.classId,
        assignment.courseCode,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CRTeacherChatScreen(
            profile: widget.profile,
            chatId: chatId,
            chatTitle: '${assignment.courseCode} — ${assignment.courseName}',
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
    final classId =
        widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;

    if (classId.isEmpty) {
      return const Center(child: Text('No class assigned.'));
    }

    return StreamBuilder<List<MentorAssignment>>(
      stream: _assignSvc.streamForClass(classId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final assignments = snap.data ?? [];
        if (assignments.isEmpty) {
          return const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.school_outlined, size: 56, color: Colors.grey),
              SizedBox(height: 12),
              Text('No mentors assigned to your class yet.',
                  style: TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center),
            ]),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: assignments.length,
          itemBuilder: (context, i) {
            final a = assignments[i];
            return _MentorChatTile(
              assignment: a,
              chatService: _chatService,
              onTap: () => _openChat(a),
            );
          },
        );
      },
    );
  }
}

class _MentorChatTile extends StatelessWidget {
  const _MentorChatTile({
    required this.assignment,
    required this.chatService,
    required this.onTap,
  });
  final MentorAssignment assignment;
  final ChatService chatService;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0x1A7C3AED)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF00A896).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.school_rounded, color: Color(0xFF00A896), size: 22),
        ),
        title: Text(
          '${assignment.courseCode} — ${assignment.courseName}',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Mentor: ${assignment.mentorEmail}',
              style: const TextStyle(fontSize: 11, color: Colors.grey)),
          // Show last message preview from the chat room if it exists
          StreamBuilder<List<ChatRoom>>(
            stream: chatService.streamCRTeacherRoomsForClass(assignment.classId),
            builder: (context, snap) {
              final rooms = snap.data ?? [];
              final room = rooms.where((r) => r.courseId == assignment.courseCode).firstOrNull;
              if (room?.lastMessage == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  room!.lastMessage!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              );
            },
          ),
        ]),
        trailing: StreamBuilder<List<ChatRoom>>(
          stream: chatService.streamCRTeacherRoomsForClass(assignment.classId),
          builder: (context, snap) {
            final rooms = snap.data ?? [];
            final room = rooms.where((r) => r.courseId == assignment.courseCode).firstOrNull;
            if (room?.lastMessageTime == null) {
              return const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey);
            }
            return Text(
              DateFormat('dd MMM').format(room!.lastMessageTime!),
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            );
          },
        ),
        onTap: onTap,
      ),
    );
  }
}
