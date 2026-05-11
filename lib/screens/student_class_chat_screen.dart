import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../widgets/chat_screen_widget.dart';

class StudentClassChatScreen extends StatefulWidget {
  const StudentClassChatScreen({
    super.key,
    required this.profile,
    required this.authService,
  });

  final UserProfile profile;
  final AuthService authService;

  @override
  State<StudentClassChatScreen> createState() => _StudentClassChatScreenState();
}

class _StudentClassChatScreenState extends State<StudentClassChatScreen> {
  final ChatService _chatService = ChatService();
  String? _chatId;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final classId = widget.profile.classIds.isNotEmpty
        ? widget.profile.classIds.first
        : '';
    if (classId.isEmpty) return;
    try {
      final id = await _chatService.getOrCreateStudentClassChat(classId);
      await _chatService.joinClassChat(id);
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
    final classId = widget.profile.classIds.isNotEmpty
        ? widget.profile.classIds.first
        : '';

    if (_chatId == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ChatScreenWidget(
      chatId: _chatId!,
      currentUserEmail: widget.profile.email,
      currentUserName: widget.profile.name,
      accentColor: const Color(0xFF00A896),
      title: 'Class Chat — $classId',
    );
  }
}
