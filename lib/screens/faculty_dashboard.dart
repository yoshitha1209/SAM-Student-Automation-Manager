import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../widgets/file_viewer_tile.dart';

import '../models/approval_request.dart';
import '../models/user_profile.dart';
import '../services/announcement_service.dart';
import '../services/approval_service.dart';
import '../services/auth_service.dart';
import '../services/cr_service.dart';
import '../widgets/editable_profile_tab.dart';
import '../widgets/sam_app_shell.dart';
import 'teacher_cr_chat_screen.dart';

Color _statusColor(RequestStatus s) => switch (s) {
      RequestStatus.approved => const Color(0xFF16A34A),
      RequestStatus.rejected => const Color(0xFFDC2626),
      RequestStatus.submitted => const Color(0xFFD97706),
    };

IconData _statusIcon(RequestStatus s) => switch (s) {
      RequestStatus.approved => Icons.check_circle_rounded,
      RequestStatus.rejected => Icons.cancel_rounded,
      RequestStatus.submitted => Icons.hourglass_top_rounded,
    };

IconData _typeIcon(RequestType t) => switch (t) {
      RequestType.medicalLeave => Icons.local_hospital_outlined,
      RequestType.od => Icons.event_note_outlined,
      RequestType.internship => Icons.work_outline_rounded,
      RequestType.projectPass => Icons.assignment_outlined,
      RequestType.hostelWithdrawal => Icons.home_outlined,
      RequestType.others => Icons.more_horiz_rounded,
    };

class FacultyDashboard extends StatefulWidget {
  const FacultyDashboard({
    super.key,
    required this.authService,
    required this.profile,
  });

  static const String routeName = '/dashboard/faculty';

  final AuthService authService;
  final UserProfile profile;
  static final ApprovalService _svc = ApprovalService();

  @override
  State<FacultyDashboard> createState() => _FacultyDashboardState();
}

class _FacultyDashboardState extends State<FacultyDashboard> {
  int _shellIndex = 0;

  @override
  Widget build(BuildContext context) {
    return SamAppShell(
      profile: widget.profile,
      authService: widget.authService,
      roleLabel: 'Faculty Advisor',
      avatarIcon: Icons.person_pin_rounded,
      headerGradientColors: const [Color(0xFF0D1B2A), Color(0xFF00A896)],
      initialIndex: _shellIndex,
      onIndexChanged: (i) => setState(() => _shellIndex = i),
      pages: [
        SamShellPage(
          title: 'Dashboard',
          icon: Icons.dashboard_rounded,
          child: _FacultyHome(
            profile: widget.profile,
            onNavigate: (i) => setState(() => _shellIndex = i),
          ),
        ),
        SamShellPage(
          title: 'Approvals',
          icon: Icons.approval_rounded,
          child: _FacultyApprovalsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Announce',
          icon: Icons.campaign_rounded,
          child: _FacultyAnnouncementsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'CR Mgmt',
          icon: Icons.badge_rounded,
          child: _FacultyCRManagementTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Chat',
          icon: Icons.chat_rounded,
          child: TeacherCRChatScreen(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Requests',
          icon: Icons.inbox_rounded,
          child: _FacultyStudentRequestsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Notifications',
          icon: Icons.notifications_rounded,
          child: _FacultyNotificationsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Profile',
          icon: Icons.person_rounded,
          child: EditableProfileTab(
            profile: widget.profile,
            accentColor: const Color(0xFF00A896),
            showDepartment: true,
          ),
        ),
      ],
    );
  }
}

// ─── Faculty Home ─────────────────────────────────────────────────────────────
class _FacultyHome extends StatelessWidget {
  const _FacultyHome({required this.profile, required this.onNavigate});
  final UserProfile profile;
  final void Function(int) onNavigate;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _WelcomeCard(profile: profile),
          const SizedBox(height: 20),
          StreamBuilder<List<ApprovalRequest>>(
            stream: FacultyDashboard._svc.streamFacultyRequests(profile.email),
            builder: (context, snap) {
              final all = snap.data ?? [];
              final pending = all.where((r) => r.status == RequestStatus.submitted).length;
              final approved = all.where((r) => r.status == RequestStatus.approved).length;
              final rejected = all.where((r) => r.status == RequestStatus.rejected).length;
              return Row(children: [
                _StatChip(label: 'Pending',  count: pending,  color: const Color(0xFFD97706)),
                const SizedBox(width: 10),
                _StatChip(label: 'Approved', count: approved, color: const Color(0xFF16A34A)),
                const SizedBox(width: 10),
                _StatChip(label: 'Rejected', count: rejected, color: const Color(0xFFDC2626)),
              ]);
            },
          ),
          const SizedBox(height: 20),
          // Only tappable, functional cards
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 1.15,
            children: [
              _FaTapCard(icon: Icons.approval_rounded,  title: 'Approvals',     subtitle: 'Review requests', color: const Color(0xFFD97706), onTap: () => onNavigate(1)),
              _FaTapCard(icon: Icons.campaign_rounded,  title: 'Announce',      subtitle: 'Post to class',   color: const Color(0xFF00A896), onTap: () => onNavigate(2)),
              _FaTapCard(icon: Icons.badge_rounded,     title: 'CR Mgmt',       subtitle: 'Manage CRs',      color: const Color(0xFF00A896), onTap: () => onNavigate(3)),
              _FaTapCard(icon: Icons.chat_rounded,      title: 'Chat',          subtitle: 'Message CR',      color: const Color(0xFF16A34A), onTap: () => onNavigate(4)),
            ],
          ),
        ],
      ),
    );
  }
}

class _FaTapCard extends StatelessWidget {
  const _FaTapCard({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});
  final IconData icon; final String title, subtitle; final Color color; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: color.withValues(alpha: 0.08),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
              child: Icon(icon, size: 26, color: color),
            ),
            const SizedBox(height: 10),
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: color), textAlign: TextAlign.center),
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.7)), textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip(
      {required this.label, required this.count, required this.color});
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text('$count',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

// ─── Approvals Tab (with type filter) ────────────────────────────────────────
class _FacultyApprovalsTab extends StatefulWidget {
  const _FacultyApprovalsTab({required this.profile});
  final UserProfile profile;

  @override
  State<_FacultyApprovalsTab> createState() => _FacultyApprovalsTabState();
}

class _FacultyApprovalsTabState extends State<_FacultyApprovalsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  // null = All
  RequestType? _typeFilter;

  static const _filterOptions = <String, RequestType?>{
    'All': null,
    'Medical Leave': RequestType.medicalLeave,
    'OD': RequestType.od,
    'Internship': RequestType.internship,
    'Project Pass': RequestType.projectPass,
    'Hostel Withdrawal': RequestType.hostelWithdrawal,
    'Others': RequestType.others,
  };

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ApprovalRequest>>(
      stream: FacultyDashboard._svc.streamFacultyRequests(widget.profile.email),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Error: ${snap.error}'));
        }
        var all = snap.data ?? [];

        // Apply type filter client-side
        if (_typeFilter != null) {
          all = all.where((r) => r.type == _typeFilter).toList();
        }

        final pending = all.where((r) => r.status == RequestStatus.submitted).toList();
        final approved = all.where((r) => r.status == RequestStatus.approved).toList();
        final rejected = all.where((r) => r.status == RequestStatus.rejected).toList();

        return Column(
          children: [
            // ── Type filter dropdown ──────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: DropdownButtonFormField<RequestType?>(
                initialValue: _typeFilter,
                decoration: InputDecoration(
                  labelText: 'Filter by type',
                  prefixIcon: const Icon(Icons.filter_list_rounded),
                  isDense: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                ),
                items: _filterOptions.entries
                    .map((e) => DropdownMenuItem(
                        value: e.value, child: Text(e.key)))
                    .toList(),
                onChanged: (v) => setState(() => _typeFilter = v),
              ),
            ),
            const SizedBox(height: 8),
            // ── Status tabs ───────────────────────────────────────────────
            TabBar(
              controller: _tabCtrl,
              tabs: [
                Tab(text: 'Pending (${pending.length})'),
                Tab(text: 'Approved (${approved.length})'),
                Tab(text: 'Rejected (${rejected.length})'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _RequestList(requests: pending, showActions: true),
                  _RequestList(requests: approved, showActions: false),
                  _RequestList(requests: rejected, showActions: false),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({required this.requests, required this.showActions});
  final List<ApprovalRequest> requests;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded,
                size: 64,
                color: Theme.of(context)
                    .colorScheme
                    .onSurfaceVariant
                    .withValues(alpha: 0.4)),
            const SizedBox(height: 12),
            Text('No requests here.',
                style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.6))),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      itemBuilder: (context, i) =>
          _ApprovalCard(request: requests[i], showActions: showActions),
    );
  }
}

class _ApprovalCard extends StatefulWidget {
  const _ApprovalCard({required this.request, required this.showActions});
  final ApprovalRequest request;
  final bool showActions;

  @override
  State<_ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends State<_ApprovalCard> {
  final _commentCtrl = TextEditingController();
  bool _calledParents = false;
  bool _busy = false;
  bool _expanded = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _action(RequestStatus status) async {
    if (_commentCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please add a comment before taking action.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await FacultyDashboard._svc.facultyAction(
        request: widget.request,
        status: status,
        comment: _commentCtrl.text,
        calledParents: widget.request.type == RequestType.hostelWithdrawal
            ? _calledParents
            : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Request ${status.label.toLowerCase()} successfully.'),
          backgroundColor: _statusColor(status),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Action failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final color = _statusColor(req.status);
    final fmt = DateFormat('dd MMM yyyy, hh:mm a');

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          // Header
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(_typeIcon(req.type), color: color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(req.type.label,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text(req.studentName,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w500)),
                        Text(
                          '${req.admissionNo} • ${fmt.format(req.submittedAt)}',
                          style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _StatusBadge(status: req.status),
                      const SizedBox(height: 4),
                      Icon(
                        _expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Expanded content
          if (_expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Student info
                  _infoRow(context, 'Phone', req.phoneNumber.isEmpty ? '—' : req.phoneNumber),
                  _infoRow(context, 'Class', req.details['classId']?.toString() ?? '—'),
                  if (req.commentsByFA.isNotEmpty)
                    _infoRow(context, 'Previous comment', req.commentsByFA),
                  const SizedBox(height: 10),
                  // Documents
                  const Text('Documents',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: req.documents
                        .map((d) => ActionChip(
                              avatar: const Icon(Icons.picture_as_pdf_rounded,
                                  size: 16, color: Color(0xFFDC2626)),
                              label: Text(d.docType,
                                  style: const TextStyle(fontSize: 12)),
                              onPressed: () => _showDocDetail(context, d),
                            ))
                        .toList(),
                  ),
                  if (widget.showActions) ...[
                    const SizedBox(height: 14),
                    // Hostel: called parents (faculty only)
                    if (req.type == RequestType.hostelWithdrawal) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: CheckboxListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 12),
                          value: _calledParents,
                          onChanged: (v) =>
                              setState(() => _calledParents = v ?? false),
                          title: const Text('Called Parents?',
                              style: TextStyle(fontSize: 13)),
                          subtitle: const Text('Faculty verification only',
                              style: TextStyle(fontSize: 11)),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    // Comment field
                    TextField(
                      controller: _commentCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Comment (required)',
                        hintText: 'Add your remarks…',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.comment_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _action(RequestStatus.rejected),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: const Text('Reject'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFDC2626)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _action(RequestStatus.approved),
                            icon: _busy
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Approve'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showDocDetail(BuildContext context, ApprovalDocument d) {
    showDialog<void>(
      context: context,
      builder: (_) => _DocViewerDialog(requestId: widget.request.id, doc: d),
    );
  }
}

// ─── Document Viewer Dialog ───────────────────────────────────────────────────
class _DocViewerDialog extends StatefulWidget {
  const _DocViewerDialog({required this.requestId, required this.doc});
  final String requestId;
  final ApprovalDocument doc;

  @override
  State<_DocViewerDialog> createState() => _DocViewerDialogState();
}

class _DocViewerDialogState extends State<_DocViewerDialog> {
  bool _loading = true;
  String? _base64Data;
  String? _error;
  int _fileSize = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final svc = ApprovalService();
      final data = await svc.fetchDocumentData(
          widget.requestId, widget.doc.docType);
      if (!mounted) return;
      if (data == null) {
        setState(() { _error = 'Document not found.'; _loading = false; });
        return;
      }
      setState(() {
        _base64Data = data['base64Data'] as String?;
        _fileSize = (data['fileSize'] as num?)?.toInt() ?? 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = '$e'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFDC2626)),
          const SizedBox(width: 8),
          Expanded(
              child: Text(widget.doc.docType,
                  style: const TextStyle(fontSize: 16))),
        ],
      ),
      content: _loading
          ? const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()))
          : _error != null
              ? Text(_error!, style: const TextStyle(color: Color(0xFFDC2626)))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _row(context, 'Stored as', widget.doc.storedFileName),
                    _row(context, 'Original',
                        widget.doc.originalFileName.isEmpty
                            ? '—'
                            : widget.doc.originalFileName),
                    _row(context, 'Size',
                        '${(_fileSize / 1024).toStringAsFixed(1)} KB'),
                    const SizedBox(height: 12),
                    if (_base64Data != null && _base64Data!.isNotEmpty)
                      FileViewerTile(
                        fileName: widget.doc.originalFileName.isNotEmpty 
                            ? widget.doc.originalFileName 
                            : widget.doc.storedFileName,
                        base64Data: _base64Data,
                        fileSizeBytes: _fileSize.toInt(),
                        mimeType: 'application/pdf',
                        accentColor: const Color(0xFFDC2626),
                      ),
                  ],
                ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 80,
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            Expanded(
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

// ─── Announcements Tab ────────────────────────────────────────────────────────
class _FacultyAnnouncementsTab extends StatefulWidget {
  const _FacultyAnnouncementsTab({required this.profile});
  final UserProfile profile;
  @override
  State<_FacultyAnnouncementsTab> createState() => _FacultyAnnouncementsTabState();
}

class _FacultyAnnouncementsTabState extends State<_FacultyAnnouncementsTab> {
  final _svc = AnnouncementService();
  final _titleCtrl = TextEditingController();
  final _descCtrl  = TextEditingController();
  final _classCtrl = TextEditingController();
  String _priority = 'normal'; // normal / important / urgent
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    if (widget.profile.classIds.length == 1) _classCtrl.text = widget.profile.classIds.first;
  }

  @override
  void dispose() { _titleCtrl.dispose(); _descCtrl.dispose(); _classCtrl.dispose(); super.dispose(); }

  String get _classId => _classCtrl.text.trim().isNotEmpty
      ? _classCtrl.text.trim()
      : (widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first);

  Future<void> _post() async {
    final title = _titleCtrl.text.trim();
    final desc  = _descCtrl.text.trim();
    if (title.isEmpty || desc.isEmpty || _classId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill all fields.')));
      return;
    }
    setState(() => _posting = true);
    try {
      await _svc.createWithPriority(
        title: title,
        description: desc,
        classId: _classId,
        priority: _priority,
      );
      if (!mounted) return;
      _titleCtrl.clear(); _descCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Announcement posted.'),
        backgroundColor: Color(0xFF16A34A),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _posting = false); }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // ── Compose card ──────────────────────────────────────────────────
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFF00A896).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.campaign_rounded, color: Color(0xFF00A896))),
              const SizedBox(width: 12),
              Text('New Announcement', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 16),
            // Priority selector
            const Text('Priority', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 8),
            Row(children: [
              for (final p in ['normal', 'important', 'urgent'])
                Expanded(child: Padding(padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(_priorityLabel(p), style: TextStyle(fontSize: 11,
                        color: _priority == p ? Colors.white : _priorityColor(p),
                        fontWeight: FontWeight.w600)),
                    selected: _priority == p,
                    selectedColor: _priorityColor(p),
                    backgroundColor: _priorityColor(p).withValues(alpha: 0.1),
                    side: BorderSide(color: _priorityColor(p).withValues(alpha: 0.4)),
                    onSelected: (_) => setState(() => _priority = p),
                  ))),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _titleCtrl,
                decoration: InputDecoration(labelText: 'Title',
                    prefixIcon: const Icon(Icons.title_rounded),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
            const SizedBox(height: 12),
            TextField(controller: _descCtrl, maxLines: 4,
                decoration: InputDecoration(labelText: 'Description', alignLabelWithHint: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
            const SizedBox(height: 12),
            widget.profile.classIds.length > 1
                ? DropdownButtonFormField<String>(
                    initialValue: _classCtrl.text.isEmpty ? null : _classCtrl.text,
                    decoration: InputDecoration(labelText: 'Class ID', prefixIcon: const Icon(Icons.class_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                    items: widget.profile.classIds.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => setState(() => _classCtrl.text = v ?? ''),
                  )
                : TextField(controller: _classCtrl, textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(labelText: 'Class ID', prefixIcon: const Icon(Icons.class_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _posting ? null : () => _post(),
              icon: _posting ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label: Text(_posting ? 'Posting…' : 'Post Announcement'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            )),
          ])),
        ),
        const SizedBox(height: 20),
        Text('Your Announcements', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        StreamBuilder<List<Announcement>>(
          stream: _svc.streamByAuthor(widget.profile.email),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            final list = snap.data ?? [];
            if (list.isEmpty) {
              return const Center(child: Padding(padding: EdgeInsets.all(24),
                child: Text('No announcements yet.', style: TextStyle(color: Colors.grey))));
            }
            return Column(children: list.map((a) => _AnnouncementTile(announcement: a,
                onDelete: () => _svc.delete(a.id))).toList());
          },
        ),
      ]),
    );
  }

  Color _priorityColor(String p) => switch (p) {
        'urgent'    => const Color(0xFFDC2626),
        'important' => const Color(0xFFD97706),
        _           => const Color(0xFF00A896),
      };

  String _priorityLabel(String p) => switch (p) {
        'urgent'    => '🔴 Urgent',
        'important' => '🟡 Important',
        _           => '🔵 Normal',
      };
}

class _AnnouncementTile extends StatelessWidget {
  const _AnnouncementTile({required this.announcement, required this.onDelete});
  final Announcement announcement;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isCancelled = announcement.isCancelled;
    final priority = announcement.priority;
    final Color borderColor = switch (priority) {
      'urgent'    => const Color(0xFFDC2626),
      'important' => const Color(0xFFD97706),
      _           => const Color(0xFF00A896),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor.withValues(alpha: 0.4), width: 1.5)),
      child: ListTile(
        leading: Container(padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: borderColor.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(isCancelled ? Icons.cancel_rounded : Icons.campaign_rounded, color: borderColor, size: 20)),
        title: Text(announcement.title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13,
                color: priority == 'urgent' ? const Color(0xFFDC2626) : null)),
        subtitle: Text(
          '${announcement.description}\nClass: ${announcement.classId} • '
          '${DateFormat('dd MMM yyyy').format(announcement.createdAt)}',
          style: const TextStyle(fontSize: 11), maxLines: 3, overflow: TextOverflow.ellipsis),
        isThreeLine: true,
        trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
            onPressed: onDelete),
      ),
    );
  }
}

// ─── Notifications Tab ────────────────────────────────────────────────────────
class _FacultyNotificationsTab extends StatefulWidget {
  const _FacultyNotificationsTab({required this.profile});
  final UserProfile profile;

  @override
  State<_FacultyNotificationsTab> createState() => _FacultyNotificationsTabState();
}

class _FacultyNotificationsTabState extends State<_FacultyNotificationsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FacultyDashboard._svc.streamNotifications(widget.profile.email),
      builder: (context, snap) {
        final rawDocs = snap.data?.docs ?? [];
        final docs = [...rawDocs]..sort((a, b) {
            final ta = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            final tb = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            return tb.compareTo(ta);
          });

        return Column(children: [
          TabBar(
            controller: _tab,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: const [
              Tab(icon: Icon(Icons.all_inbox_rounded, size: 16), text: 'All'),
              Tab(icon: Icon(Icons.approval_rounded, size: 16), text: 'Approvals'),
              Tab(icon: Icon(Icons.inbox_rounded, size: 16), text: 'Requests'),
              Tab(icon: Icon(Icons.campaign_rounded, size: 16), text: 'Announcements'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _FaNotifList(docs: docs, typeFilter: null),
                _FaNotifList(docs: docs, typeFilter: 'approved,rejected,submitted'),
                _FaNotifList(docs: docs, typeFilter: 'student_request,request_closed,request_acknowledged'),
                _FaNotifList(docs: docs, typeFilter: 'announcement,class_cancelled'),
              ],
            ),
          ),
        ]);
      },
    );
  }
}

class _FaNotifList extends StatelessWidget {
  const _FaNotifList({required this.docs, required this.typeFilter});
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  final String? typeFilter;

  @override
  Widget build(BuildContext context) {
    var filtered = docs;
    if (typeFilter != null) {
      final types = typeFilter!.split(',');
      filtered = docs.where((d) {
        final t = (d.data()['type'] as String?) ?? '';
        return types.any((f) => t.contains(f));
      }).toList();
    }
    if (filtered.isEmpty) {
      return const Center(child: Text('No notifications here.', style: TextStyle(color: Colors.grey)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      itemBuilder: (context, i) {
        final data = filtered[i].data();
        final isRead = (data['read'] as bool?) ?? false;
        final type = (data['type'] as String?) ?? '';
        final isRequest = type.contains('request');
        final isApproval = type.contains('approved') || type.contains('rejected');
        final nc = isApproval ? const Color(0xFF16A34A)
            : isRequest ? const Color(0xFFD97706)
            : const Color(0xFF00A896);
        final ts = (data['createdAt'] as Timestamp?)?.toDate();
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          color: isRead ? null : nc.withValues(alpha: 0.05),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: nc.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(
                isApproval ? Icons.approval_rounded
                    : isRequest ? Icons.inbox_rounded
                    : Icons.notifications_outlined,
                color: nc, size: 20,
              ),
            ),
            title: Text((data['title'] as String?) ?? 'Notification',
                style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.w600, fontSize: 14)),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((data['message'] as String?) ?? '', style: const TextStyle(fontSize: 12)),
              if (ts != null)
                Text(DateFormat('dd MMM, hh:mm a').format(ts),
                    style: TextStyle(fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.6))),
            ]),
            trailing: isRead ? null : Container(
              width: 8, height: 8,
              decoration: BoxDecoration(color: nc, shape: BoxShape.circle),
            ),
            onTap: () {
              if (!isRead) FacultyDashboard._svc.markNotificationRead(filtered[i].id);
            },
          ),
        );
      },
    );
  }
}

// ─── Shared helpers ───────────────────────────────────────────────────────────
Widget _infoRow(BuildContext context, String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final RequestStatus status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(status), size: 11, color: color),
          const SizedBox(width: 3),
          Text(status.label,
              style: TextStyle(
                  fontSize: 10, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ─── Welcome card ─────────────────────────────────────────────────────────────
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0D1B2A), Color(0xFF00A896)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            child: Text(
              profile.name.isNotEmpty ? profile.name[0].toUpperCase() : 'F',
              style: const TextStyle(
                  fontSize: 24,
                  color: Colors.white,
                  fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Faculty Advisor',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12)),
                Text(profile.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                if (profile.classIds.isNotEmpty)
                  Text('Advising: ${profile.classIds.join(", ")}',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Actions grid ─────────────────────────────────────────────────────────────
// ─── CR Management Tab ────────────────────────────────────────────────────────
class _FacultyCRManagementTab extends StatefulWidget {
  const _FacultyCRManagementTab({required this.profile});
  final UserProfile profile;
  @override
  State<_FacultyCRManagementTab> createState() => _FacultyCRManagementTabState();
}

class _FacultyCRManagementTabState extends State<_FacultyCRManagementTab> {
  final _svc = CRService();
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _nameCtrl  = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _classCtrl = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.profile.classIds.length == 1) {
      _classCtrl.text = widget.profile.classIds.first;
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose(); _nameCtrl.dispose();
    _phoneCtrl.dispose(); _classCtrl.dispose();
    super.dispose();
  }

  Future<void> _assign() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await _svc.assignCR(
        email: _emailCtrl.text.trim(),
        classId: _classCtrl.text.trim(),
        name: _nameCtrl.text.trim(),
        phoneNumber: _phoneCtrl.text.trim(),
      );
      if (!mounted) return;
      _emailCtrl.clear(); _nameCtrl.clear(); _phoneCtrl.clear();
      _snack('CR assigned and notified.', ok: true);
    } catch (e) {
      if (!mounted) return;
      _snack('$e', ok: false);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg, {required bool ok}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
      ));

  @override
  Widget build(BuildContext context) {
    final classId = _classCtrl.text.trim().isNotEmpty
        ? _classCtrl.text.trim().toUpperCase()
        : (widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // ── Assign form ──────────────────────────────────────────────────────
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: const Color(0xFF00A896).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.badge_rounded, color: Color(0xFF00A896))),
                  const SizedBox(width: 12),
                  Text('Assign Class Representative',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                ]),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _dec('Student Email *', Icons.email_outlined),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: _dec('Full Name', Icons.person_outline_rounded),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: _dec('Phone Number', Icons.phone_outlined),
                ),
                const SizedBox(height: 12),
                widget.profile.classIds.length > 1
                    ? DropdownButtonFormField<String>(
                        initialValue: _classCtrl.text.isEmpty ? null : _classCtrl.text,
                        decoration: _dec('Class ID *', Icons.class_outlined),
                        items: widget.profile.classIds
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) => setState(() => _classCtrl.text = v ?? ''),
                        validator: (v) => (v ?? '').isEmpty ? 'Required' : null,
                      )
                    : TextFormField(
                        controller: _classCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: _dec('Class ID *', Icons.class_outlined),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                      ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _loading ? null : _assign,
                    icon: _loading
                        ? const SizedBox(width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.assignment_ind_rounded),
                    label: Text(_loading ? 'Assigning…' : 'Assign as CR'),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF00A896),
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 24),
        // ── Current CRs ──────────────────────────────────────────────────────
        Text('Current CRs — $classId',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (classId.isEmpty)
          const Text('No class assigned.', style: TextStyle(color: Colors.grey))
        else
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _svc.streamCRsForClass(classId),
            builder: (context, snap) {
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const Text('No CRs assigned yet.', style: TextStyle(color: Colors.grey));
              }
              return Column(
                children: list.map((cr) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF00A896).withValues(alpha: 0.12),
                      child: Text(
                        (cr['name'] as String? ?? cr['email'] as String? ?? 'C')[0].toUpperCase(),
                        style: const TextStyle(color: Color(0xFF00A896), fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(cr['name'] as String? ?? cr['email'] as String? ?? '—',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(cr['email'] as String? ?? '—', style: const TextStyle(fontSize: 11)),
                      if ((cr['phoneNumber'] as String? ?? '').isNotEmpty)
                        Text(cr['phoneNumber'] as String, style: const TextStyle(fontSize: 11)),
                    ]),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.person_remove_rounded, color: Color(0xFFDC2626)),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Remove CR?'),
                            content: Text('Remove ${cr['email']} as CR for $classId?'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true && mounted) {
                          await _svc.removeCR(email: cr['email'] as String, classId: classId);
                          if (mounted) _snack('CR removed.', ok: true);
                        }
                      },
                    ),
                  ),
                )).toList(),
              );
            },
          ),
      ]),
    );
  }

  InputDecoration _dec(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );
}

// ─── FA: Student Requests Tab ─────────────────────────────────────────────────
class _FacultyStudentRequestsTab extends StatelessWidget {
  const _FacultyStudentRequestsTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final classId = profile.classIds.isEmpty ? '' : profile.classIds.first;
    if (classId.isEmpty) return const Center(child: Text('No class assigned.'));

    final svc = CRService();
    return StreamBuilder<List<StudentRequest>>(
      stream: svc.streamRequestsForClass(classId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data ?? [];
        // Show forwarded + acknowledged (not yet closed)
        final pending = all.where((r) =>
            r.status == StudentRequestStatus.forwardedToFA).toList();
        final closed = all.where((r) =>
            r.status == StudentRequestStatus.closedByFA).toList();

        if (pending.isEmpty && closed.isEmpty) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.inbox_rounded, size: 64,
                  color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.35)),
              const SizedBox(height: 12),
              const Text('No forwarded requests yet.', style: TextStyle(color: Colors.grey)),
            ]),
          );
        }

        return ListView(padding: const EdgeInsets.all(16), children: [
          if (pending.isNotEmpty) ...[
            Text('Pending — $classId',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ...pending.map((r) => _FARequestCard(request: r, svc: svc)),
            const SizedBox(height: 20),
          ],
          if (closed.isNotEmpty) ...[
            Text('Closed — $classId',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 10),
            ...closed.map((r) => _FARequestCard(request: r, svc: svc)),
          ],
        ]);
      },
    );
  }
}

class _FARequestCard extends StatefulWidget {
  const _FARequestCard({required this.request, required this.svc});
  final StudentRequest request;
  final CRService svc;
  @override
  State<_FARequestCard> createState() => _FARequestCardState();
}

class _FARequestCardState extends State<_FARequestCard> {
  final _commentCtrl = TextEditingController();
  bool _busy = false;
  bool _expanded = false;

  @override
  void dispose() { _commentCtrl.dispose(); super.dispose(); }

  bool get _isClosed => widget.request.status == StudentRequestStatus.closedByFA;
  bool get _isAcknowledged => widget.request.faAcknowledged;

  Future<void> _markDone() async {
    if (_commentCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Add a comment before marking done.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.svc.closeRequest(widget.request.id, _commentCtrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Marked as done. CR & student notified.'),
          backgroundColor: Color(0xFF16A34A)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _willLookInto() async {
    setState(() => _busy = true);
    try {
      await widget.svc.willLookIntoIt(widget.request.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('👀 CR notified that you\'re looking into it.'),
          backgroundColor: Color(0xFFD97706)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final statusColor = _isClosed ? const Color(0xFF16A34A)
        : _isAcknowledged ? const Color(0xFFD97706)
        : const Color(0xFF00A896);
    final statusLabel = _isClosed ? 'Done'
        : _isAcknowledged ? 'Looking Into It'
        : 'Pending';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withValues(alpha: 0.25)),
      ),
      child: Column(children: [
        // Header — always visible
        InkWell(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(
                  _isClosed ? Icons.check_circle_rounded
                      : _isAcknowledged ? Icons.visibility_rounded
                      : Icons.inbox_rounded,
                  color: statusColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(req.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('${req.studentName} · ${DateFormat('dd MMM').format(req.createdAt)}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withValues(alpha: 0.4))),
                child: Text(statusLabel,
                    style: TextStyle(fontSize: 10, color: statusColor, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 4),
              Icon(_expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                  color: Colors.grey),
            ]),
          ),
        ),

        // Expanded details + actions
        if (_expanded) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(req.description, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              Text('Student: ${req.studentEmail}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
              if (req.crComment.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: const Color(0xFF00A896).withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(8)),
                  child: Row(children: [
                    const Icon(Icons.badge_rounded, size: 14, color: Color(0xFF00A896)),
                    const SizedBox(width: 6),
                    Expanded(child: Text('CR: ${req.crComment}',
                        style: const TextStyle(fontSize: 12))),
                  ]),
                ),
              ],
              if (req.faComment.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: const Color(0xFF16A34A).withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(8)),
                  child: Row(children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 14, color: Color(0xFF16A34A)),
                    const SizedBox(width: 6),
                    Expanded(child: Text('FA: ${req.faComment}',
                        style: const TextStyle(fontSize: 12))),
                  ]),
                ),
              ],

              // Actions — only if not yet closed
              if (!_isClosed) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _commentCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Comment (required to mark done)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.comment_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  // Will Look Into It
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (_busy || _isAcknowledged) ? null : _willLookInto,
                      icon: Icon(
                        _isAcknowledged ? Icons.visibility_rounded : Icons.visibility_outlined,
                        size: 16,
                      ),
                      label: Text(_isAcknowledged ? 'Acknowledged' : 'Will Look Into It',
                          style: const TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFD97706),
                        side: const BorderSide(color: Color(0xFFD97706)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Mark Done
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _markDone,
                      icon: _busy
                          ? const SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check_circle_rounded, size: 16),
                      label: const Text('Mark Done', style: TextStyle(fontSize: 12)),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
        ],
      ]),
    );
  }
}
