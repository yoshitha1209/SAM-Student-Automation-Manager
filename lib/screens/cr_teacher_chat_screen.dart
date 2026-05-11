import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../widgets/chat_screen_widget.dart';

class CRTeacherChatScreen extends StatefulWidget {
  const CRTeacherChatScreen({
    super.key,
    required this.profile,
    this.authService,
    this.chatId,
    this.courseId,
    this.chatTitle,
  });

  final UserProfile profile;
  final AuthService? authService;
  final String? chatId;
  final String? courseId;
  final String? chatTitle;

  @override
  State<CRTeacherChatScreen> createState() => _CRTeacherChatScreenState();
}

class _CRTeacherChatScreenState extends State<CRTeacherChatScreen> {
  final ChatService _chatService = ChatService();
  String? _chatId;

  static const _accent = Color(0xFF00A896);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (widget.chatId != null) {
      if (mounted) setState(() => _chatId = widget.chatId);
      return;
    }
    final classId = widget.profile.classIds.isNotEmpty
        ? widget.profile.classIds.first
        : '';
    if (classId.isEmpty) return;
    try {
      final id = widget.courseId != null
          ? await _chatService.getOrCreateCRTeacherCourseChat(
              classId, widget.courseId!)
          : await _chatService.getOrCreateCRTeacherChat(classId);
      if (mounted) setState(() => _chatId = id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Chat error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.chatTitle ??
        (widget.courseId != null
            ? 'Teacher Chat — ${widget.courseId}'
            : 'Teacher Chat');

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: _accent,
        foregroundColor: Colors.white,
      ),
      body: _chatId == null
          ? const Center(child: CircularProgressIndicator())
          : ChatScreenWidget(
              chatId: _chatId!,
              currentUserEmail: widget.profile.email,
              currentUserName: widget.profile.name,
              accentColor: _accent,
              title: title,
            ),
    );
  }
}
