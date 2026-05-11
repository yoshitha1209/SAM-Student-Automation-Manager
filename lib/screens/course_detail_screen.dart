import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/announcement_service.dart';
import '../widgets/file_viewer_tile.dart';
import '../services/mentor_service.dart';
import '../services/message_service.dart';

/// Full course detail page — shown when a student/CR taps a course card.
/// Displays Announcements, Materials, Assignments, Evaluations, Messages
/// all filtered by classId + courseCode.
class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({
    super.key,
    required this.classId,
    required this.courseCode,
    required this.courseName,
    required this.mentorName,
  });

  final String classId;
  final String courseCode;
  final String courseName;
  final String mentorName;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.courseCode,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16)),
            Text(widget.courseName,
                style: const TextStyle(fontSize: 12)),
          ],
        ),
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(icon: Icon(Icons.campaign_rounded, size: 18), text: 'Announce'),
            Tab(icon: Icon(Icons.folder_rounded, size: 18), text: 'Materials'),
            Tab(icon: Icon(Icons.assignment_rounded, size: 18), text: 'Assignments'),
            Tab(icon: Icon(Icons.quiz_rounded, size: 18), text: 'Evaluations'),
            Tab(icon: Icon(Icons.chat_rounded, size: 18), text: 'Messages'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _AnnouncementsPane(classId: widget.classId),
          _MaterialsPane(
              classId: widget.classId, courseCode: widget.courseCode),
          _AssignmentsPane(
              classId: widget.classId, courseCode: widget.courseCode),
          _EvaluationsPane(
              classId: widget.classId, courseCode: widget.courseCode),
          _MessagesPane(
              classId: widget.classId, courseCode: widget.courseCode),
        ],
      ),
    );
  }
}

// ─── Announcements pane ───────────────────────────────────────────────────────
class _AnnouncementsPane extends StatelessWidget {
  const _AnnouncementsPane({required this.classId});
  final String classId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Announcement>>(
      stream: AnnouncementService().streamForClass(classId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return _empty(context, Icons.campaign_outlined, 'No announcements.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final a = list[i];
            return _card(
              context,
              icon: Icons.campaign_rounded,
              color: const Color(0xFF2563EB),
              title: a.title,
              subtitle: a.description,
              trailing: DateFormat('dd MMM yyyy').format(a.createdAt),
            );
          },
        );
      },
    );
  }
}

// ─── Materials pane ───────────────────────────────────────────────────────────
class _MaterialsPane extends StatelessWidget {
  const _MaterialsPane(
      {required this.classId, required this.courseCode});
  final String classId;
  final String courseCode;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StudyMaterial>>(
      stream: MentorService().streamMaterials(classId, courseCode),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return _empty(
              context, Icons.folder_open_rounded, 'No materials uploaded.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final m = list[i];
            return FileViewerTile(
              fileName: m.fileName,
              fileSizeBytes: m.fileSize,
              onFetchBase64: () async {
                // Fetch base64 data for the material
                final doc = await FirebaseFirestore.instance
                    .collection('study_materials')
                    .doc(m.id)
                    .get();
                return doc.data()?['base64Data'] as String?;
              },
              accentColor: const Color(0xFF7C3AED),
            );
          },
        );
      },
    );
  }
}

// ─── Assignments pane ─────────────────────────────────────────────────────────
class _AssignmentsPane extends StatelessWidget {
  const _AssignmentsPane(
      {required this.classId, required this.courseCode});
  final String classId;
  final String courseCode;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Assignment>>(
      stream: MentorService().streamAssignments(classId, courseCode),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return _empty(
              context, Icons.assignment_outlined, 'No assignments yet.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final a = list[i];
            final overdue = a.deadline.isBefore(DateTime.now());
            final dueSoon = !overdue &&
                a.deadline.difference(DateTime.now()).inDays <= 3;
            final c = overdue
                ? const Color(0xFFDC2626)
                : dueSoon
                    ? const Color(0xFFD97706)
                    : const Color(0xFF16A34A);
            return _card(
              context,
              icon: Icons.assignment_rounded,
              color: c,
              title: a.title,
              subtitle: a.description,
              trailing:
                  'Due: ${DateFormat('dd MMM yyyy').format(a.deadline)}',
              trailingColor: c,
            );
          },
        );
      },
    );
  }
}

// ─── Evaluations pane ─────────────────────────────────────────────────────────
class _EvaluationsPane extends StatelessWidget {
  const _EvaluationsPane(
      {required this.classId, required this.courseCode});
  final String classId;
  final String courseCode;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Evaluation>>(
      stream: MentorService().streamEvaluations(classId, courseCode),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return _empty(
              context, Icons.quiz_outlined, 'No evaluations scheduled.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final e = list[i];
            final typeColor = e.type == 'quiz'
                ? const Color(0xFF7C3AED)
                : e.type == 'lab'
                    ? const Color(0xFF2563EB)
                    : const Color(0xFFD97706);
            final label =
                '${e.type[0].toUpperCase()}${e.type.substring(1)}'
                '${e.quizNumber != null ? ' — ${e.quizNumber}' : ''}';
            return _card(
              context,
              icon: Icons.quiz_rounded,
              color: typeColor,
              title: label,
              subtitle:
                  '${e.fromTime}–${e.toTime} @ ${e.venue}\n${e.syllabusText.isNotEmpty ? e.syllabusText : ''}',
              trailing: DateFormat('dd MMM yyyy').format(e.date),
            );
          },
        );
      },
    );
  }
}

// ─── Messages pane ────────────────────────────────────────────────────────────
class _MessagesPane extends StatelessWidget {
  const _MessagesPane(
      {required this.classId, required this.courseCode});
  final String classId;
  final String courseCode;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CourseMessage>>(
      stream: MessageService().streamMessages(classId, courseCode),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return _empty(context, Icons.chat_outlined, 'No messages yet.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final m = list[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: const Color(0xFF7C3AED)
                              .withValues(alpha: 0.15),
                          child: Text(
                            m.senderName.isNotEmpty
                                ? m.senderName[0].toUpperCase()
                                : 'M',
                            style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF7C3AED),
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.senderName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13)),
                              Text(
                                DateFormat('dd MMM, hh:mm a')
                                    .format(m.createdAt),
                                style: const TextStyle(
                                    fontSize: 10, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(m.text,
                        style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ─── Shared helpers ───────────────────────────────────────────────────────────
Widget _empty(BuildContext context, IconData icon, String label) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 56,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.35)),
          const SizedBox(height: 12),
          Text(label,
              style: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.6))),
        ],
      ),
    );

Widget _card(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String title,
  required String subtitle,
  required String trailing,
  Color? trailingColor,
}) =>
    Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 12, color: Colors.grey),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis),
                  ],
                  const SizedBox(height: 4),
                  Text(trailing,
                      style: TextStyle(
                          fontSize: 11,
                          color: trailingColor ?? Colors.grey,
                          fontWeight: trailingColor != null
                              ? FontWeight.w600
                              : FontWeight.normal)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
