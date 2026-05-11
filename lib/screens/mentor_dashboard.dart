import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/cr_service.dart';
import '../services/announcement_service.dart';
import '../services/mentor_service.dart';
import '../services/mentor_assignment_service.dart';
import '../services/message_service.dart';
import '../widgets/chat_screen_widget.dart';
import '../widgets/editable_profile_tab.dart';
import '../widgets/file_viewer_tile.dart';
import '../widgets/sam_app_shell.dart';

const _kPrimary = Color(0xFF00A896);
const _kGreen   = Color(0xFF16A34A);
const _kOrange  = Color(0xFFD97706);
const _kRed     = Color(0xFFDC2626);
const _kBlue    = Color(0xFF00A896);

// ─── Root ─────────────────────────────────────────────────────────────────────
class MentorDashboard extends StatelessWidget {
  const MentorDashboard({super.key, required this.authService, required this.profile});
  static const String routeName = '/dashboard/mentor';
  final AuthService authService;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return SamAppShell(
      profile: profile,
      authService: authService,
      roleLabel: 'Mentor',
      avatarIcon: Icons.smart_toy_rounded,
      headerGradientColors: const [Color(0xFF007A6E), _kPrimary],
      pages: [
        SamShellPage(title: 'Dashboard', icon: Icons.dashboard_rounded,
            child: _MentorHome(profile: profile)),
        SamShellPage(title: 'Materials', icon: Icons.folder_rounded,
            child: _StudyMaterialsTab(profile: profile)),
        SamShellPage(title: 'Assignments', icon: Icons.assignment_rounded,
            child: _AssignmentsTab(profile: profile)),
        SamShellPage(title: 'Evaluations', icon: Icons.quiz_rounded,
            child: _EvaluationsTab(profile: profile)),
        SamShellPage(title: 'Notifications', icon: Icons.notifications_rounded,
            child: _MentorNotificationsTab(profile: profile)),
        SamShellPage(title: 'Messages', icon: Icons.chat_rounded,
            child: _MentorMessagesTab(profile: profile)),
        SamShellPage(title: 'Chat with CR', icon: Icons.forum_rounded,
            child: _MentorCRChatTab(profile: profile)),
        SamShellPage(title: 'Profile', icon: Icons.person_rounded,
            child: EditableProfileTab(profile: profile, accentColor: _kPrimary, showDepartment: true)),
      ],
    );
  }
}

// ─── Home ─────────────────────────────────────────────────────────────────────
class _MentorHome extends StatelessWidget {
  const _MentorHome({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Welcome banner
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF007A6E), _kPrimary]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              child: Text(profile.name.isNotEmpty ? profile.name[0].toUpperCase() : 'M',
                  style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Welcome,', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
              Text(profile.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              if (profile.classIds.isNotEmpty)
                Text(profile.classIds.join(', '), style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
            ])),
          ]),
        ),
        const SizedBox(height: 20),
        // CR info for each assigned class
        _CRInfoSection(profile: profile),
        const SizedBox(height: 20),
        _MyCoursesSummary(profile: profile),
      ]),
    );
  }
}

/// Shows the CR details for each class the mentor is assigned to
class _CRInfoSection extends StatelessWidget {
  const _CRInfoSection({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    if (profile.classIds.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Class Representatives',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        ...profile.classIds.map((classId) => _CRCard(classId: classId)),
      ],
    );
  }
}

class _CRCard extends StatelessWidget {
  const _CRCard({required this.classId});
  final String classId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: CRService().streamCRsForClass(classId),
      builder: (context, snap) {
        final crs = snap.data ?? [];
        if (crs.isEmpty) {
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _kPrimary.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.badge_outlined, color: _kPrimary, size: 20),
              ),
              title: Text('Class $classId', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              subtitle: const Text('No CR assigned yet', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ),
          );
        }
        return Column(
          children: crs.map((cr) {
            final name = (cr['name'] as String?) ?? cr['email'] as String? ?? '—';
            final email = cr['email'] as String? ?? '';
            final phone = (cr['phoneNumber'] as String?) ?? '';
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: _kPrimary.withValues(alpha: 0.2)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: _kPrimary.withValues(alpha: 0.12),
                    child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'C',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: _kPrimary, fontSize: 16)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: _kPrimary, borderRadius: BorderRadius.circular(8)),
                        child: Text('CR · $classId',
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    Text(email, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    if (phone.isNotEmpty)
                      Text(phone, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ])),
                  // Chat button — navigates to the Chat with CR tab
                  IconButton(
                    icon: const Icon(Icons.chat_rounded, color: _kPrimary),
                    tooltip: 'Chat with CR',
                    onPressed: () {
                      // Show a dialog to pick a course for this class
                      showDialog(
                        context: context,
                        builder: (_) => _PickCourseDialog(
                          classId: classId,
                          mentorEmail: email,
                          mentorName: name,
                        ),
                      );
                    },
                  ),
                ]),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _MyCoursesSummary extends StatelessWidget {
  const _MyCoursesSummary({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MentorAssignment>>(
      stream: MentorAssignmentService().streamForMentor(profile.email),
      builder: (context, snap) {
        final list = snap.data ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('My Courses', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          ...list.map((a) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _kPrimary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.menu_book_rounded, color: _kPrimary, size: 20)),
              title: Text('${a.courseCode} — ${a.courseName}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              subtitle: Text('Class: ${a.classId}', style: const TextStyle(fontSize: 11)),
            ),
          )),
        ]);
      },
    );
  }
}

// ─── Study Materials Tab ──────────────────────────────────────────────────────
class _StudyMaterialsTab extends StatefulWidget {
  const _StudyMaterialsTab({required this.profile});
  final UserProfile profile;
  @override State<_StudyMaterialsTab> createState() => _StudyMaterialsTabState();
}

class _StudyMaterialsTabState extends State<_StudyMaterialsTab> {
  final _svc = MentorService();
  final _assignSvc = MentorAssignmentService();
  double? _uploadProgress;
  String? _uploadingName;

  Future<void> _upload(MentorAssignment course) async {
    final file = await _svc.pickAnyFile();
    if (file == null || !mounted) return;
    setState(() { _uploadProgress = 0.0; _uploadingName = file.name; });
    try {
      await _svc.uploadMaterial(classId: course.classId, courseCode: course.courseCode, file: file,
          onProgress: (p) { if (mounted) setState(() => _uploadProgress = p); });
      if (!mounted) return;
      _snack('${file.name} uploaded.', ok: true);
    } catch (e) {
      if (!mounted) return;
      _snack('Upload failed: $e', ok: false);
    } finally {
      if (mounted) setState(() { _uploadProgress = null; _uploadingName = null; });
    }
  }

  void _snack(String msg, {required bool ok}) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: ok ? _kGreen : _kRed, behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MentorAssignment>>(
      stream: _assignSvc.streamForMentor(widget.profile.email),
      builder: (context, snap) {
        final courses = snap.data ?? [];
        if (courses.isEmpty) return const Center(child: Text('No courses assigned yet.'));
        return ListView(padding: const EdgeInsets.all(16), children: [
          if (_uploadProgress != null) ...[
            Card(color: _kBlue.withValues(alpha: 0.08), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Uploading: $_uploadingName', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                ClipRRect(borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: _uploadProgress, minHeight: 6,
                        backgroundColor: _kBlue.withValues(alpha: 0.15),
                        valueColor: const AlwaysStoppedAnimation(_kBlue))),
                const SizedBox(height: 4),
                Text('${((_uploadProgress ?? 0) * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(fontSize: 11, color: _kBlue)),
              ]))),
            const SizedBox(height: 12),
          ],
          ...courses.map((c) => _CourseMaterialSection(course: c, svc: _svc,
              onUpload: () => _upload(c), uploading: _uploadProgress != null)),
        ]);
      },
    );
  }
}

class _CourseMaterialSection extends StatelessWidget {
  const _CourseMaterialSection({required this.course, required this.svc, required this.onUpload, required this.uploading});
  final MentorAssignment course; final MentorService svc;
  final VoidCallback onUpload; final bool uploading;

  @override
  Widget build(BuildContext context) {
    return Card(margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _kPrimary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.folder_rounded, color: _kPrimary, size: 20)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${course.courseCode} — ${course.courseName}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            Text('Class: ${course.classId}', style: const TextStyle(fontSize: 11)),
          ])),
          FilledButton.icon(onPressed: uploading ? null : onUpload,
              icon: const Icon(Icons.upload_rounded, size: 16),
              label: const Text('Upload', style: TextStyle(fontSize: 12)),
              style: FilledButton.styleFrom(backgroundColor: _kPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap)),
        ]),
        const SizedBox(height: 12),
        StreamBuilder<List<StudyMaterial>>(
          stream: svc.streamMaterials(course.classId, course.courseCode),
          builder: (context, snap) {
            final list = snap.data ?? [];
            if (list.isEmpty) return const Text('No materials uploaded yet.', style: TextStyle(fontSize: 12, color: Colors.grey));
            return Column(children: list.map((m) => _MaterialTile(material: m, onDelete: () => svc.deleteMaterial(m.id))).toList());
          },
        ),
      ])),
    );
  }
}

class _MaterialTile extends StatelessWidget {
  const _MaterialTile({required this.material, required this.onDelete});
  final StudyMaterial material; final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final svc = MentorService();
    return Stack(children: [
      FileViewerTile(
        fileName: material.fileName,
        fileSizeBytes: material.fileSize,
        accentColor: _kPrimary,
        onFetchBase64: () async {
          final bytes = await svc.downloadMaterial(material.id);
          if (bytes == null) return null;
          return base64Encode(bytes);
        },
      ),
      Positioned(right: 0, top: 0,
        child: IconButton(
          icon: const Icon(Icons.delete_outline_rounded, color: _kRed, size: 18),
          onPressed: onDelete,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        )),
    ]);
  }
}

// ─── Assignments Tab ──────────────────────────────────────────────────────────
class _AssignmentsTab extends StatefulWidget {
  const _AssignmentsTab({required this.profile});
  final UserProfile profile;
  @override State<_AssignmentsTab> createState() => _AssignmentsTabState();
}

class _AssignmentsTabState extends State<_AssignmentsTab> {
  final _svc = MentorService();
  final _assignSvc = MentorAssignmentService();

  void _showCreate(MentorAssignment course) {
    showModalBottomSheet<void>(context: context, isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => _CreateAssignmentSheet(course: course, svc: _svc));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MentorAssignment>>(
      stream: _assignSvc.streamForMentor(widget.profile.email),
      builder: (context, snap) {
        final courses = snap.data ?? [];
        if (courses.isEmpty) return const Center(child: Text('No courses assigned yet.'));
        return ListView(padding: const EdgeInsets.all(16), children: courses.map((course) => Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _kBlue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.assignment_rounded, color: _kBlue, size: 20)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${course.courseCode} — ${course.courseName}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('Class: ${course.classId}', style: const TextStyle(fontSize: 11)),
              ])),
              FilledButton.icon(onPressed: () => _showCreate(course),
                  icon: const Icon(Icons.add_rounded, size: 16), label: const Text('Add', style: TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(backgroundColor: _kBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap)),
            ]),
            const SizedBox(height: 12),
            StreamBuilder<List<Assignment>>(
              stream: _svc.streamAssignments(course.classId, course.courseCode),
              builder: (context, aSnap) {
                final list = aSnap.data ?? [];
                if (list.isEmpty) return const Text('No assignments yet.', style: TextStyle(fontSize: 12, color: Colors.grey));
                return Column(children: list.map((a) {
                  final overdue = a.deadline.isBefore(DateTime.now());
                  final dueSoon = !overdue && a.deadline.difference(DateTime.now()).inDays <= 3;
                  final c = overdue ? _kRed : dueSoon ? _kOrange : _kGreen;
                  return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: c.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.withValues(alpha: 0.3))),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        Text('Due: ${DateFormat('dd MMM yyyy, hh:mm a').format(a.deadline)}', style: TextStyle(fontSize: 11, color: c)),
                      ])),
                      IconButton(icon: const Icon(Icons.delete_outline_rounded, color: _kRed, size: 18),
                          onPressed: () => _svc.deleteAssignment(a.id), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
                    ]),
                  );
                }).toList());
              },
            ),
          ])),
        )).toList());
      },
    );
  }
}

class _CreateAssignmentSheet extends StatefulWidget {
  const _CreateAssignmentSheet({required this.course, required this.svc});
  final MentorAssignment course; final MentorService svc;
  @override State<_CreateAssignmentSheet> createState() => _CreateAssignmentSheetState();
}

class _CreateAssignmentSheetState extends State<_CreateAssignmentSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl  = TextEditingController();
  DateTime?  _deadline;
  TimeOfDay? _deadlineTime;
  bool _saving = false;

  @override void dispose() { _titleCtrl.dispose(); _descCtrl.dispose(); super.dispose(); }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final date = await showDatePicker(context: context,
        initialDate: now.add(const Duration(days: 7)), firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (!mounted) return;
    setState(() { _deadline = date; _deadlineTime = time; });
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty || _deadline == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill title and deadline.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final t = _deadlineTime ?? const TimeOfDay(hour: 23, minute: 59);
      await widget.svc.createAssignment(
        title: _titleCtrl.text.trim(), description: _descCtrl.text.trim(),
        deadline: DateTime(_deadline!.year, _deadline!.month, _deadline!.day, t.hour, t.minute),
        classId: widget.course.classId, courseCode: widget.course.courseCode,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Assignment created.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 16, left: 16, right: 16, top: 16),
      child: SafeArea(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('New Assignment — ${widget.course.courseCode}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        TextField(controller: _titleCtrl, decoration: InputDecoration(labelText: 'Title',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
        const SizedBox(height: 10),
        TextField(controller: _descCtrl, maxLines: 3, decoration: InputDecoration(labelText: 'Description',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
        const SizedBox(height: 10),
        InkWell(onTap: _pickDeadline, borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: InputDecoration(labelText: 'Deadline', prefixIcon: const Icon(Icons.schedule_rounded),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            child: Text(_deadline == null ? 'Select date & time'
                : '${DateFormat('dd MMM yyyy').format(_deadline!)} ${_deadlineTime?.format(context) ?? ''}',
                style: Theme.of(context).textTheme.bodyMedium),
          )),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_rounded), label: Text(_saving ? 'Saving…' : 'Create Assignment'),
            style: FilledButton.styleFrom(backgroundColor: _kBlue, padding: const EdgeInsets.symmetric(vertical: 14)))),
      ])),
    );
  }
}

// ─── Evaluations Tab ──────────────────────────────────────────────────────────
class _EvaluationsTab extends StatefulWidget {
  const _EvaluationsTab({required this.profile});
  final UserProfile profile;
  @override State<_EvaluationsTab> createState() => _EvaluationsTabState();
}

class _EvaluationsTabState extends State<_EvaluationsTab> {
  final _svc = MentorService();
  final _assignSvc = MentorAssignmentService();

  void _showAdd(MentorAssignment course) {
    showModalBottomSheet<void>(context: context, isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => _AddEvaluationSheet(course: course, svc: _svc));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MentorAssignment>>(
      stream: _assignSvc.streamForMentor(widget.profile.email),
      builder: (context, snap) {
        final courses = snap.data ?? [];
        if (courses.isEmpty) return const Center(child: Text('No courses assigned yet.'));
        return ListView(padding: const EdgeInsets.all(16), children: courses.map((course) => Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _kOrange.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.quiz_rounded, color: _kOrange, size: 20)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${course.courseCode} — ${course.courseName}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('Class: ${course.classId}', style: const TextStyle(fontSize: 11)),
              ])),
              FilledButton.icon(onPressed: () => _showAdd(course),
                  icon: const Icon(Icons.add_rounded, size: 16), label: const Text('Add Evaluation', style: TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(backgroundColor: _kOrange,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap)),
            ]),
            const SizedBox(height: 12),
            StreamBuilder<List<Evaluation>>(
              stream: _svc.streamEvaluations(course.classId, course.courseCode),
              builder: (context, eSnap) {
                final list = eSnap.data ?? [];
                if (list.isEmpty) return const Text('No evaluations scheduled.', style: TextStyle(fontSize: 12, color: Colors.grey));
                return Column(children: list.map((e) => Container(
                  margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _kOrange.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _kOrange.withValues(alpha: 0.3))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${e.type[0].toUpperCase()}${e.type.substring(1)}'
                            '${e.quizNumber != null ? ' — ${e.quizNumber}' : ''}',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        Text('${DateFormat('dd MMM yyyy').format(e.date)} ${e.fromTime}–${e.toTime} @ ${e.venue}',
                            style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      ])),
                      IconButton(icon: const Icon(Icons.delete_outline_rounded, color: _kRed, size: 18),
                          onPressed: () => _svc.deleteEvaluation(e.id), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
                    ]),
                    // Show downloadable evaluation materials
                    if (e.materials.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...e.materials.map((m) => FileViewerTile(
                        fileName: m['fileName'] ?? 'file',
                        base64Data: m['base64Data'],
                        fileSizeBytes: int.tryParse(m['size'] ?? '0') ?? 0,
                        accentColor: _kOrange,
                      )),
                    ],
                  ]),
                )).toList());
              },
            ),
          ])),
        )).toList());
      },
    );
  }
}

// ─── Add Evaluation Sheet ─────────────────────────────────────────────────────
class _AddEvaluationSheet extends StatefulWidget {
  const _AddEvaluationSheet({required this.course, required this.svc});
  final MentorAssignment course;
  final MentorService svc;
  @override State<_AddEvaluationSheet> createState() => _AddEvaluationSheetState();
}

class _AddEvaluationSheetState extends State<_AddEvaluationSheet> {
  DateTime?  _date;
  bool       _dateValid = false;
  TimeOfDay  _fromTime  = const TimeOfDay(hour: 8,  minute: 15);
  TimeOfDay  _toTime    = const TimeOfDay(hour: 9,  minute: 15);
  final _venueCtrl    = TextEditingController();
  final _syllabusCtrl = TextEditingController();
  final _commentsCtrl = TextEditingController();
  String  _type       = 'quiz';
  String? _quizNumber;
  final List<PlatformFile> _materials = [];
  bool _saving    = false;
  bool _submitted = false;

  static const _types    = ['quiz', 'lab', 'project'];
  static const _quizNums = ['Quiz 1', 'Quiz 2', 'Quiz 3'];
  static const _minMins  = 8 * 60 + 15;
  static const _maxMins  = 15 * 60 + 30;

  @override
  void dispose() { _venueCtrl.dispose(); _syllabusCtrl.dispose(); _commentsCtrl.dispose(); super.dispose(); }

  int _mins(TimeOfDay t) => t.hour * 60 + t.minute;

  String _fmt(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  bool get _timeValid =>
      _mins(_fromTime) >= _minMins && _mins(_fromTime) <= _maxMins &&
      _mins(_toTime)   >= _minMins && _mins(_toTime)   <= _maxMins &&
      _mins(_toTime)   >  _mins(_fromTime);

  Future<void> _pickDate() async {
    final now     = DateTime.now();
    // Strip time component so comparison is date-only
    final today   = DateTime(now.year, now.month, now.day);
    final minDate = today.add(const Duration(days: 7));

    final picked = await showDatePicker(
      context: context,
      // Calendar opens on the earliest allowed date — user cannot scroll back
      initialDate: minDate,
      // firstDate = minDate means the calendar physically disables all earlier dates
      firstDate: minDate,
      lastDate: today.add(const Duration(days: 365)),
      helpText: '⚠️  Must be at least 7 days from today',
      fieldLabelText: 'Evaluation Date',
      fieldHintText: 'dd/mm/yyyy',
      // Show the constraint message inside the calendar header
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: _kOrange,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;

    // Double-check (belt-and-suspenders) — should never trigger since firstDate=minDate
    if (picked.isBefore(minDate)) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(children: [
            Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _kRed.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.warning_amber_rounded, color: _kRed, size: 22)),
            const SizedBox(width: 10),
            const Expanded(child: Text('Cannot Schedule',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ]),
          content: const Text(
            "Oops! You can't schedule evaluation. "
            "It must be planned at least one week in advance.",
            style: TextStyle(fontSize: 14, height: 1.6),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(backgroundColor: _kOrange),
              child: const Text('OK, Got it'),
            ),
          ],
        ),
      );
      return;
    }
    setState(() { _date = picked; _dateValid = true; });
  }

  Future<void> _pickTime({required bool isFrom}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isFrom ? _fromTime : _toTime,
      helpText: 'Allowed: 8:15 AM – 3:30 PM only',
      // Use dial mode so user sees the clock face
      initialEntryMode: TimePickerEntryMode.dial,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(primary: _kOrange),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;

    final m = _mins(picked);

    // Strict enforcement — show blocking dialog if outside 8:15 AM – 3:30 PM
    if (m < _minMins || m > _maxMins) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(children: [
            Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _kRed.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.access_time_rounded, color: _kRed, size: 22)),
            const SizedBox(width: 10),
            const Expanded(child: Text('Invalid Time',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ]),
          content: RichText(
            text: const TextSpan(
              style: TextStyle(fontSize: 14, height: 1.6, color: Colors.black87),
              children: [
                TextSpan(text: 'Time must be between '),
                TextSpan(text: '8:15 AM', style: TextStyle(fontWeight: FontWeight.bold, color: _kOrange)),
                TextSpan(text: ' and '),
                TextSpan(text: '3:30 PM', style: TextStyle(fontWeight: FontWeight.bold, color: _kOrange)),
                TextSpan(text: '.\n\nPlease select a time within the allowed range.'),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(backgroundColor: _kOrange),
              child: const Text('Pick Again'),
            ),
          ],
        ),
      );
      return; // do NOT update state — keep previous valid time
    }

    // Valid time — also enforce To > From
    if (!isFrom) {
      final fromMins = _mins(_fromTime);
      if (m <= fromMins) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(children: [
              Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _kRed.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.access_time_rounded, color: _kRed, size: 22)),
              const SizedBox(width: 10),
              const Expanded(child: Text('Invalid Range',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            ]),
            content: Text(
              '"To" time (${_fmt(picked)}) must be after "From" time (${_fmt(_fromTime)}).',
              style: const TextStyle(fontSize: 14, height: 1.6),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(backgroundColor: _kOrange),
                child: const Text('Pick Again'),
              ),
            ],
          ),
        );
        return;
      }
    }

    setState(() {
      if (isFrom) {
        _fromTime = picked;
        // Auto-push toTime forward if it's now <= fromTime
        if (_mins(_toTime) <= m) {
          final newHour = (picked.hour + 1).clamp(8, 15);
          _toTime = TimeOfDay(hour: newHour, minute: picked.minute);
          // Clamp to max
          if (_mins(_toTime) > _maxMins) _toTime = const TimeOfDay(hour: 15, minute: 30);
        }
      } else {
        _toTime = picked;
      }
    });
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
    if (result == null || !mounted) return;
    setState(() {
      for (final f in result.files) {
        if (!_materials.any((m) => m.name == f.name)) _materials.add(f);
      }
    });
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (!_dateValid || _date == null) { _snack('Select a valid date (7+ days ahead).'); return; }
    if (!_timeValid) { _snack('Check times — 8:15 AM–3:30 PM, To must be after From.'); return; }
    if (_venueCtrl.text.trim().isEmpty) { _snack('Please enter a venue.'); return; }
    setState(() => _saving = true);
    try {
      await widget.svc.createEvaluation(
        classId: widget.course.classId, courseCode: widget.course.courseCode,
        date: _date!, fromTime: _fmt(_fromTime), toTime: _fmt(_toTime),
        venue: _venueCtrl.text.trim(), type: _type,
        quizNumber: _type == 'quiz' ? _quizNumber : null,
        syllabusText: _syllabusCtrl.text.trim(),
        materialFiles: _materials,
        comments: _commentsCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Evaluation scheduled and students notified.'), backgroundColor: _kGreen));
    } catch (e) {
      if (!mounted) return;
      _snack('Error: $e');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false, initialChildSize: 0.85, maxChildSize: 0.97,
      builder: (_, ctrl) => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Column(children: [
          Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          Row(children: [
            Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _kOrange.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.event_note_rounded, color: _kOrange)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Add Evaluation', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              Text('${widget.course.courseCode} — ${widget.course.classId}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ])),
          ]),
        ])),
        const SizedBox(height: 10),
        const Divider(height: 1),
        Expanded(child: ListView(controller: ctrl, padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
          // 1. Date
          _label('1. Evaluation Date *'),
          const SizedBox(height: 8),
          // Prominent constraint banner — always visible above the calendar button
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kRed.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kRed.withValues(alpha: 0.3), width: 1.5),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.warning_amber_rounded, color: _kRed, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Strict Rule', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _kRed)),
                const SizedBox(height: 2),
                Text(
                  'Date must be at least 7 days from today.\n'
                  'Earliest allowed: ${DateFormat('EEEE, dd MMM yyyy').format(DateTime.now().add(const Duration(days: 7)))}',
                  style: const TextStyle(fontSize: 12, color: _kRed, height: 1.5),
                ),
              ])),
            ]),
          ),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: _pickDate,
            icon: Icon(Icons.calendar_today_rounded, color: _dateValid ? _kGreen : _kOrange),
            label: Text(_date == null ? 'Pick Date' : DateFormat('EEEE, dd MMM yyyy').format(_date!),
                style: TextStyle(color: _dateValid ? _kGreen : _kOrange, fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14),
                side: BorderSide(color: _dateValid ? _kGreen : _kOrange, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          )),
          if (_dateValid && _date != null)
            Padding(padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                const Icon(Icons.check_circle_rounded, color: _kGreen, size: 16),
                const SizedBox(width: 6),
                Text('Valid date selected', style: const TextStyle(fontSize: 12, color: _kGreen, fontWeight: FontWeight.w600)),
              ])),
          if (_submitted && !_dateValid) _err('Please select a valid date (7+ days ahead).'),

          const SizedBox(height: 20),
          // 2. Time
          _label('2. Time  (8:15 AM – 3:30 PM) *'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kRed.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kRed.withValues(alpha: 0.3), width: 1.5),
            ),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: _kRed, size: 18),
              const SizedBox(width: 10),
              const Expanded(child: Text(
                'Strict Rule: Only 8:15 AM – 3:30 PM allowed.\nAny time outside this range will be rejected.',
                style: TextStyle(fontSize: 12, color: _kRed, height: 1.5),
              )),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _timeTile('From', _fromTime, () => _pickTime(isFrom: true))),
            const SizedBox(width: 12),
            Expanded(child: _timeTile('To', _toTime, () => _pickTime(isFrom: false))),
          ]),
          if (_submitted && !_timeValid) _err('Check times — 8:15 AM–3:30 PM, To must be after From.'),

          const SizedBox(height: 20),
          // 3. Venue
          _label('3. Venue *'),
          const SizedBox(height: 10),
          TextField(controller: _venueCtrl, onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: 'e.g. Lab 3, Room 204, Online',
                prefixIcon: const Icon(Icons.location_on_outlined),
                errorText: _submitted && _venueCtrl.text.trim().isEmpty ? 'Venue is required.' : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),

          const SizedBox(height: 20),
          // 4. Type
          _label('4. Evaluation Type *'),
          const SizedBox(height: 10),
          Row(children: _types.map((t) {
            final sel  = _type == t;
            final icon = t == 'quiz' ? Icons.quiz_rounded : t == 'lab' ? Icons.science_rounded : Icons.rocket_launch_rounded;
            return Expanded(child: Padding(padding: const EdgeInsets.only(right: 8),
              child: InkWell(onTap: () => setState(() { _type = t; _quizNumber = null; }),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                      color: sel ? _kOrange.withValues(alpha: 0.12) : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sel ? _kOrange : Colors.grey.shade300, width: sel ? 2 : 1)),
                  child: Column(children: [
                    Icon(icon, color: sel ? _kOrange : Colors.grey.shade500, size: 24),
                    const SizedBox(height: 6),
                    Text('${t[0].toUpperCase()}${t.substring(1)}',
                        style: TextStyle(fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.normal,
                            color: sel ? _kOrange : Colors.grey.shade600)),
                  ]),
                ),
              ),
            ));
          }).toList()),

          // Quiz number
          if (_type == 'quiz') ...[
            const SizedBox(height: 16),
            _label('Quiz Number'),
            const SizedBox(height: 10),
            Row(children: _quizNums.map((q) {
              final sel = _quizNumber == q;
              return Expanded(child: Padding(padding: const EdgeInsets.only(right: 8),
                child: InkWell(onTap: () => setState(() => _quizNumber = q),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                        color: sel ? _kBlue.withValues(alpha: 0.1) : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: sel ? _kBlue : Colors.grey.shade300, width: sel ? 2 : 1)),
                    child: Center(child: Text(q, style: TextStyle(fontSize: 12,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.normal,
                        color: sel ? _kBlue : Colors.grey.shade600))),
                  ),
                ),
              ));
            }).toList()),
          ],

          const SizedBox(height: 20),
          // 5. Upload materials
          _label('5. Upload Materials (optional)'),
          const SizedBox(height: 4),
          Text('PDFs, images, docs — multiple files allowed', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: _pickFiles,
              icon: const Icon(Icons.attach_file_rounded), label: const Text('Add Files'),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
          if (_materials.isNotEmpty) ...[
            const SizedBox(height: 10),
            ..._materials.asMap().entries.map((e) {
              final f  = e.value;
              final kb = f.bytes != null ? '${(f.bytes!.length / 1024).toStringAsFixed(1)} KB' : '';
              return Container(margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: _kGreen.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _kGreen.withValues(alpha: 0.3))),
                child: Row(children: [
                  const Icon(Icons.insert_drive_file_rounded, color: _kGreen, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(f.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                    if (kb.isNotEmpty) Text(kb, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ])),
                  IconButton(icon: const Icon(Icons.close_rounded, size: 16, color: Colors.grey),
                      onPressed: () => setState(() => _materials.removeAt(e.key)),
                      padding: EdgeInsets.zero, constraints: const BoxConstraints()),
                ]),
              );
            }),
          ],

          const SizedBox(height: 20),
          // 6. Syllabus
          _label('6. Syllabus / Topics'),
          const SizedBox(height: 10),
          TextField(controller: _syllabusCtrl, maxLines: 4,
              decoration: InputDecoration(hintText: 'List topics, chapters, or units covered…',
                  alignLabelWithHint: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),

          const SizedBox(height: 20),
          // 7. Comments
          _label('7. Additional Comments'),
          const SizedBox(height: 10),
          TextField(controller: _commentsCtrl, maxLines: 3,
              decoration: InputDecoration(hintText: 'Any instructions or notes for students…',
                  alignLabelWithHint: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),

          const SizedBox(height: 28),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_circle_rounded),
            label: Text(_saving ? 'Scheduling…' : 'Schedule Evaluation'),
            style: FilledButton.styleFrom(backgroundColor: _kOrange,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          )),
        ])),
      ]),
    );
  }

  Widget _label(String t) => Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14));

  Widget _err(String msg) => Padding(padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        const Icon(Icons.error_outline_rounded, size: 14, color: _kRed),
        const SizedBox(width: 4),
        Expanded(child: Text(msg, style: const TextStyle(fontSize: 11, color: _kRed))),
      ]));

  Widget _timeTile(String label, TimeOfDay time, VoidCallback onTap) {
    final valid = _mins(time) >= _minMins && _mins(time) <= _maxMins;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(border: Border.all(color: valid ? Colors.grey.shade300 : _kRed, width: 1.5),
            borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11, color: valid ? Colors.grey : _kRed)),
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.access_time_rounded, size: 16, color: valid ? _kOrange : _kRed),
            const SizedBox(width: 6),
            Text(_fmt(time), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: valid ? null : _kRed)),
          ]),
        ]),
      ),
    );
  }
}

// ─── Notifications Tab ────────────────────────────────────────────────────────
class _MentorNotificationsTab extends StatefulWidget {
  const _MentorNotificationsTab({required this.profile});
  final UserProfile profile;
  @override State<_MentorNotificationsTab> createState() => _MentorNotificationsTabState();
}

class _MentorNotificationsTabState extends State<_MentorNotificationsTab> {
  String? _lastShownId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('toId', isEqualTo: widget.profile.email)
          .snapshots(),
      builder: (context, snap) {
        final rawDocs = snap.data?.docs ?? [];
        final docs = [...rawDocs]..sort((a, b) {
            final ta = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            final tb = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            return tb.compareTo(ta);
          });
        if (docs.isNotEmpty && docs.first.id != _lastShownId) {
          _lastShownId = docs.first.id;
          final msg = (docs.first.data()['message'] as String?) ?? 'New notification';
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Row(children: [
                const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(msg)),
              ]),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ));
          });
        }
        if (docs.isEmpty) {
          return const Center(child: Text('No notifications yet.', style: TextStyle(color: Colors.grey)));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data  = docs[i].data();
            final isRead = (data['read'] as bool?) ?? false;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              color: isRead ? null : _kPrimary.withValues(alpha: 0.05),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: _kPrimary.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Icon(Icons.notifications_outlined, color: _kPrimary, size: 20)),
                title: Text((data['title'] as String?) ?? 'Notification',
                    style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.w600, fontSize: 14)),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((data['message'] as String?) ?? '', style: const TextStyle(fontSize: 12)),
                  if (data['createdAt'] != null)
                    Text(DateFormat('dd MMM, hh:mm a').format((data['createdAt'] as Timestamp).toDate()),
                        style: const TextStyle(fontSize: 10, color: Colors.grey)),
                ]),
                trailing: isRead ? null : Container(width: 8, height: 8,
                    decoration: const BoxDecoration(color: _kPrimary, shape: BoxShape.circle)),
                onTap: () {
                  if (!isRead) {
                    FirebaseFirestore.instance.collection('notifications').doc(docs[i].id).update({'read': true});
                  }
                },
              ),
            );
          },
        );
      },
    );
  }
}

// ─── Messages Tab ─────────────────────────────────────────────────────────────
class _MentorMessagesTab extends StatefulWidget {
  const _MentorMessagesTab({required this.profile});
  final UserProfile profile;
  @override State<_MentorMessagesTab> createState() => _MentorMessagesTabState();
}

class _MentorMessagesTabState extends State<_MentorMessagesTab> {
  final _msgSvc    = MessageService();
  final _annSvc    = AnnouncementService();
  final _assignSvc = MentorAssignmentService();
  String? _selectedKey;
  final _textCtrl  = TextEditingController();
  bool _sending    = false;
  bool _cancelling = false;

  @override void dispose() { _textCtrl.dispose(); super.dispose(); }

  String _key(MentorAssignment c) => '${c.courseCode}|${c.classId}';

  Future<void> _send(MentorAssignment course) async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) { _snack('Message cannot be empty.'); return; }
    setState(() => _sending = true);
    try {
      await _msgSvc.sendMessage(
          text: text, classId: course.classId,
          courseCode: course.courseCode, senderName: widget.profile.name);
      if (!mounted) return;
      _textCtrl.clear();
    } catch (e) {
      if (!mounted) return;
      _snack('Failed: $e');
    } finally { if (mounted) setState(() => _sending = false); }
  }

  Future<void> _cancelClass(MentorAssignment course) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          Container(padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _kRed.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.cancel_rounded, color: _kRed)),
          const SizedBox(width: 10),
          const Expanded(child: Text('Cancel Class?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
        ]),
        content: Text(
            'Send a class cancellation notice to all students in ${course.classId.toUpperCase()}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: _kRed),
            child: const Text('Yes, Cancel Class'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await _annSvc.createWithPriority(
        title: '🚫 Class Cancelled',
        description: 'Today\'s ${course.courseCode} class for '
            '${course.classId.toUpperCase()} has been cancelled. '
            'Please check for further updates.',
        classId: course.classId,
        priority: 'urgent',
        isCancelled: true,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('🚫 Class cancellation sent to all students.'),
        backgroundColor: _kRed,
        behavior: SnackBarBehavior.floating,
      ));
    } catch (e) {
      if (!mounted) return;
      _snack('Failed: $e');
    } finally { if (mounted) setState(() => _cancelling = false); }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MentorAssignment>>(
      stream: _assignSvc.streamForMentor(widget.profile.email),
      builder: (context, snap) {
        final courses = snap.data ?? [];
        if (courses.isEmpty) {
          return const Center(child: Text('No courses assigned yet.'));
        }
        if (_selectedKey == null || !courses.any((c) => _key(c) == _selectedKey)) {
          _selectedKey = _key(courses.first);
        }
        final selected = courses.firstWhere((c) => _key(c) == _selectedKey,
            orElse: () => courses.first);

        return Column(children: [
          // ── Course selector ──────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: DropdownButtonFormField<String>(
              initialValue: _selectedKey,
              decoration: InputDecoration(
                labelText: 'Select Course',
                prefixIcon: const Icon(Icons.menu_book_rounded),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              items: courses.map((c) => DropdownMenuItem(
                  value: _key(c),
                  child: Text('${c.courseCode} — ${c.classId}'))).toList(),
              onChanged: (v) => setState(() => _selectedKey = v),
            ),
          ),
          const SizedBox(height: 10),

          // ── Class Cancelled button (prominent, red) ──────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: (_cancelling || _sending) ? null : () => _cancelClass(selected),
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFFDC2626), Color(0xFFB91C1C)]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(children: [
                      _cancelling
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.cancel_rounded, color: Colors.white, size: 22),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Class Cancelled',
                            style: TextStyle(color: Colors.white, fontSize: 14,
                                fontWeight: FontWeight.bold)),
                        Text('Tap to instantly notify all students in '
                            '${selected.classId.toUpperCase()}',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85), fontSize: 11)),
                      ])),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20)),
                        child: const Text('URGENT',
                            style: TextStyle(color: Colors.white, fontSize: 9,
                                fontWeight: FontWeight.bold, letterSpacing: 1)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // ── Important note highlight ─────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _kOrange.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _kOrange.withValues(alpha: 0.3)),
              ),
              child: Row(children: [
                const Icon(Icons.info_outline_rounded, color: _kOrange, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Messages here are broadcast to all students in '
                    '${selected.classId.toUpperCase()} for ${selected.courseCode}. '
                    'Use the Chat tab to message the CR directly.',
                    style: TextStyle(fontSize: 11, color: _kOrange.withValues(alpha: 0.9)),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 10),

          // ── Compose row ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _textCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Type a message to broadcast…',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _sending ? null : () => _send(selected),
                style: FilledButton.styleFrom(
                    backgroundColor: _kPrimary,
                    padding: const EdgeInsets.all(14),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                child: _sending
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),

          // ── Message history ──────────────────────────────────────────────
          Expanded(
            child: StreamBuilder<List<CourseMessage>>(
              stream: _msgSvc.streamMessages(selected.classId, selected.courseCode),
              builder: (context, snap) {
                final list = snap.data ?? [];
                if (list.isEmpty) {
                  return const Center(
                    child: Text('No messages yet.', style: TextStyle(color: Colors.grey)));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final m = list[i];
                    final isMe = m.senderEmail == widget.profile.email;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.75),
                        decoration: BoxDecoration(
                            color: isMe
                                ? _kPrimary
                                : Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14)),
                        child: Column(
                            crossAxisAlignment:
                                isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                            children: [
                              if (!isMe)
                                Text(m.senderName,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _kPrimary)),
                              Text(m.text,
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: isMe ? Colors.white : null)),
                              const SizedBox(height: 2),
                              Text(DateFormat('hh:mm a').format(m.createdAt),
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: isMe
                                          ? Colors.white.withValues(alpha: 0.7)
                                          : Colors.grey)),
                            ]),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}

/// Quick-access chat screen opened from the CR card on the home tab.
/// Now accepts a courseCode so it lands in the same room as the CR.
class _MentorCRDirectChat extends StatefulWidget {
  const _MentorCRDirectChat({
    required this.classId,
    required this.courseCode,
    required this.courseTitle,
    required this.mentorEmail,
    required this.mentorName,
  });
  final String classId;
  final String courseCode;
  final String courseTitle;
  final String mentorEmail;
  final String mentorName;

  @override
  State<_MentorCRDirectChat> createState() => _MentorCRDirectChatState();
}

class _MentorCRDirectChatState extends State<_MentorCRDirectChat> {
  final ChatService _chatService = ChatService();
  String? _chatId;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      // Use course-specific room — same room the CR opens from their chat tab
      final id = await _chatService.getOrCreateMentorCRCourseChat(
          widget.classId, widget.courseCode);
      if (mounted) setState(() => _chatId = id);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('CR Chat · ${widget.courseCode}'),
        backgroundColor: _kPrimary,
        foregroundColor: Colors.white,
      ),
      body: _chatId == null
          ? const Center(child: CircularProgressIndicator())
          : ChatScreenWidget(
              chatId: _chatId!,
              currentUserEmail: widget.mentorEmail,
              currentUserName: widget.mentorName,
              accentColor: _kPrimary,
              title: widget.courseTitle,
            ),
    );
  }
}

// ─── Mentor ↔ CR Chat Tab ─────────────────────────────────────────────────────
/// Shows the mentor's assigned classes → CRs for selected class → opens chat.
class _MentorCRChatTab extends StatefulWidget {
  const _MentorCRChatTab({required this.profile});
  final UserProfile profile;
  @override
  State<_MentorCRChatTab> createState() => _MentorCRChatTabState();
}

class _MentorCRChatTabState extends State<_MentorCRChatTab> {
  String? _selectedClassId;

  @override
  void initState() {
    super.initState();
    // Auto-select if only one class
    if (widget.profile.classIds.length == 1) {
      _selectedClassId = widget.profile.classIds.first;
    }
  }

  @override
  Widget build(BuildContext context) {
    final classes = widget.profile.classIds;

    if (classes.isEmpty) {
      return const Center(
        child: Text('No classes assigned.', style: TextStyle(color: Colors.grey)),
      );
    }

    return Column(children: [
      // ── Class selector chips ───────────────────────────────────────────
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: _kPrimary.withValues(alpha: 0.06),
          border: Border(bottom: BorderSide(color: _kPrimary.withValues(alpha: 0.15))),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Select Class', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: classes.map((id) {
                final sel = _selectedClassId == id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(id, style: TextStyle(
                        fontSize: 12,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.normal,
                        color: sel ? Colors.white : _kPrimary)),
                    selected: sel,
                    selectedColor: _kPrimary,
                    backgroundColor: _kPrimary.withValues(alpha: 0.08),
                    side: BorderSide(color: _kPrimary.withValues(alpha: sel ? 0 : 0.3)),
                    onSelected: (_) => setState(() => _selectedClassId = id),
                  ),
                );
              }).toList(),
            ),
          ),
        ]),
      ),

      // ── CR list for selected class ─────────────────────────────────────
      Expanded(
        child: _selectedClassId == null
            ? const Center(
                child: Text('Select a class above to see its CR.',
                    style: TextStyle(color: Colors.grey)),
              )
            : _CRSelectionList(
                classId: _selectedClassId!,
                mentorProfile: widget.profile,
              ),
      ),
    ]);
  }
}

/// Shows the mentor's assigned courses for a class.
/// Each course has a "Chat with CR" button that opens the shared cr_teacher room.
class _CRSelectionList extends StatelessWidget {
  const _CRSelectionList({required this.classId, required this.mentorProfile});
  final String classId;
  final UserProfile mentorProfile;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MentorAssignment>>(
      stream: MentorAssignmentService().streamForMentor(mentorProfile.email),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        // Only courses for the selected class
        final courses = (snap.data ?? [])
            .where((a) => a.classId.toUpperCase() == classId.toUpperCase())
            .toList();

        if (courses.isEmpty) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.menu_book_outlined, size: 56, color: Colors.grey.shade300),
              const SizedBox(height: 12),
              Text('No courses assigned for class $classId.',
                  style: const TextStyle(color: Colors.grey)),
            ]),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: courses.length,
          itemBuilder: (context, i) {
            final course = courses[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: _kPrimary.withValues(alpha: 0.2)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          color: _kPrimary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.menu_book_rounded, color: _kPrimary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(course.courseCode,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(course.courseName,
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                      Text('Class: ${course.classId}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ])),
                  ]),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _MentorCRDirectChat(
                            classId: course.classId,
                            courseCode: course.courseCode,
                            courseTitle: '${course.courseCode} — ${course.courseName}',
                            mentorEmail: mentorProfile.email,
                            mentorName: mentorProfile.name,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: Text('Chat with CR about ${course.courseCode}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _kPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ]),
              ),
            );
          },
        );
      },
    );
  }
}

/// Dialog shown from the home CR card — lets mentor pick a course to chat about
class _PickCourseDialog extends StatelessWidget {
  const _PickCourseDialog({
    required this.classId,
    required this.mentorEmail,
    required this.mentorName,
  });
  final String classId;
  final String mentorEmail;
  final String mentorName;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('Chat with CR — $classId',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: double.maxFinite,
        child: StreamBuilder<List<MentorAssignment>>(
          stream: MentorAssignmentService().streamForMentor(mentorEmail),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                  height: 80, child: Center(child: CircularProgressIndicator()));
            }
            final courses = (snap.data ?? [])
                .where((a) => a.classId.toUpperCase() == classId.toUpperCase())
                .toList();
            if (courses.isEmpty) {
              return const Text('No courses assigned for this class.');
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: courses.map((course) => ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: _kPrimary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.menu_book_rounded, color: _kPrimary, size: 18),
                ),
                title: Text(course.courseCode,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(course.courseName,
                    style: const TextStyle(fontSize: 12)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => _MentorCRDirectChat(
                      classId: course.classId,
                      courseCode: course.courseCode,
                      courseTitle: '${course.courseCode} — ${course.courseName}',
                      mentorEmail: mentorEmail,
                      mentorName: mentorName,
                    ),
                  ));
                },
              )).toList(),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
