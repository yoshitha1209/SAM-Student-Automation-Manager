
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/cr_service.dart';
import '../services/mentor_assignment_service.dart';
import '../services/mentor_service.dart';
import '../widgets/course_dashboard_tab.dart';
import '../widgets/editable_profile_tab.dart';
import '../widgets/file_viewer_tile.dart';
import '../widgets/pinned_items_tab.dart';
import '../widgets/sam_app_shell.dart';
import '../widgets/cr_teacher_chat_options.dart';

const _kCR     = Color(0xFF00A896);
const _kGreen  = Color(0xFF16A34A);
const _kOrange = Color(0xFFD97706);
const _kRed    = Color(0xFFDC2626);
const _kBlue   = Color(0xFF00A896);

class CRDashboard extends StatefulWidget {
  const CRDashboard({super.key, required this.authService, required this.profile});
  static const String routeName = '/dashboard/cr';
  final AuthService authService;
  final UserProfile profile;

  @override
  State<CRDashboard> createState() => _CRDashboardState();
}

class _CRDashboardState extends State<CRDashboard> {
  int _shellIndex = 0;

  @override
  Widget build(BuildContext context) {
    return SamAppShell(
      profile: widget.profile,
      authService: widget.authService,
      roleLabel: 'Class Representative',
      avatarIcon: Icons.badge_rounded,
      headerGradientColors: const [Color(0xFF007A6E), Color(0xFF00A896)],
      initialIndex: _shellIndex,
      onIndexChanged: (i) => setState(() => _shellIndex = i),
      pages: [
        SamShellPage(title: 'Dashboard', icon: Icons.dashboard_rounded,
            child: _CRHome(profile: widget.profile, onNavigate: (i) => setState(() => _shellIndex = i))),
        SamShellPage(title: 'Courses', icon: Icons.menu_book_rounded,
            child: CourseDashboardTab(profile: widget.profile)),
        SamShellPage(title: 'Materials', icon: Icons.folder_rounded,
            child: _CRMaterialsTab(profile: widget.profile)),
        SamShellPage(title: 'Announce', icon: Icons.campaign_rounded,
            child: _CRAnnouncementsTab(profile: widget.profile)),
        SamShellPage(title: 'Chat', icon: Icons.chat_rounded,
            child: CRChatOptions(profile: widget.profile)),
        SamShellPage(title: 'Pinned', icon: Icons.push_pin_rounded,
            child: const PinnedItemsTab()),
        SamShellPage(title: 'Requests', icon: Icons.inbox_rounded,
            child: _CRStudentRequestsTab(profile: widget.profile)),
        SamShellPage(title: 'Notifications', icon: Icons.notifications_rounded,
            child: _CRNotificationsTab(profile: widget.profile)),
        SamShellPage(title: 'Mentor Msgs', icon: Icons.message_rounded,
            child: _CRMentorMessagesTab(profile: widget.profile)),
        SamShellPage(title: 'Profile', icon: Icons.person_rounded,
            child: EditableProfileTab(profile: widget.profile, accentColor: _kCR)),
      ],
    );
  }
}

// ─── Home ─────────────────────────────────────────────────────────────────────
class _CRHome extends StatelessWidget {
  const _CRHome({required this.profile, required this.onNavigate});
  final UserProfile profile;
  final void Function(int) onNavigate;

  @override
  Widget build(BuildContext context) {
    // Page indices: 0=Dashboard,1=Courses,2=Materials,3=Announce,4=Chat,5=Pinned,6=Requests,7=Notifications
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF007A6E), _kCR]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(children: [
            CircleAvatar(radius: 28, backgroundColor: Colors.white.withValues(alpha: 0.2),
                child: Text(profile.name.isNotEmpty ? profile.name[0].toUpperCase() : 'C',
                    style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold))),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Class Representative', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
              Text(profile.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              if (profile.classIds.isNotEmpty)
                Text(profile.classIds.join(', '), style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
            ])),
          ]),
        ),
        const SizedBox(height: 20),
        GridView.count(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2, mainAxisSpacing: 14, crossAxisSpacing: 14, childAspectRatio: 1.15,
          children: [
            _TapCard(icon: Icons.menu_book_rounded,  title: 'Courses',       subtitle: 'Browse courses',   color: _kBlue,   onTap: () => onNavigate(1)),
            _TapCard(icon: Icons.folder_rounded,     title: 'Materials',     subtitle: 'Upload & share',   color: _kCR,     onTap: () => onNavigate(2)),
            _TapCard(icon: Icons.campaign_rounded,   title: 'Announce',      subtitle: 'Post events',      color: _kOrange, onTap: () => onNavigate(3)),
            _TapCard(icon: Icons.inbox_rounded,      title: 'Requests',      subtitle: 'Student issues',   color: _kGreen,  onTap: () => onNavigate(6)),
          ],
        ),
      ]),
    );
  }
}

class _TapCard extends StatelessWidget {
  const _TapCard({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});
  final IconData icon; final String title, subtitle; final Color color; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: color.withValues(alpha: 0.08),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(16),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
              child: Icon(icon, size: 26, color: color)),
          const SizedBox(height: 10),
          Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: color), textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.7)), textAlign: TextAlign.center),
        ]),
      )),
    );
  }
}

// ─── CR Materials Tab ─────────────────────────────────────────────────────────
class _CRMaterialsTab extends StatefulWidget {
  const _CRMaterialsTab({required this.profile});
  final UserProfile profile;
  @override State<_CRMaterialsTab> createState() => _CRMaterialsTabState();
}

class _CRMaterialsTabState extends State<_CRMaterialsTab> {
  final _svc = MentorService();
  final _assignSvc = MentorAssignmentService();
  double? _uploadProgress;
  String? _uploadingName;

  Future<void> _upload(MentorAssignment course) async {
    // CR can pick any file type
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty || !mounted) return;
    final file = result.files.single;
    if (file.bytes == null || file.bytes!.isEmpty) return;

    setState(() { _uploadProgress = 0.0; _uploadingName = file.name; });
    try {
      await _svc.uploadMaterial(
        classId: course.classId,
        courseCode: course.courseCode,
        file: file,
        onProgress: (p) { if (mounted) setState(() => _uploadProgress = p); },
      );
      if (!mounted) return;
      _snack('${file.name} uploaded.', ok: true);
    } catch (e) {
      if (!mounted) return;
      _snack('Upload failed: $e', ok: false);
    } finally {
      if (mounted) setState(() { _uploadProgress = null; _uploadingName = null; });
    }
  }

  void _snack(String msg, {required bool ok}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: ok ? _kGreen : _kRed,
        behavior: SnackBarBehavior.floating,
      ));

  @override
  Widget build(BuildContext context) {
    final classId = widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;
    if (classId.isEmpty) return const Center(child: Text('No class assigned.'));

    return StreamBuilder<List<MentorAssignment>>(
      stream: _assignSvc.streamForClass(classId),
      builder: (context, snap) {
        final courses = snap.data ?? [];
        if (courses.isEmpty) {
          return const Center(child: Text('No courses assigned to this class yet.', style: TextStyle(color: Colors.grey)));
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          // Upload progress banner
          if (_uploadProgress != null) ...[
            Card(
              color: _kBlue.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Uploading: $_uploadingName',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                ClipRRect(borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: _uploadProgress, minHeight: 6,
                        backgroundColor: _kBlue.withValues(alpha: 0.15),
                        valueColor: const AlwaysStoppedAnimation(_kBlue))),
                const SizedBox(height: 4),
                Text('${((_uploadProgress ?? 0) * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(fontSize: 11, color: _kBlue)),
              ])),
            ),
            const SizedBox(height: 12),
          ],
          // Per-course sections
          ...courses.map((course) => Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: _kCR.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.folder_rounded, color: _kCR, size: 20)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${course.courseCode} — ${course.courseName}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text('Class: ${course.classId}', style: const TextStyle(fontSize: 11)),
                ])),
                FilledButton.icon(
                  onPressed: _uploadProgress != null ? null : () => _upload(course),
                  icon: const Icon(Icons.upload_rounded, size: 16),
                  label: const Text('Upload', style: TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(
                      backgroundColor: _kCR,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                ),
              ]),
              const SizedBox(height: 4),
              Text('Any file type supported (PDF, images, docs, videos…)',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
              const SizedBox(height: 12),
              StreamBuilder<List<StudyMaterial>>(
                stream: _svc.streamMaterials(course.classId, course.courseCode),
                builder: (context, mSnap) {
                  final list = mSnap.data ?? [];
                  if (list.isEmpty) {
                    return const Text('No materials uploaded yet.',
                        style: TextStyle(fontSize: 12, color: Colors.grey));
                  }
                  return Column(children: list.map((m) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(children: [
                      Icon(_fileIcon(m.fileName), color: _kCR, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m.fileName,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                            overflow: TextOverflow.ellipsis),
                        Text('${(m.fileSize / 1024).toStringAsFixed(1)} KB • '
                            '${DateFormat('dd MMM yyyy').format(m.uploadedAt)}',
                            style: const TextStyle(fontSize: 10, color: Colors.grey)),
                      ])),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: _kRed, size: 18),
                        onPressed: () => _svc.deleteMaterial(m.id),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ]),
                  )).toList());
                },
              ),
            ])),
          )),
        ]);
      },
    );
  }

  IconData _fileIcon(String name) {
    final ext = name.split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => Icons.picture_as_pdf_rounded,
      'jpg' || 'jpeg' || 'png' || 'gif' => Icons.image_rounded,
      'mp4' || 'mov' || 'avi' => Icons.videocam_rounded,
      'mp3' || 'wav' => Icons.audiotrack_rounded,
      'doc' || 'docx' => Icons.description_rounded,
      'ppt' || 'pptx' => Icons.slideshow_rounded,
      'xls' || 'xlsx' => Icons.table_chart_rounded,
      _ => Icons.insert_drive_file_rounded,
    };
  }
}

// ─── CR Announcements Tab ─────────────────────────────────────────────────────
class _CRAnnouncementsTab extends StatefulWidget {
  const _CRAnnouncementsTab({required this.profile});
  final UserProfile profile;
  @override State<_CRAnnouncementsTab> createState() => _CRAnnouncementsTabState();
}

class _CRAnnouncementsTabState extends State<_CRAnnouncementsTab>
    with SingleTickerProviderStateMixin {
  final _svc = CRService();
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  void _showPost() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _PostAnnouncementSheet(profile: widget.profile, svc: _svc),
    );
  }

  void _showPoll() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _CreatePollSheet(profile: widget.profile, svc: _svc),
    );
  }

  @override
  Widget build(BuildContext context) {
    final classId = widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;
    return Column(children: [
      // Post buttons
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _showPost,
                icon: const Icon(Icons.campaign_rounded),
                label: const Text('Post Announcement'),
                style: FilledButton.styleFrom(backgroundColor: _kCR, padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _showPoll,
                icon: const Icon(Icons.poll_rounded),
                label: const Text('Create Poll'),
                style: FilledButton.styleFrom(backgroundColor: _kBlue, padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      TabBar(
        controller: _tab,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: CRAnnouncementCategory.values.map((c) => Tab(text: c.label)).toList(),
      ),
      Expanded(
        child: TabBarView(
          controller: _tab,
          children: CRAnnouncementCategory.values.map((cat) =>
            _CRAnnouncementList(classId: classId, category: cat, svc: _svc, isCR: true,
                userEmail: widget.profile.email)
          ).toList(),
        ),
      ),
    ]);
  }
}

class _CRAnnouncementList extends StatelessWidget {
  const _CRAnnouncementList({
    required this.classId, required this.category,
    required this.svc, required this.isCR, required this.userEmail,
  });
  final String classId;
  final CRAnnouncementCategory category;
  final CRService svc;
  final bool isCR;
  final String userEmail;

  @override
  Widget build(BuildContext context) {
    if (classId.isEmpty) return const Center(child: Text('No class assigned.'));
    return StreamBuilder<List<CRAnnouncement>>(
      stream: svc.streamAnnouncementsByCategory(classId, category),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.campaign_outlined, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('No ${category.label} yet.', style: const TextStyle(color: Colors.grey)),
          ]),
        );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (context, i) => _CRAnnouncementCard(ann: list[i], svc: svc, isCR: isCR, userEmail: userEmail),
        );
      },
    );
  }
}

class _CRAnnouncementCard extends StatelessWidget {
  const _CRAnnouncementCard({required this.ann, required this.svc, required this.isCR, required this.userEmail});
  final CRAnnouncement ann;
  final CRService svc;
  final bool isCR;
  final String userEmail;

  Color get _catColor => switch (ann.category) {
        CRAnnouncementCategory.hackathon => _kBlue,
        CRAnnouncementCategory.cultural  => _kOrange,
        CRAnnouncementCategory.techTalk  => _kCR,
        CRAnnouncementCategory.classAnnouncement => _kGreen,
        CRAnnouncementCategory.poll => _kBlue,
      };

  IconData get _catIcon => switch (ann.category) {
        CRAnnouncementCategory.hackathon => Icons.code_rounded,
        CRAnnouncementCategory.cultural  => Icons.celebration_rounded,
        CRAnnouncementCategory.techTalk  => Icons.mic_rounded,
        CRAnnouncementCategory.classAnnouncement => Icons.announcement_rounded,
        CRAnnouncementCategory.poll => Icons.poll_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: ann.isPinned ? 4 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: ann.isPinned ? BorderSide(color: _kOrange, width: 2) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (ann.isPinned)
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _kOrange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'PINNED',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _catColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: Icon(_catIcon, color: _catColor, size: 20)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ann.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(DateFormat('dd MMM yyyy, hh:mm a').format(ann.createdAt),
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ])),
            if (isCR) ...[
              if (ann.category != CRAnnouncementCategory.poll)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: _kRed, size: 20),
                  onPressed: () => svc.deleteAnnouncement(ann.id),
                  padding: EdgeInsets.zero, constraints: const BoxConstraints(),
                ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                onSelected: (value) async {
                  switch (value) {
                    case 'pin':
                      await svc.togglePin(ann.id, !ann.isPinned);
                      break;
                    case 'delete':
                      await svc.deleteAnnouncement(ann.id);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'pin',
                    child: Row(
                      children: [
                        Icon(ann.isPinned ? Icons.push_pin_outlined : Icons.push_pin, size: 16),
                        const SizedBox(width: 8),
                        Text(ann.isPinned ? 'Unpin' : 'Pin'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 16, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Delete', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ]),
          const SizedBox(height: 10),
          Text(ann.body, style: const TextStyle(fontSize: 13)),
          if (ann.category == CRAnnouncementCategory.poll && ann.pollOptions.isNotEmpty) ...[
            const SizedBox(height: 12),
            _PollDisplay(ann: ann, svc: svc, userEmail: userEmail),
          ],
          if (ann.attachments.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Attachments', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
            const SizedBox(height: 6),
            ...ann.attachments.map((a) => FileViewerTile(
              fileName: a.fileName,
              mimeType: a.mimeType,
              fileSizeBytes: a.sizeBytes,
              base64Data: a.base64Data,
              accentColor: _catColor,
            )),
          ],
        ]),
      ),
    );
  }
}

// ─── Poll Display Widget ─────────────────────────────────────────────
class _PollDisplay extends StatefulWidget {
  const _PollDisplay({required this.ann, required this.svc, required this.userEmail});
  final CRAnnouncement ann;
  final CRService svc;
  final String userEmail;

  @override
  State<_PollDisplay> createState() => _PollDisplayState();
}

class _PollDisplayState extends State<_PollDisplay> {
  String? _selectedOptionId;
  String? _userVote;
  bool _voting = false;

  @override
  void initState() {
    super.initState();
    _loadUserVote();
  }

  Future<void> _loadUserVote() async {
    final vote = await widget.svc.getUserVote(widget.ann.id, widget.userEmail);
    if (mounted) {
      setState(() {
        _userVote = vote;
        _selectedOptionId = vote;
      });
    }
  }

  Future<void> _vote() async {
    if (_selectedOptionId == null || _userVote != null) return;
    
    setState(() => _voting = true);
    try {
      await widget.svc.voteInPoll(
        announcementId: widget.ann.id,
        optionId: _selectedOptionId!,
        voterEmail: widget.userEmail,
      );
      if (mounted) {
        setState(() {
          _userVote = _selectedOptionId;
          _voting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vote recorded successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _voting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to vote: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  int _getTotalVotes(List<PollOption> options) {
    return options.fold(0, (sum, option) => sum + option.votes);
  }

  double _getPercentage(int votes, int total) {
    if (total == 0) return 0.0;
    return (votes / total) * 100;
  }

  @override
  Widget build(BuildContext context) {
    // Use live stream for real-time vote counts
    return StreamBuilder<List<CRAnnouncement>>(
      stream: widget.svc.streamAnnouncementsByCategory(
          widget.ann.classId, CRAnnouncementCategory.poll),
      builder: (context, snap) {
        final liveAnn = snap.data?.firstWhere((a) => a.id == widget.ann.id,
            orElse: () => widget.ann) ?? widget.ann;
        final options = liveAnn.pollOptions;
        final totalVotes = _getTotalVotes(options);
        final hasVoted = _userVote != null;

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _kBlue.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kBlue.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.poll_rounded, size: 16, color: _kBlue),
                const SizedBox(width: 6),
                Text(hasVoted ? 'Poll Results' : 'Cast Your Vote',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _kBlue)),
                const Spacer(),
                // Show voter count with stream for CR
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: widget.svc.streamPollVoters(widget.ann.id),
                  builder: (context, voterSnap) {
                    final voterCount = voterSnap.data?.length ?? totalVotes;
                    return GestureDetector(
                      onTap: voterSnap.data != null && voterSnap.data!.isNotEmpty
                          ? () => _showVoters(context, voterSnap.data!)
                          : null,
                      child: Text('$voterCount voted',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600,
                              decoration: voterSnap.data != null && voterSnap.data!.isNotEmpty
                                  ? TextDecoration.underline : null)),
                    );
                  },
                ),
              ]),
              const SizedBox(height: 12),
              ...options.map((option) {
                final isSelected = _selectedOptionId == option.id;
                final isUserVote = _userVote == option.id;
                final percentage = _getPercentage(option.votes, totalVotes);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: hasVoted ? null : () => setState(() => _selectedOptionId = option.id),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected ? _kBlue.withValues(alpha: 0.08) : Colors.transparent,
                        border: Border.all(
                          color: isUserVote ? _kGreen : isSelected ? _kBlue : Colors.grey.shade300,
                          width: isSelected || isUserVote ? 2 : 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(isUserVote ? Icons.check_circle : Icons.radio_button_unchecked,
                              size: 16,
                              color: isUserVote ? _kGreen : isSelected ? _kBlue : Colors.grey.shade600),
                          const SizedBox(width: 8),
                          Expanded(child: Text(option.text,
                              style: TextStyle(fontWeight: isUserVote ? FontWeight.bold : FontWeight.normal, fontSize: 13))),
                          // Always show vote count for CR
                          Text('${option.votes}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        ]),
                        if (totalVotes > 0) ...[
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: percentage / 100,
                              minHeight: 4,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation(isUserVote ? _kGreen : _kBlue),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text('${percentage.toStringAsFixed(1)}%',
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                        ],
                      ]),
                    ),
                  ),
                );
              }),
              if (!hasVoted) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _selectedOptionId == null || _voting ? null : _vote,
                    icon: _voting
                        ? const SizedBox(width: 16, height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.how_to_vote_rounded, size: 16),
                    label: Text(_voting ? 'Voting...' : 'Vote'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _kBlue,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showVoters(BuildContext context, List<Map<String, dynamic>> voters) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Voters (${voters.length})'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: voters.map((v) => ListTile(
              dense: true,
              leading: const Icon(Icons.person_outline, size: 18),
              title: Text(v['email'] as String? ?? '', style: const TextStyle(fontSize: 13)),
            )).toList(),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }
}

class _PostAnnouncementSheet extends StatefulWidget {
  const _PostAnnouncementSheet({required this.profile, required this.svc});
  final UserProfile profile;
  final CRService svc;
  @override State<_PostAnnouncementSheet> createState() => _PostAnnouncementSheetState();
}

class _PostAnnouncementSheetState extends State<_PostAnnouncementSheet> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl  = TextEditingController();
  CRAnnouncementCategory _category = CRAnnouncementCategory.hackathon;
  final List<PlatformFile> _files = [];
  bool _posting = false;

  @override void dispose() { _titleCtrl.dispose(); _bodyCtrl.dispose(); super.dispose(); }

  Future<void> _pickFiles() async {
    final picked = await widget.svc.pickAttachments();
    if (!mounted) return;
    setState(() {
      for (final f in picked) {
        if (!_files.any((e) => e.name == f.name)) _files.add(f);
      }
    });
  }

  Future<void> _post() async {
    if (_titleCtrl.text.trim().isEmpty || _bodyCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill title and body.')));
      return;
    }
    final classId = widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;
    if (classId.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No class assigned.'))); return; }
    setState(() => _posting = true);
    try {
      await widget.svc.postAnnouncement(
        title: _titleCtrl.text.trim(), body: _bodyCtrl.text.trim(),
        category: _category, classId: classId, attachments: _files,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Announcement posted and students notified.'), backgroundColor: _kGreen));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _posting = false); }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false, initialChildSize: 0.85, maxChildSize: 0.97,
      builder: (_, ctrl) => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Column(children: [
          Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          const Text('Post Announcement', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ])),
        const SizedBox(height: 10),
        const Divider(height: 1),
        Expanded(child: ListView(controller: ctrl, padding: const EdgeInsets.all(20), children: [
          // Category
          const Text('Category *', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 10),
          Row(children: CRAnnouncementCategory.values.map((cat) {
            final sel = _category == cat;
            final color = cat == CRAnnouncementCategory.hackathon ? _kBlue
                : cat == CRAnnouncementCategory.cultural ? _kOrange : _kCR;
            return Expanded(child: Padding(padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () => setState(() => _category = cat),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                      color: sel ? color.withValues(alpha: 0.12) : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sel ? color : Colors.grey.shade300, width: sel ? 2 : 1)),
                  child: Column(children: [
                    Icon(cat == CRAnnouncementCategory.hackathon ? Icons.code_rounded
                        : cat == CRAnnouncementCategory.cultural ? Icons.celebration_rounded : Icons.mic_rounded,
                        color: sel ? color : Colors.grey.shade500, size: 20),
                    const SizedBox(height: 4),
                    Text(cat == CRAnnouncementCategory.hackathon ? 'Hackathon'
                        : cat == CRAnnouncementCategory.cultural ? 'Cultural' : 'Tech Talk',
                        style: TextStyle(fontSize: 10, fontWeight: sel ? FontWeight.w700 : FontWeight.normal,
                            color: sel ? color : Colors.grey.shade600), textAlign: TextAlign.center),
                  ]),
                ),
              ),
            ));
          }).toList()),
          const SizedBox(height: 16),
          TextField(controller: _titleCtrl,
              decoration: InputDecoration(labelText: 'Title *',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
          const SizedBox(height: 12),
          TextField(controller: _bodyCtrl, maxLines: 5,
              decoration: InputDecoration(labelText: 'Description *', alignLabelWithHint: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
          const SizedBox(height: 16),
          // Attachments
          const Text('Attachments (optional)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 4),
          Text('PDFs, images, docs, videos — all types supported',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: _pickFiles,
              icon: const Icon(Icons.attach_file_rounded), label: const Text('Add Files'),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
          if (_files.isNotEmpty) ...[
            const SizedBox(height: 10),
            ..._files.asMap().entries.map((e) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: _kGreen.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _kGreen.withValues(alpha: 0.3))),
              child: Row(children: [
                const Icon(Icons.insert_drive_file_rounded, color: _kGreen, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(e.value.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis)),
                IconButton(icon: const Icon(Icons.close_rounded, size: 16, color: Colors.grey),
                    onPressed: () => setState(() => _files.removeAt(e.key)),
                    padding: EdgeInsets.zero, constraints: const BoxConstraints()),
              ]),
            )),
          ],
          const SizedBox(height: 24),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _posting ? null : _post,
            icon: _posting ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_rounded),
            label: Text(_posting ? 'Posting…' : 'Post Announcement'),
            style: FilledButton.styleFrom(backgroundColor: _kCR, padding: const EdgeInsets.symmetric(vertical: 16)),
          )),
        ])),
      ]),
    );
  }
}

// ─── Student Requests Tab (CR view) ──────────────────────────────────────────
class _CRStudentRequestsTab extends StatelessWidget {
  const _CRStudentRequestsTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final classId = profile.classIds.isEmpty ? '' : profile.classIds.first;
    if (classId.isEmpty) return const Center(child: Text('No class assigned.'));
    final svc = CRService();
    return StreamBuilder<List<StudentRequest>>(
      stream: svc.streamRequestsForClass(classId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.inbox_rounded, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            const Text('No student requests yet.', style: TextStyle(color: Colors.grey)),
          ]),
        );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(padding: const EdgeInsets.only(bottom: 14),
                child: Text('Student Requests', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)));
            }
            return _CRRequestCard(request: list[i - 1], svc: svc, profile: profile);
          },
        );
      },
    );
  }
}

class _CRRequestCard extends StatefulWidget {
  const _CRRequestCard({required this.request, required this.svc, required this.profile});
  final StudentRequest request;
  final CRService svc;
  final UserProfile profile;
  @override State<_CRRequestCard> createState() => _CRRequestCardState();
}

class _CRRequestCardState extends State<_CRRequestCard> {
  final _commentCtrl = TextEditingController();
  bool _busy = false;
  bool _expanded = false;

  @override void dispose() { _commentCtrl.dispose(); super.dispose(); }

  Color get _statusColor => switch (widget.request.status) {
        StudentRequestStatus.open => _kOrange,
        StudentRequestStatus.resolvedByCR => _kGreen,
        StudentRequestStatus.forwardedToFA => _kBlue,
        StudentRequestStatus.closedByFA => Colors.grey,
      };

  Future<void> _resolve() async {
    if (_commentCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a comment.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.svc.resolveRequest(widget.request.id, _commentCtrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Marked as resolved.'), backgroundColor: _kGreen));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _forward() async {
    if (_commentCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a comment before forwarding.')));
      return;
    }
    // Find FA email for this class
    final classId = widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;
    final faSnap = await FirebaseFirestore.instance
        .collection('users')
        .where('roles', arrayContains: 'fa')
        .get();
    String faEmail = '';
    for (final doc in faSnap.docs) {
      final ids = doc.data()['classIds'];
      if (ids is List && ids.map((e) => e.toString()).contains(classId)) {
        faEmail = doc.id;
        break;
      }
    }
    if (faEmail.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No FA found for this class.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.svc.forwardToFA(request: widget.request, crComment: _commentCtrl.text, faEmail: faEmail);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Forwarded to Faculty Advisor.'), backgroundColor: _kBlue));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final isOpen = req.status == StudentRequestStatus.open;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        InkWell(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
            Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.inbox_rounded, color: _statusColor, size: 20)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(req.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text('${req.studentName} • ${DateFormat('dd MMM').format(req.createdAt)}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ])),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: _statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _statusColor.withValues(alpha: 0.4))),
              child: Text(req.status.label, style: TextStyle(fontSize: 10, color: _statusColor, fontWeight: FontWeight.w600))),
            const SizedBox(width: 4),
            Icon(_expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                color: Colors.grey),
          ])),
        ),
        if (_expanded) ...[
          const Divider(height: 1),
          Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(req.description, style: const TextStyle(fontSize: 13)),
            if (req.crComment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: _kGreen.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
                child: Text('CR Note: ${req.crComment}', style: const TextStyle(fontSize: 12))),
            ],
            if (req.faComment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: _kBlue.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
                child: Text('FA Response: ${req.faComment}', style: const TextStyle(fontSize: 12))),
            ],
            if (isOpen) ...[
              const SizedBox(height: 12),
              TextField(controller: _commentCtrl, maxLines: 2,
                  decoration: InputDecoration(labelText: 'Your comment *',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixIcon: const Icon(Icons.comment_outlined))),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton.icon(
                  onPressed: _busy ? null : _resolve,
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                  label: const Text('Resolve'),
                  style: OutlinedButton.styleFrom(foregroundColor: _kGreen,
                      side: const BorderSide(color: _kGreen), padding: const EdgeInsets.symmetric(vertical: 12)),
                )),
                const SizedBox(width: 10),
                Expanded(child: FilledButton.icon(
                  onPressed: _busy ? null : _forward,
                  icon: const Icon(Icons.forward_to_inbox_rounded, size: 16),
                  label: const Text('Forward to FA'),
                  style: FilledButton.styleFrom(backgroundColor: _kBlue, padding: const EdgeInsets.symmetric(vertical: 12)),
                )),
              ]),
            ],
          ])),
        ],
      ]),
    );
  }
}

// ─── Notifications Tab ────────────────────────────────────────────────────────
class _CRNotificationsTab extends StatefulWidget {
  const _CRNotificationsTab({required this.profile});
  final UserProfile profile;
  @override State<_CRNotificationsTab> createState() => _CRNotificationsTabState();
}

class _CRNotificationsTabState extends State<_CRNotificationsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  String? _lastShownId;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      TabBar(
        controller: _tab,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: const [
          Tab(icon: Icon(Icons.all_inbox_rounded, size: 16), text: 'All'),
          Tab(icon: Icon(Icons.inbox_rounded, size: 16), text: 'Requests'),
          Tab(icon: Icon(Icons.campaign_rounded, size: 16), text: 'Announcements'),
          Tab(icon: Icon(Icons.badge_rounded, size: 16), text: 'Role'),
        ],
      ),
      Expanded(
        child: TabBarView(
          controller: _tab,
          children: [
            _CRNotifList(email: widget.profile.email, typeFilter: null),
            _CRNotifList(email: widget.profile.email, typeFilter: 'student_request'),
            _CRNotifList(email: widget.profile.email, typeFilter: 'announcement'),
            _CRNotifList(email: widget.profile.email, typeFilter: 'cr_assigned'),
          ],
        ),
      ),
    ]);
  }
}

class _CRNotifList extends StatelessWidget {
  const _CRNotifList({required this.email, required this.typeFilter});
  final String email;
  final String? typeFilter;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('toId', isEqualTo: email)
          .snapshots(),
      builder: (context, snap) {
        final rawDocs = snap.data?.docs ?? [];
        var docs = [...rawDocs]..sort((a, b) {
            final ta = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            final tb = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            return tb.compareTo(ta);
          });
        // Filter by type if specified
        if (typeFilter != null) {
          docs = docs.where((d) {
            final t = (d.data()['type'] as String?) ?? '';
            return t.contains(typeFilter!);
          }).toList();
        }
        if (docs.isEmpty) return const Center(child: Text('No notifications yet.', style: TextStyle(color: Colors.grey)));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data();
            final isRead = (data['read'] as bool?) ?? false;
            final type = (data['type'] as String?) ?? '';
            final nc = type.contains('request') ? _kOrange
                : type.contains('cr_assigned') ? _kGreen : _kCR;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              color: isRead ? null : nc.withValues(alpha: 0.05),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: nc.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: Icon(
                      type.contains('request') ? Icons.inbox_rounded
                          : type.contains('cr_assigned') ? Icons.badge_rounded
                          : Icons.notifications_outlined,
                      color: nc, size: 20)),
                title: Text((data['title'] as String?) ?? 'Notification',
                    style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.w600, fontSize: 14)),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((data['message'] as String?) ?? '', style: const TextStyle(fontSize: 12)),
                  if (data['createdAt'] != null)
                    Text(DateFormat('dd MMM, hh:mm a').format((data['createdAt'] as Timestamp).toDate()),
                        style: const TextStyle(fontSize: 10, color: Colors.grey)),
                ]),
                trailing: isRead ? null : Container(width: 8, height: 8,
                    decoration: BoxDecoration(color: nc, shape: BoxShape.circle)),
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

// ─── Create Poll Sheet ─────────────────────────────────────────────────────
class _CreatePollSheet extends StatefulWidget {
  const _CreatePollSheet({required this.profile, required this.svc});
  final UserProfile profile;
  final CRService svc;

  @override
  State<_CreatePollSheet> createState() => _CreatePollSheetState();
}

class _CreatePollSheetState extends State<_CreatePollSheet> {
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final List<TextEditingController> _optionCtrls = [TextEditingController(), TextEditingController()];
  bool _isPinned = false;
  bool _submitting = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    for (final ctrl in _optionCtrls) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    setState(() {
      _optionCtrls.add(TextEditingController());
    });
  }

  void _removeOption(int index) {
    if (_optionCtrls.length <= 2) return; // Minimum 2 options
    setState(() {
      _optionCtrls.removeAt(index);
    });
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final description = _descriptionCtrl.text.trim();
    final options = _optionCtrls
        .where((ctrl) => ctrl.text.trim().isNotEmpty)
        .map((ctrl) => ctrl.text.trim())
        .toList();

    if (title.isEmpty) {
      _showError('Poll title is required');
      return;
    }
    if (options.length < 2) {
      _showError('At least 2 options are required');
      return;
    }

    setState(() => _submitting = true);
    try {
      final classId = widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;
      await widget.svc.createPoll(
        title: title,
        description: description,
        classId: classId,
        options: options,
        isPinned: _isPinned,
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Poll created successfully')),
        );
      }
    } catch (e) {
      _showError('Failed to create poll: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _kBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.poll_rounded, color: _kBlue),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Create Poll',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Poll Question *',
                border: OutlineInputBorder(),
              ),
              maxLength: 100,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descriptionCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            const Text(
              'Options *',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ..._optionCtrls.asMap().entries.map((entry) {
              final index = entry.key;
              final ctrl = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        decoration: InputDecoration(
                          labelText: 'Option ${index + 1}',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    if (_optionCtrls.length > 2)
                      IconButton(
                        onPressed: () => _removeOption(index),
                        icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                      ),
                  ],
                ),
              );
            }),
            TextButton.icon(
              onPressed: _addOption,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Add Option'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Checkbox(
                  value: _isPinned,
                  onChanged: (value) => setState(() => _isPinned = value ?? false),
                ),
                const Text('Pin this poll'),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded),
                label: Text(_submitting ? 'Creating...' : 'Create Poll'),
                style: FilledButton.styleFrom(
                  backgroundColor: _kBlue,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── CR Mentor Messages Tab ───────────────────────────────────────────────────
/// Shows messages sent by mentors to the CR's class, grouped by course.
/// CR can read these messages (read-only — replies go through the Chat tab).
class _CRMentorMessagesTab extends StatelessWidget {
  const _CRMentorMessagesTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final classId = profile.classIds.isEmpty ? '' : profile.classIds.first;
    if (classId.isEmpty) return const Center(child: Text('No class assigned.'));

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('messages')
          .where('classId', isEqualTo: classId.trim().toUpperCase())
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.message_outlined, size: 56, color: Colors.grey),
              SizedBox(height: 12),
              Text('No mentor messages yet.', style: TextStyle(color: Colors.grey)),
            ]),
          );
        }

        // Sort newest first, group by courseCode
        final sorted = [...docs]..sort((a, b) {
            final ta = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            final tb = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            return tb.compareTo(ta);
          });

        final Map<String, List<Map<String, dynamic>>> byCourse = {};
        for (final d in sorted) {
          final code = (d.data()['courseCode'] as String?) ?? 'General';
          byCourse.putIfAbsent(code, () => []).add(d.data());
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Mentor Messages — $classId',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            ...byCourse.entries.map((entry) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _kCR.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(entry.key,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _kCR)),
                ),
                ...entry.value.map((msg) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: _kCR.withValues(alpha: 0.15),
                          child: Text(
                            ((msg['senderName'] as String?) ?? 'M')[0].toUpperCase(),
                            style: const TextStyle(fontSize: 12, color: _kCR, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text((msg['senderName'] as String?) ?? 'Mentor',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          if (msg['createdAt'] != null)
                            Text(
                              DateFormat('dd MMM, hh:mm a').format((msg['createdAt'] as Timestamp).toDate()),
                              style: const TextStyle(fontSize: 10, color: Colors.grey),
                            ),
                        ])),
                      ]),
                      const SizedBox(height: 8),
                      Text((msg['text'] as String?) ?? '', style: const TextStyle(fontSize: 13)),
                    ]),
                  ),
                )),
                const SizedBox(height: 8),
              ],
            )),
          ],
        );
      },
    );
  }
}
