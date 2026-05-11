import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../screens/cr_teacher_chat_screen.dart';

class _CRTeacherChatOptions extends StatefulWidget {
  const _CRTeacherChatOptions({required this.profile});
  final UserProfile profile;

  @override
  State<_CRTeacherChatOptions> createState() => _CRTeacherChatOptionsState();
}

class _CRTeacherChatOptionsState extends State<_CRTeacherChatOptions> {
  final ChatService _chatService = ChatService();
  final TextEditingController _courseCtrl = TextEditingController();
  String? _selectedCourseId;
  List<ChatRoom> _chatRooms = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadChatRooms();
  }

  @override
  void dispose() {
    _courseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadChatRooms() async {
    if (!mounted) return;
    
    setState(() => _loading = true);
    
    try {
      final rooms = await _chatService.streamUserChatRooms().first;
      if (mounted) {
        setState(() {
          _chatRooms = rooms;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load chat rooms: $e')),
        );
      }
    }
  }

  Future<void> _createGeneralChat() async {
    if (!widget.profile.isCR || widget.profile.classIds.isEmpty) return;
    
    try {
      final chatId = await _chatService.getOrCreateCRTeacherChat(widget.profile.classIds.first);
      
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CRTeacherChatScreen(
              profile: widget.profile,
              authService: AuthService(),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create chat: $e')),
        );
      }
    }
  }

  Future<void> _createCourseChat(String courseId) async {
    if (!widget.profile.isCR || widget.profile.classIds.isEmpty) return;
    
    try {
      final chatId = await _chatService.getOrCreateCRTeacherCourseChat(
        widget.profile.classIds.first,
        courseId,
      );
      
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CRTeacherChatScreen(
              profile: widget.profile,
              authService: AuthService(),
              chatId: chatId,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create course chat: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Header with course selection
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF7C3AED),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: Column(
              children: [
                const Text(
                  'CR-Teacher Chats',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                // Course selector
                if (widget.profile.isCR && widget.profile.classIds.isNotEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.search, color: Colors.grey.shade600),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _courseCtrl,
                                  decoration: const InputDecoration(
                                    hintText: 'Search or enter course ID...',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () {
                          if (_courseCtrl.text.trim().isNotEmpty) {
                            _createCourseChat(_courseCtrl.text.trim());
                            _courseCtrl.clear();
                          }
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Create'),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                // General chat button
                if (widget.profile.isCR)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _createGeneralChat,
                      icon: const Icon(Icons.chat),
                      label: const Text('General Class Chat'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF7C3AED),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          
          // Chat rooms list
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _chatRooms.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.chat_outlined, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'No chat rooms yet',
                              style: TextStyle(fontSize: 18, color: Colors.grey),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Create a general chat or course-specific chat to get started',
                              style: TextStyle(fontSize: 14, color: Colors.grey),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _chatRooms.length,
                        itemBuilder: (context, index) {
                          final room = _chatRooms[index];
                          return _ChatRoomCard(
                            room: room,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => CRTeacherChatScreen(
                                    profile: widget.profile,
                                    authService: AuthService(),
                                    chatId: room.id,
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _ChatRoomCard extends StatelessWidget {
  const _ChatRoomCard({
    required this.room,
    required this.onTap,
  });

  final ChatRoom room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  room.type == ChatType.crTeacher ? Icons.chat_rounded : Icons.group_rounded,
                  color: const Color(0xFF7C3AED),
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.type == ChatType.crTeacher ? 'General Chat' : 'Course Chat',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                    if (room.courseId != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Course: ${room.courseId}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                    if (room.lastMessage != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        room.lastMessage!,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (room.lastMessageTime != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        DateFormat('dd MMM, hh:mm a').format(room.lastMessageTime!),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
