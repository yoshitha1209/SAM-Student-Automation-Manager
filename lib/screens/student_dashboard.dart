import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/approval_request.dart';
import '../models/user_profile.dart';
import '../sam_app.dart';
import '../services/announcement_service.dart';
import '../services/approval_service.dart';
import '../services/auth_service.dart';
import '../services/cr_service.dart';
import '../services/hosteller_notification_service.dart';
import '../services/mentor_service.dart';
import '../services/pinned_service.dart';
import '../widgets/course_dashboard_tab.dart';
import '../widgets/editable_profile_tab.dart';
import '../widgets/file_viewer_tile.dart';
import '../widgets/pinned_items_tab.dart';
import '../widgets/sam_app_shell.dart';
import 'student_class_chat_screen.dart';

// ─── helpers ──────────────────────────────────────────────────────────────────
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

// ─── root ─────────────────────────────────────────────────────────────────────
class StudentDashboard extends StatefulWidget {
  const StudentDashboard({
    super.key,
    required this.authService,
    required this.profile,
  });

  static const String routeName = '/dashboard/student';
  static final ApprovalService _svc = ApprovalService();

  final AuthService authService;
  final UserProfile profile;

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  // Expose a way for child widgets to navigate to a specific page index
  int _shellIndex = 0;

  void _navigateTo(int index) {
    setState(() => _shellIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      HostellerNotificationService.instance.initialize(
        accommodationType: widget.profile.accommodationType,
        userId: widget.profile.email,
        navigatorKey: samNavigatorKey,
        notificationsEnabled: widget.profile.notificationsEnabled,
      );
    });

    return SamAppShell(
      profile: widget.profile,
      authService: widget.authService,
      roleLabel: 'Student',
      avatarIcon: Icons.school_rounded,
      headerGradientColors: const [Color(0xFF00A896), Color(0xFF007A6E)],
      initialIndex: _shellIndex,
      onIndexChanged: (i) => setState(() => _shellIndex = i),
      pages: [
        SamShellPage(
          title: 'Dashboard',
          icon: Icons.dashboard_rounded,
          child: _DashboardHome(profile: widget.profile, onNavigate: _navigateTo),
        ),
        SamShellPage(
          title: 'New Request',
          icon: Icons.note_add_rounded,
          child: _StudentNewRequestTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Current',
          icon: Icons.hourglass_bottom_rounded,
          child: _StudentRequestsListTab(
            profile: widget.profile,
            title: 'Current Requests',
            filterStatus: RequestStatus.submitted,
          ),
        ),
        SamShellPage(
          title: 'History',
          icon: Icons.history_rounded,
          child: _StudentHistoryTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Class Chat',
          icon: Icons.chat_rounded,
          child: StudentClassChatScreen(profile: widget.profile, authService: widget.authService),
        ),
        SamShellPage(
          title: 'Pinned',
          icon: Icons.push_pin_rounded,
          child: const PinnedItemsTab(),
        ),
        SamShellPage(
          title: 'Notifications',
          icon: Icons.notifications_rounded,
          child: _StudentNotificationsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Announcements',
          icon: Icons.campaign_rounded,
          child: _StudentAllAnnouncementsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Raise Issue',
          icon: Icons.report_problem_rounded,
          child: _StudentRaiseRequestTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'My Issues',
          icon: Icons.inbox_rounded,
          child: _StudentMyRequestsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Materials',
          icon: Icons.folder_rounded,
          child: _StudentMaterialsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Assignments',
          icon: Icons.assignment_rounded,
          child: _StudentAssignmentsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Evaluations',
          icon: Icons.quiz_rounded,
          child: _StudentEvaluationsTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Courses',
          icon: Icons.menu_book_rounded,
          child: CourseDashboardTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'My Tasks',
          icon: Icons.checklist_rounded,
          child: _StudentTasksTab(profile: widget.profile),
        ),
        SamShellPage(
          title: 'Profile',
          icon: Icons.person_rounded,
          child: EditableProfileTab(
            profile: widget.profile,
            accentColor: const Color(0xFF00A896),
            showAdmissionNo: true,
          ),
        ),
      ],
    );
  }
}

// ─── Dashboard Home ───────────────────────────────────────────────────────────
class _DashboardHome extends StatefulWidget {
  const _DashboardHome({required this.profile, required this.onNavigate});
  final UserProfile profile;
  final void Function(int pageIndex) onNavigate;
  @override
  State<_DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<_DashboardHome> {
  @override
  void initState() {
    super.initState();
    if (widget.profile.classIds.isNotEmpty) {
      MentorService().sendDeadlineReminders(
        widget.profile.email,
        widget.profile.classIds.first,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _WelcomeCard(profile: widget.profile),
          const SizedBox(height: 20),
          StreamBuilder<List<ApprovalRequest>>(
            stream: StudentDashboard._svc.streamStudentRequests(widget.profile.email),
            builder: (context, snap) {
              if (snap.hasError) {
                return _ErrorCard(message: 'Could not load requests: ${snap.error}');
              }
              final all = snap.data ?? [];
              final pending = all.where((r) => r.status == RequestStatus.submitted).length;
              final approved = all.where((r) => r.status == RequestStatus.approved).length;
              final rejected = all.where((r) => r.status == RequestStatus.rejected).length;
              return Column(
                children: [
                  Row(
                    children: [
                      _StatChip(label: 'Pending', count: pending, color: const Color(0xFFD97706)),
                      const SizedBox(width: 10),
                      _StatChip(label: 'Approved', count: approved, color: const Color(0xFF16A34A)),
                      const SizedBox(width: 10),
                      _StatChip(label: 'Rejected', count: rejected, color: const Color(0xFFDC2626)),
                    ],
                  ),
                  if (all.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Recent Requests',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 10),
                    ...all.take(3).map((r) => _RequestCard(
                          request: r,
                          profile: widget.profile,
                          compact: true,
                        )),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          _ProfileSummaryCard(profile: widget.profile),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.count, required this.color});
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
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

// ─── New Request Tab ──────────────────────────────────────────────────────────
class _StudentNewRequestTab extends StatefulWidget {
  const _StudentNewRequestTab({required this.profile});
  final UserProfile profile;
  @override
  State<_StudentNewRequestTab> createState() => _StudentNewRequestTabState();
}

class _StudentNewRequestTabState extends State<_StudentNewRequestTab> {
  RequestType _type = RequestType.medicalLeave;
  final _notesCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  DateTime? _fromDate;
  DateTime? _toDate;
  final Map<String, SelectedRequestFile> _files = {};
  bool _submitting = false;
  final Map<String, double> _progress = {};

  @override
  void dispose() {
    _notesCtrl.dispose();
    _distanceCtrl.dispose();
    super.dispose();
  }

  List<String> get _required =>
      ApprovalService.requiredDocTypes[_type] ?? [];
  List<String> get _slots {
    final base = List<String>.from(_required);
    if (!base.contains('Others')) base.add('Others');
    return base;
  }

  Future<void> _pick(String docType) async {
    final file = await StudentDashboard._svc.pickSinglePdf(docType);
    if (!mounted) return;
    if (file == null) {
      _snack('Please select a valid PDF file.');
      return;
    }
    setState(() => _files[docType] = file);
    _snack('✓ ${file.fileName}');
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? (_fromDate ?? now) : (_toDate ?? _fromDate ?? now),
      firstDate: now.subtract(const Duration(days: 730)),
      lastDate: now.add(const Duration(days: 1825)),
      helpText: isFrom ? 'From Date' : 'To Date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _fromDate = picked;
        if (_toDate != null && _toDate!.isBefore(picked)) _toDate = null;
      } else {
        _toDate = picked;
      }
    });
  }

  Future<void> _submit() async {
    // Validate admission number
    final latestProfile =
        await StudentDashboard._svc.fetchStudentProfile(widget.profile.email);
    if (!mounted) return;
    final sp = latestProfile ?? widget.profile;
    if ((sp.admissionNo ?? '').trim().isEmpty) {
      _snack('Admission number missing. Go to Profile tab and save it first.');
      return;
    }
    // Validate required docs
    final missing = _required.where((d) => !_files.containsKey(d)).toList();
    if (missing.isNotEmpty) {
      _snack('Please upload: ${missing.first}');
      return;
    }
    if (_type == RequestType.hostelWithdrawal) {
      if (_distanceCtrl.text.trim().isEmpty ||
          int.tryParse(_distanceCtrl.text.trim()) == null) {
        _snack('Enter a valid distance in KM.');
        return;
      }
    }
    if (_type == RequestType.internship) {
      if (_fromDate == null || _toDate == null) {
        _snack('Select both From and To dates.');
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      final details = <String, dynamic>{
        'customReason': _notesCtrl.text.trim(),
        if (_type == RequestType.internship &&
            _fromDate != null &&
            _toDate != null) ...{
          'internshipFrom': _fromDate!.toIso8601String(),
          'internshipTo': _toDate!.toIso8601String(),
        },
        if (_type == RequestType.hostelWithdrawal &&
            _distanceCtrl.text.trim().isNotEmpty)
          'distanceFromCollegeKm': num.tryParse(_distanceCtrl.text.trim()) ?? 0,
      };

      await StudentDashboard._svc.submitRequest(
        student: sp,
        type: _type,
        details: details,
        files: _files.values.toList(),
        onProgress: (docType, p) {
          if (mounted) setState(() => _progress[docType] = p);
        },
      );

      if (!mounted) return;
      setState(() {
        _files.clear();
        _notesCtrl.clear();
        _distanceCtrl.clear();
        _fromDate = null;
        _toDate = null;
        _progress.clear();
      });
      _snack('Request submitted successfully!');
    } catch (e) {
      if (!mounted) return;
      _snack('Submission failed: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Request type
          _card(
            context,
            title: 'Request Type',
            child: DropdownButtonFormField<RequestType>(
              initialValue: _type,
              decoration: InputDecoration(
                prefixIcon: Icon(_typeIcon(_type)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: RequestType.values
                  .map((e) => DropdownMenuItem(
                      value: e,
                      child: Row(children: [
                        Icon(_typeIcon(e), size: 18),
                        const SizedBox(width: 8),
                        Text(e.label),
                      ])))
                  .toList(),
              onChanged: (v) => setState(() {
                _type = v ?? RequestType.medicalLeave;
                _files.clear();
                _progress.clear();
              }),
            ),
          ),
          const SizedBox(height: 12),
          // Internship dates
          if (_type == RequestType.internship)
            _card(
              context,
              title: 'Internship Duration',
              child: Row(
                children: [
                  Expanded(
                      child: _DateField(
                          label: 'From Date',
                          value: _fromDate,
                          onTap: () => _pickDate(isFrom: true))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _DateField(
                          label: 'To Date',
                          value: _toDate,
                          onTap: () => _pickDate(isFrom: false))),
                ],
              ),
            ),
          if (_type == RequestType.internship) const SizedBox(height: 12),
          // Hostel distance
          if (_type == RequestType.hostelWithdrawal)
            _card(
              context,
              title: 'Hostel Details',
              child: TextField(
                controller: _distanceCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Distance from college (KM)',
                  prefixIcon: const Icon(Icons.directions_car_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          if (_type == RequestType.hostelWithdrawal) const SizedBox(height: 12),
          // Notes
          _card(
            context,
            title: 'Additional Notes',
            child: TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Add any relevant notes…',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Documents
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel(context, 'Upload Documents (PDF only)'),
                  const SizedBox(height: 4),
                  Text(
                    'Auto-renamed: AdmissionNo_DocumentType.pdf',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  ..._slots.map((docType) => _DocSlot(
                        docType: docType,
                        isRequired: _required.contains(docType),
                        file: _files[docType],
                        progress: _progress[docType],
                        isSubmitting: _submitting,
                        onPick: () => _pick(docType),
                      )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label: Text(_submitting
                  ? (_progress.isNotEmpty
                      ? 'Processing ${_progress.entries.where((e) => e.value < 1.0).map((e) => e.key).firstOrNull ?? "files"}…'
                      : 'Saving to Firestore…')
                  : 'Submit Request'),
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16)),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _DocSlot extends StatelessWidget {
  const _DocSlot({
    required this.docType,
    required this.isRequired,
    required this.file,
    required this.progress,
    required this.isSubmitting,
    required this.onPick,
  });

  final String docType;
  final bool isRequired;
  final SelectedRequestFile? file;
  final double? progress;
  final bool isSubmitting;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final uploaded = file != null;
    final isUploading = isSubmitting && progress != null && progress! < 1.0;
    final color = uploaded ? const Color(0xFF16A34A) : Theme.of(context).colorScheme.onSurfaceVariant;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: uploaded
            ? const Color(0xFF16A34A).withValues(alpha: 0.07)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: uploaded
              ? const Color(0xFF16A34A).withValues(alpha: 0.4)
              : Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                uploaded ? Icons.picture_as_pdf_rounded : Icons.upload_file_outlined,
                color: color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(docType,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13)),
                        if (isRequired) ...[
                          const SizedBox(width: 4),
                          const Text('*',
                              style: TextStyle(
                                  color: Color(0xFFDC2626),
                                  fontWeight: FontWeight.bold)),
                        ],
                      ],
                    ),
                    if (isUploading)
                      Text('Processing… ${((progress ?? 0) * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF00A896)))
                    else if (uploaded)
                      Text(file!.fileName,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF16A34A)),
                          overflow: TextOverflow.ellipsis)
                    else
                      Text('No file selected',
                          style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant)),
                  ],
                ),
              ),
              if (!isSubmitting)
                OutlinedButton(
                  onPressed: onPick,
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: Text(uploaded ? 'Replace' : 'Upload',
                      style: const TextStyle(fontSize: 12)),
                ),
            ],
          ),
          if (isUploading) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor:
                    const Color(0xFF00A896).withValues(alpha: 0.15),
                valueColor:
                    const AlwaysStoppedAnimation(Color(0xFF00A896)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Current Requests Tab ─────────────────────────────────────────────────────
class _StudentRequestsListTab extends StatelessWidget {
  const _StudentRequestsListTab({
    required this.profile,
    required this.title,
    required this.filterStatus,
  });

  final UserProfile profile;
  final String title;
  final RequestStatus filterStatus;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ApprovalRequest>>(
      stream: StudentDashboard._svc.streamStudentRequests(profile.email),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return _ErrorCard(message: 'Error: ${snap.error}');
        }
        final list = (snap.data ?? [])
            .where((r) => r.status == filterStatus)
            .toList();
        return _RequestListView(title: title, list: list, profile: profile);
      },
    );
  }
}

// ─── History Tab ──────────────────────────────────────────────────────────────
class _StudentHistoryTab extends StatelessWidget {
  const _StudentHistoryTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ApprovalRequest>>(
      stream: StudentDashboard._svc.streamStudentRequests(profile.email),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return _ErrorCard(message: 'Error: ${snap.error}');
        }
        final list = (snap.data ?? [])
            .where((r) => r.status != RequestStatus.submitted)
            .toList();
        return _RequestListView(
            title: 'Request History', list: list, profile: profile);
      },
    );
  }
}

class _RequestListView extends StatelessWidget {
  const _RequestListView(
      {required this.title, required this.list, required this.profile});
  final String title;
  final List<ApprovalRequest> list;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded,
                size: 64,
                color: Theme.of(context)
                    .colorScheme
                    .onSurfaceVariant
                    .withValues(alpha: 0.35)),
            const SizedBox(height: 12),
            Text(title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.6))),
            const SizedBox(height: 4),
            Text('Nothing here yet.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.5))),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
          );
        }
        return _RequestCard(request: list[i - 1], profile: profile);
      },
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard(
      {required this.request, required this.profile, this.compact = false});
  final ApprovalRequest request;
  final UserProfile profile;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(request.status);
    final fmt = DateFormat('dd MMM yyyy, hh:mm a');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showDetail(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_typeIcon(request.type), color: color, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(request.type.label,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 15)),
                        Text(
                          'v${request.version} • ${fmt.format(request.submittedAt)}',
                          style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  _StatusBadge(status: request.status),
                ],
              ),
              if (!compact && request.commentsByFA.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.comment_outlined,
                          size: 14,
                          color: Theme.of(context).colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(request.commentsByFA,
                            style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant)),
                      ),
                    ],
                  ),
                ),
              ],
              if (!compact && request.status == RequestStatus.rejected) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _StudentResubmitSheet.show(
                        context: context,
                        profile: profile,
                        request: request),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Resubmit'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFDC2626))),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, ctrl) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text('${request.type.label} — Details',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                  _StatusBadge(status: request.status),
                ],
              ),
              const SizedBox(height: 12),
              _infoRow(context, 'Admission No', request.admissionNo),
              _infoRow(context, 'Submitted',
                  DateFormat('dd MMM yyyy, hh:mm a').format(request.submittedAt)),
              if (request.commentsByFA.isNotEmpty)
                _infoRow(context, 'FA Comment', request.commentsByFA),
              const Divider(height: 20),
              const Text('Documents',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  controller: ctrl,
                  children: request.documents.isEmpty
                      ? [
                          const Text('No documents attached.',
                              style: TextStyle(fontSize: 13))
                        ]
                      : request.documents
                          .map((d) => ListTile(
                                dense: true,
                                leading: const Icon(Icons.picture_as_pdf_rounded,
                                    color: Color(0xFFDC2626)),
                                title: Text(d.docType,
                                    style: const TextStyle(fontSize: 13)),
                                subtitle: Text(d.storedFileName,
                                    style: const TextStyle(fontSize: 11)),
                              ))
                          .toList(),
                ),
              ),
              if (request.status == RequestStatus.rejected) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _StudentResubmitSheet.show(
                          context: context,
                          profile: profile,
                          request: request);
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Resubmit'),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Notifications Tab ────────────────────────────────────────────────────────
class _StudentNotificationsTab extends StatefulWidget {
  const _StudentNotificationsTab({required this.profile});
  final UserProfile profile;
  @override
  State<_StudentNotificationsTab> createState() => _StudentNotificationsTabState();
}

class _StudentNotificationsTabState extends State<_StudentNotificationsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final Set<String> _shown = {};

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: StudentDashboard._svc.streamNotifications(widget.profile.email),
      builder: (context, snap) {
        if (snap.hasError) return _ErrorCard(message: '${snap.error}');
        final docs = snap.data?.docs ?? [];
        final sorted = [...docs]..sort((a, b) {
            final ta = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            final tb = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            return tb.compareTo(ta);
          });

        // Popup for newest unread
        if (sorted.isNotEmpty && !_shown.contains(sorted.first.id)) {
          final d = sorted.first.data();
          final isRead = (d['read'] as bool?) ?? false;
          if (!isRead) {
            _shown.add(sorted.first.id);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Row(children: [
                  const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text((d['message'] as String?) ?? 'New notification')),
                ]),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ));
            });
          }
        }

        return Column(children: [
          TabBar(
            controller: _tab,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: const [
              Tab(icon: Icon(Icons.all_inbox_rounded, size: 16), text: 'All'),
              Tab(icon: Icon(Icons.check_circle_outline_rounded, size: 16), text: 'Approvals'),
              Tab(icon: Icon(Icons.campaign_rounded, size: 16), text: 'Announcements'),
              Tab(icon: Icon(Icons.poll_rounded, size: 16), text: 'Polls'),
              Tab(icon: Icon(Icons.home_rounded, size: 16), text: 'Hosteller'),
              Tab(icon: Icon(Icons.folder_rounded, size: 16), text: 'Materials'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _StudentNotifList(docs: sorted, typeFilter: null, profile: widget.profile),
                _StudentNotifList(docs: sorted, typeFilter: 'approved,rejected,submitted', profile: widget.profile),
                _StudentNotifList(docs: sorted, typeFilter: 'announcement,class_cancelled', profile: widget.profile),
                _StudentNotifList(docs: sorted, typeFilter: 'cr_announcement,poll', profile: widget.profile),
                _StudentNotifList(docs: sorted, typeFilter: 'hosteller_reminder', profile: widget.profile),
                _StudentNotifList(docs: sorted, typeFilter: 'study_material', profile: widget.profile),
              ],
            ),
          ),
        ]);
      },
    );
  }
}

class _StudentNotifList extends StatelessWidget {
  const _StudentNotifList({required this.docs, required this.typeFilter, required this.profile});
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  final String? typeFilter;
  final UserProfile profile;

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
      return _EmptyState(icon: Icons.notifications_none_rounded, label: 'No notifications here.');
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      itemBuilder: (context, i) {
        final data = filtered[i].data();
        final isRead = (data['read'] as bool?) ?? false;
        final type = (data['type'] as String?) ?? '';
        final isApproved = type.contains('approved');
        final isRejected = type.contains('rejected');
        final isCR = type.contains('cr_announcement') || type.contains('poll');
        final isHosteller = type.contains('hosteller_reminder');
        final isMaterial = type.contains('study_material');
        final nc = isApproved ? const Color(0xFF16A34A)
            : isRejected ? const Color(0xFFDC2626)
            : isCR ? const Color(0xFF00A896)
            : isHosteller ? const Color(0xFFD97706)
            : isMaterial ? const Color(0xFF00A896)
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
                isApproved ? Icons.check_circle_outline_rounded
                    : isRejected ? Icons.cancel_outlined
                    : isCR ? Icons.campaign_rounded
                    : isHosteller ? Icons.home_rounded
                    : isMaterial ? Icons.folder_rounded
                    : Icons.notifications_outlined,
                color: nc, size: 20),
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
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              _PinButton(
                itemId: filtered[i].id,
                title: (data['title'] as String?) ?? 'Notification',
                content: (data['message'] as String?) ?? '',
                timestamp: ts ?? DateTime.now(),
                type: PinnedItemType.notification,
                senderName: data['senderName'] as String?,
                fileName: data['fileName'] as String?,
                mimeType: data['mimeType'] as String?,
                fileData: data['fileData'] as String?,
              ),
              if (!isRead)
                Container(width: 8, height: 8,
                    decoration: BoxDecoration(color: nc, shape: BoxShape.circle)),
            ]),
            onTap: () {
              if (!isRead) StudentDashboard._svc.markNotificationRead(filtered[i].id);
            },
          ),
        );
      },
    );
  }
}

// ─── Resubmit Sheet ───────────────────────────────────────────────────────────
class _StudentResubmitSheet extends StatefulWidget {
  const _StudentResubmitSheet(
      {required this.profile, required this.request});
  final UserProfile profile;
  final ApprovalRequest request;

  static Future<void> show({
    required BuildContext context,
    required UserProfile profile,
    required ApprovalRequest request,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 16,
        ),
        child: _StudentResubmitSheet(profile: profile, request: request),
      ),
    );
  }

  @override
  State<_StudentResubmitSheet> createState() => _StudentResubmitSheetState();
}

class _StudentResubmitSheetState extends State<_StudentResubmitSheet> {
  final _commentCtrl = TextEditingController();
  final Map<String, SelectedRequestFile> _files = {};
  bool _submitting = false;

  List<String> get _required =>
      ApprovalService.requiredDocTypes[widget.request.type] ?? [];
  List<String> get _slots {
    final base = List<String>.from(_required);
    if (!base.contains('Others')) base.add('Others');
    return base;
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick(String docType) async {
    final file = await StudentDashboard._svc.pickSinglePdf(docType);
    if (!mounted || file == null) return;
    setState(() => _files[docType] = file);
  }

  Future<void> _submit() async {
    final missing = _required.where((d) => !_files.containsKey(d)).toList();
    if (missing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload: ${missing.first}')));
      return;
    }
    setState(() => _submitting = true);
    try {
      await StudentDashboard._svc.submitRequest(
        student: widget.profile,
        type: widget.request.type,
        details: <String, dynamic>{
          ...widget.request.details,
          'customReason': _commentCtrl.text.trim(),
          'parentVersion': widget.request.version,
        },
        files: _files.values.toList(),
        parentRequestId: widget.request.id,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resubmitted successfully.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Resubmit failed: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text('Resubmit ${widget.request.type.label}',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _commentCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Updated reason / comment',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: _slots
                    .map((docType) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              _files[docType] != null
                                  ? Icons.picture_as_pdf_rounded
                                  : Icons.upload_file_outlined,
                              color: _files[docType] != null
                                  ? const Color(0xFF16A34A)
                                  : null,
                            ),
                            title: Text(docType,
                                style: const TextStyle(fontSize: 13)),
                            subtitle: Text(
                                _files[docType]?.fileName ?? 'No file selected',
                                style: const TextStyle(fontSize: 11)),
                            trailing: OutlinedButton(
                              onPressed:
                                  _submitting ? null : () => _pick(docType),
                              child: const Text('Upload',
                                  style: TextStyle(fontSize: 12)),
                            ),
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: const Icon(Icons.send_rounded),
                label: Text(
                    _submitting ? 'Submitting…' : 'Submit Resubmission'),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Student Materials Tab ────────────────────────────────────────────────────
class _StudentMaterialsTab extends StatelessWidget {
  const _StudentMaterialsTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final classId = profile.classIds.isEmpty ? '' : profile.classIds.first;
    if (classId.isEmpty) {
      return const Center(child: Text('No class assigned.'));
    }
    final svc = MentorService();
    return StreamBuilder<List<StudyMaterial>>(
      stream: svc.streamMaterialsByClass(classId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data ?? [];
        // Group by courseCode
        final Map<String, List<StudyMaterial>> byCourse = {};
        for (final m in all) {
          byCourse.putIfAbsent(m.courseCode, () => []).add(m);
        }
        if (byCourse.isEmpty) {
          return _EmptyState(
              icon: Icons.folder_open_rounded,
              label: 'No study materials yet.');
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Study Materials',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            ...byCourse.entries.map((entry) => Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                  color: const Color(0xFF00A896)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10)),
                              child: const Icon(Icons.folder_rounded,
                                  color: Color(0xFF00A896), size: 20),
                            ),
                            const SizedBox(width: 10),
                            Text(entry.key,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ...entry.value.map((m) => FileViewerTile(
                          fileName: m.fileName,
                          fileSizeBytes: m.fileSize,
                          accentColor: const Color(0xFF00A896),
                          onFetchBase64: () async {
                            final bytes = await svc.downloadMaterial(m.id);
                            if (bytes == null) return null;
                            return base64Encode(bytes);
                          },
                        )),
                      ],
                    ),
                  ),
                )),
          ],
        );
      },
    );
  }
}

// ─── Student Assignments Tab ──────────────────────────────────────────────────
class _StudentAssignmentsTab extends StatelessWidget {
  const _StudentAssignmentsTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final classId = profile.classIds.isEmpty ? '' : profile.classIds.first;
    if (classId.isEmpty) {
      return const Center(child: Text('No class assigned.'));
    }
    final svc = MentorService();
    return StreamBuilder<List<Assignment>>(
      stream: svc.streamAssignmentsByClass(classId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return _EmptyState(
              icon: Icons.assignment_outlined,
              label: 'No assignments yet.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text('Assignments',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
              );
            }
            final a = list[i - 1];
            final overdue = a.deadline.isBefore(DateTime.now());
            final dueSoon = !overdue &&
                a.deadline.difference(DateTime.now()).inDays <= 3;
            final statusColor = overdue
                ? const Color(0xFFDC2626)
                : dueSoon
                    ? const Color(0xFFD97706)
                    : const Color(0xFF16A34A);
            final statusLabel =
                overdue ? 'Overdue' : dueSoon ? 'Due Soon' : 'Upcoming';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10)),
                          child: Icon(Icons.assignment_rounded,
                              color: statusColor, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15)),
                              Text(a.courseCode,
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: statusColor.withValues(alpha: 0.4)),
                          ),
                          child: Text(statusLabel,
                              style: TextStyle(
                                  fontSize: 10,
                                  color: statusColor,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(a.description,
                        style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.schedule_rounded,
                            size: 14, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          'Due: ${DateFormat('dd MMM yyyy, hh:mm a').format(a.deadline)}',
                          style: TextStyle(
                              fontSize: 12,
                              color: statusColor,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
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

// ─── Student Evaluations Tab ──────────────────────────────────────────────────
class _StudentEvaluationsTab extends StatelessWidget {
  const _StudentEvaluationsTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final classId = profile.classIds.isEmpty ? '' : profile.classIds.first;
    if (classId.isEmpty) {
      return const Center(child: Text('No class assigned.'));
    }
    final svc = MentorService();
    return StreamBuilder<List<Evaluation>>(
      stream: svc.streamEvaluationsByClass(classId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return _EmptyState(
              icon: Icons.quiz_outlined, label: 'No evaluations scheduled.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text('Evaluations',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
              );
            }
            final e = list[i - 1];
            final isPast = e.date.isBefore(DateTime.now());
            final typeColor = e.type == 'quiz'
                ? const Color(0xFF00A896)
                : e.type == 'lab'
                    ? const Color(0xFF00A896)
                    : const Color(0xFFD97706);
            final typeIcon = e.type == 'quiz'
                ? Icons.quiz_rounded
                : e.type == 'lab'
                    ? Icons.science_rounded
                    : Icons.rocket_launch_rounded;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10)),
                          child: Icon(typeIcon,
                              color: typeColor, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${e.type[0].toUpperCase()}${e.type.substring(1)}'
                                '${e.quizNumber != null ? ' — ${e.quizNumber}' : ''}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15),
                              ),
                              Text(e.courseCode,
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant)),
                            ],
                          ),
                        ),
                        if (isPast)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.grey.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text('Past',
                                style: TextStyle(
                                    fontSize: 10, color: Colors.grey)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _evalInfoRow(Icons.calendar_today_rounded,
                        DateFormat('dd MMM yyyy').format(e.date)),
                    _evalInfoRow(Icons.access_time_rounded,
                        '${e.fromTime} – ${e.toTime}'),
                    _evalInfoRow(Icons.location_on_rounded, e.venue),
                    if (e.syllabusText.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Syllabus',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12)),
                            const SizedBox(height: 4),
                            Text(e.syllabusText,
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                    if (e.syllabusFileName.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.attach_file_rounded,
                              size: 14, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(e.syllabusFileName,
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ],
                    // Downloadable evaluation materials
                    if (e.materials.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text('Materials',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                      const SizedBox(height: 6),
                      ...e.materials.map((m) => FileViewerTile(
                        fileName: m['fileName'] ?? 'file',
                        base64Data: m['base64Data'],
                        fileSizeBytes: int.tryParse(m['size'] ?? '0') ?? 0,
                        accentColor: const Color(0xFF00A896),
                      )),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _evalInfoRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            Icon(icon, size: 14, color: Colors.grey),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(fontSize: 12)),
          ],
        ),
      );
}

// ─── Student All Announcements Tab (segregated by source) ────────────────────
class _StudentAllAnnouncementsTab extends StatefulWidget {
  const _StudentAllAnnouncementsTab({required this.profile});
  final UserProfile profile;
  @override State<_StudentAllAnnouncementsTab> createState() => _StudentAllAnnouncementsTabState();
}

class _StudentAllAnnouncementsTabState extends State<_StudentAllAnnouncementsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      TabBar(
        controller: _tab,
        tabs: const [
          Tab(icon: Icon(Icons.school_rounded, size: 18), text: 'Faculty'),
          Tab(icon: Icon(Icons.badge_rounded, size: 18), text: 'CR Events'),
          Tab(icon: Icon(Icons.person_rounded, size: 18), text: 'Mentor'),
        ],
      ),
      Expanded(
        child: TabBarView(
          controller: _tab,
          children: [
            _StudentAnnouncementsTab(profile: widget.profile),
            _StudentCRAnnouncementsTab(profile: widget.profile),
            _StudentMentorMessagesTab(profile: widget.profile),
          ],
        ),
      ),
    ]);
  }
}

// ─── Student Mentor Messages Tab (read-only) ──────────────────────────────────
class _StudentMentorMessagesTab extends StatelessWidget {
  const _StudentMentorMessagesTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final classId = profile.classIds.isEmpty ? '' : profile.classIds.first;
    if (classId.isEmpty) return const Center(child: Text('No class assigned.'));

    // Stream all messages for this class (all courses)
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
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.chat_outlined, size: 56, color: Colors.grey.shade300),
              const SizedBox(height: 12),
              const Text('No mentor messages yet.', style: TextStyle(color: Colors.grey)),
            ]),
          );
        }
        // Sort newest first
        final sorted = [...docs]..sort((a, b) {
            final ta = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            final tb = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
            return tb.compareTo(ta);
          });
        // Group by courseCode
        final Map<String, List<Map<String, dynamic>>> byCourse = {};
        for (final d in sorted) {
          final code = (d.data()['courseCode'] as String?) ?? 'General';
          byCourse.putIfAbsent(code, () => []).add(d.data());
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Mentor Messages — $classId',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            ...byCourse.entries.map((entry) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00A896).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(entry.key,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF00A896))),
                ),
                ...entry.value.map((msg) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        CircleAvatar(radius: 14,
                            backgroundColor: const Color(0xFF00A896).withValues(alpha: 0.15),
                            child: Text(
                              ((msg['senderName'] as String?) ?? 'M')[0].toUpperCase(),
                              style: const TextStyle(fontSize: 12, color: Color(0xFF00A896), fontWeight: FontWeight.bold),
                            )),
                        const SizedBox(width: 8),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text((msg['senderName'] as String?) ?? 'Mentor',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          if (msg['createdAt'] != null)
                            Text(DateFormat('dd MMM, hh:mm a').format((msg['createdAt'] as Timestamp).toDate()),
                                style: const TextStyle(fontSize: 10, color: Colors.grey)),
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

// ─── Student Announcements Tab ────────────────────────────────────────────────
class _StudentAnnouncementsTab extends StatelessWidget {
  const _StudentAnnouncementsTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    // Show announcements for all classes the student belongs to
    final classIds = profile.classIds;
    if (classIds.isEmpty) {
      return const Center(child: Text('No class assigned.'));
    }
    // Stream for primary class (Firestore doesn't support OR queries on free plan)
    final primaryClass = classIds.first;
    return StreamBuilder<List<Announcement>>(
      stream: AnnouncementService().streamForClass(primaryClass),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Error: ${snap.error}'));
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.campaign_outlined,
                    size: 64,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.35)),
                const SizedBox(height: 12),
                Text('No announcements yet.',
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
          itemCount: list.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text('Announcements — $primaryClass',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
              );
            }
            final a = list[i - 1];
            final isCancelled = a.isCancelled;
            final priority = a.priority;
            final Color cardColor = isCancelled
                ? const Color(0xFFDC2626)
                : switch (priority) {
                    'urgent'    => const Color(0xFFDC2626),
                    'important' => const Color(0xFFD97706),
                    _           => const Color(0xFF00A896),
                  };
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: cardColor.withValues(alpha: 0.4), width: 1.5)),
              color: isCancelled ? const Color(0xFFDC2626).withValues(alpha: 0.05) : null,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: cardColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isCancelled ? Icons.cancel_rounded : Icons.campaign_rounded,
                            color: cardColor, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.title,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: isCancelled ? const Color(0xFFDC2626) : null)),
                              Text(
                                DateFormat('dd MMM yyyy, hh:mm a').format(a.createdAt),
                                style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context).colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        if (priority != 'normal')
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                                color: cardColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: cardColor.withValues(alpha: 0.4))),
                            child: Text(
                              isCancelled ? 'CANCELLED' : priority.toUpperCase(),
                              style: TextStyle(fontSize: 9, color: cardColor, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(a.description, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 6),
                    Text('Posted by: ${a.createdBy}',
                        style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant)),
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

// ─── Student CR Announcements Tab ────────────────────────────────────────────
class _StudentCRAnnouncementsTab extends StatefulWidget {
  const _StudentCRAnnouncementsTab({required this.profile});
  final UserProfile profile;
  @override State<_StudentCRAnnouncementsTab> createState() => _StudentCRAnnouncementsTabState();
}

class _StudentCRAnnouncementsTabState extends State<_StudentCRAnnouncementsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final _svc = CRService();

  @override
  void initState() { super.initState(); _tab = TabController(length: CRAnnouncementCategory.values.length, vsync: this); }
  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final classId = widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;
    return Column(children: [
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
            _CRAnnouncementListView(classId: classId, category: cat, svc: _svc,
                userEmail: widget.profile.email)
          ).toList(),
        ),
      ),
    ]);
  }
}

class _CRAnnouncementListView extends StatelessWidget {
  const _CRAnnouncementListView({
    required this.classId, required this.category,
    required this.svc, required this.userEmail,
  });
  final String classId;
  final CRAnnouncementCategory category;
  final CRService svc;
  final String userEmail;

  Color get _catColor => switch (category) {
        CRAnnouncementCategory.hackathon => const Color(0xFF00A896),
        CRAnnouncementCategory.cultural  => const Color(0xFFD97706),
        CRAnnouncementCategory.techTalk  => const Color(0xFF00A896),
        CRAnnouncementCategory.classAnnouncement => const Color(0xFF16A34A),
        CRAnnouncementCategory.poll => const Color(0xFF5CB85C),
      };

  IconData get _catIcon => switch (category) {
        CRAnnouncementCategory.hackathon => Icons.code_rounded,
        CRAnnouncementCategory.cultural  => Icons.celebration_rounded,
        CRAnnouncementCategory.techTalk  => Icons.mic_rounded,
        CRAnnouncementCategory.classAnnouncement => Icons.announcement_rounded,
        CRAnnouncementCategory.poll => Icons.poll_rounded,
      };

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
            Icon(_catIcon, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('No ${category.label} yet.', style: const TextStyle(color: Colors.grey)),
          ]),
        );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (context, i) {
            final a = list[i];
            return _StudentCRAnnouncementCard(
              ann: a, svc: svc, catColor: _catColor, catIcon: _catIcon,
              userEmail: userEmail,
            );
          },
        );
      },
    );
  }
}

class _StudentCRAnnouncementCard extends StatelessWidget {
  const _StudentCRAnnouncementCard({
    required this.ann, required this.svc,
    required this.catColor, required this.catIcon, required this.userEmail,
  });
  final CRAnnouncement ann;
  final CRService svc;
  final Color catColor;
  final IconData catIcon;
  final String userEmail;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: ann.isPinned ? 3 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: ann.isPinned ? const BorderSide(color: Color(0xFFD97706), width: 2) : BorderSide.none,
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: catColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Icon(catIcon, color: catColor, size: 20)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ann.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text(DateFormat('dd MMM yyyy, hh:mm a').format(ann.createdAt),
                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ])),
          // Pin button for students
          _PinButton(
            itemId: ann.id,
            title: ann.title,
            content: ann.body,
            timestamp: ann.createdAt,
            type: PinnedItemType.announcement,
          ),
        ]),
        if (ann.isPinned) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: const Color(0xFFD97706), borderRadius: BorderRadius.circular(10)),
            child: const Text('PINNED', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
          ),
        ],
        const SizedBox(height: 10),
        Text(ann.body, style: const TextStyle(fontSize: 13)),
        // Poll voting for students
        if (ann.category == CRAnnouncementCategory.poll && ann.pollOptions.isNotEmpty) ...[
          const SizedBox(height: 12),
          _StudentPollDisplay(ann: ann, svc: svc, userEmail: userEmail),
        ],
        if (ann.attachments.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('Attachments', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 6),
          ...ann.attachments.map((att) => FileViewerTile(
            fileName: att.fileName,
            mimeType: att.mimeType,
            fileSizeBytes: att.sizeBytes,
            base64Data: att.base64Data,
            accentColor: catColor,
          )),
        ],
        const SizedBox(height: 6),
        Text('Posted by: ${ann.postedBy}',
            style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
    );
  }
}

/// Poll widget for students - allows voting and shows results after voting
class _StudentPollDisplay extends StatefulWidget {
  const _StudentPollDisplay({required this.ann, required this.svc, required this.userEmail});
  final CRAnnouncement ann;
  final CRService svc;
  final String userEmail;

  @override
  State<_StudentPollDisplay> createState() => _StudentPollDisplayState();
}

class _StudentPollDisplayState extends State<_StudentPollDisplay> {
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
    if (mounted) setState(() { _userVote = vote; _selectedOptionId = vote; });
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
      if (mounted) setState(() { _userVote = _selectedOptionId; _voting = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _voting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Use a stream to get live poll options
    return StreamBuilder<List<CRAnnouncement>>(
      stream: widget.svc.streamAnnouncementsByCategory(
          widget.ann.classId, CRAnnouncementCategory.poll),
      builder: (context, snap) {
        // Find the current announcement in the stream for live vote counts
        final liveAnn = snap.data?.firstWhere((a) => a.id == widget.ann.id,
            orElse: () => widget.ann) ?? widget.ann;
        final options = liveAnn.pollOptions;
        final totalVotes = options.fold(0, (s, o) => s + o.votes);
        final hasVoted = _userVote != null;

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF5CB85C).withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF5CB85C).withValues(alpha: 0.2)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.poll_rounded, size: 16, color: Color(0xFF5CB85C)),
              const SizedBox(width: 6),
              Text(hasVoted ? 'Poll Results' : 'Cast Your Vote',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Color(0xFF5CB85C))),
              const Spacer(),
              Text('$totalVotes vote${totalVotes != 1 ? 's' : ''}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ]),
            const SizedBox(height: 10),
            ...options.map((option) {
              final isSelected = _selectedOptionId == option.id;
              final isUserVote = _userVote == option.id;
              final pct = totalVotes > 0 ? option.votes / totalVotes : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: hasVoted ? null : () => setState(() => _selectedOptionId = option.id),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF5CB85C).withValues(alpha: 0.08) : Colors.transparent,
                      border: Border.all(
                        color: isUserVote ? const Color(0xFF16A34A)
                            : isSelected ? const Color(0xFF5CB85C) : Colors.grey.shade300,
                        width: isSelected || isUserVote ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(isUserVote ? Icons.check_circle : Icons.radio_button_unchecked,
                            size: 16,
                            color: isUserVote ? const Color(0xFF16A34A)
                                : isSelected ? const Color(0xFF5CB85C) : Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(child: Text(option.text,
                            style: TextStyle(fontSize: 13,
                                fontWeight: isUserVote ? FontWeight.w600 : FontWeight.normal))),
                        if (hasVoted)
                          Text('${option.votes}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                      ]),
                      if (hasVoted && totalVotes > 0) ...[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 4,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation(
                                isUserVote ? const Color(0xFF16A34A) : const Color(0xFF5CB85C)),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text('${(pct * 100).toStringAsFixed(1)}%',
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                      ],
                    ]),
                  ),
                ),
              );
            }),
            if (!hasVoted) ...[
              const SizedBox(height: 8),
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
                    backgroundColor: const Color(0xFF5CB85C),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ]),
        );
      },
    );
  }
}

/// Reusable pin/unpin button that works for any pinnable item
class _PinButton extends StatefulWidget {
  const _PinButton({
    required this.itemId,
    required this.title,
    required this.content,
    required this.timestamp,
    required this.type,
    this.senderName,
    this.fileName,
    this.mimeType,
    this.fileData,
  });
  final String itemId;
  final String title;
  final String content;
  final DateTime timestamp;
  final PinnedItemType type;
  final String? senderName;
  final String? fileName;
  final String? mimeType;
  final String? fileData;

  @override
  State<_PinButton> createState() => _PinButtonState();
}

class _PinButtonState extends State<_PinButton> {
  final _pinnedSvc = PinnedService();
  bool? _isPinned;

  @override
  void initState() {
    super.initState();
    _checkPinned();
  }

  Future<void> _checkPinned() async {
    final pinned = await _pinnedSvc.isItemPinned(widget.itemId);
    if (mounted) setState(() => _isPinned = pinned);
  }

  Future<void> _toggle() async {
    if (_isPinned == null) return;
    try {
      if (_isPinned!) {
        await _pinnedSvc.unpinItem(widget.itemId);
      } else {
        await _pinnedSvc.pinItem(PinnedItem(
          id: widget.itemId,
          userId: '',
          type: widget.type,
          title: widget.title,
          content: widget.content,
          timestamp: widget.timestamp,
          senderName: widget.senderName,
          fileName: widget.fileName,
          mimeType: widget.mimeType,
          fileData: widget.fileData,
        ));
      }
      if (mounted) setState(() => _isPinned = !_isPinned!);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isPinned == null) return const SizedBox(width: 32);
    return IconButton(
      icon: Icon(
        _isPinned! ? Icons.push_pin : Icons.push_pin_outlined,
        size: 18,
        color: _isPinned! ? const Color(0xFFD97706) : Colors.grey,
      ),
      onPressed: _toggle,
      tooltip: _isPinned! ? 'Unpin' : 'Pin',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
    );
  }
}

// ─── Student Raise Request Tab ────────────────────────────────────────────────
class _StudentRaiseRequestTab extends StatefulWidget {
  const _StudentRaiseRequestTab({required this.profile});
  final UserProfile profile;
  @override State<_StudentRaiseRequestTab> createState() => _StudentRaiseRequestTabState();
}

class _StudentRaiseRequestTabState extends State<_StudentRaiseRequestTab> {
  final _svc = CRService();
  final _titleCtrl = TextEditingController();
  final _descCtrl  = TextEditingController();
  bool _submitting = false;

  @override void dispose() { _titleCtrl.dispose(); _descCtrl.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty || _descCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill all fields.')));
      return;
    }
    final classId = widget.profile.classIds.isEmpty ? '' : widget.profile.classIds.first;
    if (classId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No class assigned.')));
      return;
    }
    setState(() => _submitting = true);
    try {
      await _svc.submitStudentRequest(
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        classId: classId,
        studentName: widget.profile.name,
      );
      if (!mounted) return;
      _titleCtrl.clear(); _descCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Request submitted. Your CR has been notified.'),
          backgroundColor: Color(0xFF16A34A)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _submitting = false); }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFD97706).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.report_problem_rounded, color: Color(0xFFD97706))),
              const SizedBox(width: 12),
              Text('Raise an Issue', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 6),
            Text('Your CR will review and either resolve it or forward it to the Faculty Advisor.',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 18),
            TextField(controller: _titleCtrl,
                decoration: InputDecoration(labelText: 'Issue Title *',
                    prefixIcon: const Icon(Icons.title_rounded),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
            const SizedBox(height: 12),
            TextField(controller: _descCtrl, maxLines: 5,
                decoration: InputDecoration(labelText: 'Description *', alignLabelWithHint: true,
                    prefixIcon: const Icon(Icons.description_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label: Text(_submitting ? 'Submitting…' : 'Submit Request'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD97706),
                  padding: const EdgeInsets.symmetric(vertical: 14)),
            )),
          ])),
        ),
      ]),
    );
  }
}

// ─── Student My Requests Tab ──────────────────────────────────────────────────
class _StudentMyRequestsTab extends StatelessWidget {
  const _StudentMyRequestsTab({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final svc = CRService();
    return StreamBuilder<List<StudentRequest>>(
      stream: svc.streamMyRequests(profile.email),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.inbox_rounded, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            const Text('No requests raised yet.', style: TextStyle(color: Colors.grey)),
          ]),
        );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(padding: const EdgeInsets.only(bottom: 14),
                child: Text('My Requests', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)));
            }
            final req = list[i - 1];
            final statusColor = switch (req.status) {
              StudentRequestStatus.open => const Color(0xFFD97706),
              StudentRequestStatus.resolvedByCR => const Color(0xFF16A34A),
              StudentRequestStatus.forwardedToFA => const Color(0xFF00A896),
              StudentRequestStatus.closedByFA => Colors.grey,
            };
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(req.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusColor.withValues(alpha: 0.4))),
                    child: Text(req.status.label, style: TextStyle(fontSize: 10, color: statusColor, fontWeight: FontWeight.w600))),
                ]),
                const SizedBox(height: 6),
                Text(req.description, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 6),
                Text(DateFormat('dd MMM yyyy').format(req.createdAt),
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
                if (req.crComment.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
                    child: Text('CR: ${req.crComment}', style: const TextStyle(fontSize: 12))),
                ],
                if (req.faComment.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFF00A896).withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
                    child: Text('FA: ${req.faComment}', style: const TextStyle(fontSize: 12))),
                ],
              ])),
            );
          },
        );
      },
    );
  }
}

// ─── Student Tasks / Checklist Tab ───────────────────────────────────────────
class _StudentTasksTab extends StatefulWidget {
  const _StudentTasksTab({required this.profile});
  final UserProfile profile;
  @override State<_StudentTasksTab> createState() => _StudentTasksTabState();
}

class _StudentTasksTabState extends State<_StudentTasksTab> {
  final List<_Task> _tasks = [];
  bool _showForm = false;
  final _titleCtrl = TextEditingController();
  final _noteCtrl  = TextEditingController();
  DateTime? _dueDate;
  String _priority = 'medium'; // low / medium / high

  static const _priorities = ['low', 'medium', 'high'];

  @override void dispose() { _titleCtrl.dispose(); _noteCtrl.dispose(); super.dispose(); }

  Color _priorityColor(String p) => switch (p) {
        'high'   => const Color(0xFFDC2626),
        'medium' => const Color(0xFFD97706),
        _        => const Color(0xFF16A34A),
      };

  IconData _priorityIcon(String p) => switch (p) {
        'high'   => Icons.priority_high_rounded,
        'medium' => Icons.remove_rounded,
        _        => Icons.arrow_downward_rounded,
      };

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _dueDate = picked);
  }

  void _addTask() {
    if (_titleCtrl.text.trim().isEmpty) return;
    setState(() {
      _tasks.insert(0, _Task(
        title: _titleCtrl.text.trim(),
        note: _noteCtrl.text.trim(),
        dueDate: _dueDate,
        priority: _priority,
      ));
      _titleCtrl.clear(); _noteCtrl.clear();
      _dueDate = null; _priority = 'medium';
      _showForm = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pending   = _tasks.where((t) => !t.done).toList();
    final completed = _tasks.where((t) => t.done).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => setState(() => _showForm = !_showForm),
        icon: Icon(_showForm ? Icons.close_rounded : Icons.add_rounded),
        label: Text(_showForm ? 'Cancel' : 'Add Task'),
        backgroundColor: const Color(0xFF00A896),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Stats row
          Row(children: [
            _TaskStat(label: 'Pending', count: pending.length, color: const Color(0xFFD97706)),
            const SizedBox(width: 10),
            _TaskStat(label: 'Done', count: completed.length, color: const Color(0xFF16A34A)),
            const SizedBox(width: 10),
            _TaskStat(label: 'Total', count: _tasks.length, color: const Color(0xFF00A896)),
          ]),
          const SizedBox(height: 16),

          // Add task form
          if (_showForm) ...[
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('New Task', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 12),
                TextField(controller: _titleCtrl,
                    decoration: InputDecoration(labelText: 'Task title *',
                        prefixIcon: const Icon(Icons.task_alt_rounded),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 10),
                TextField(controller: _noteCtrl, maxLines: 2,
                    decoration: InputDecoration(labelText: 'Notes (optional)',
                        prefixIcon: const Icon(Icons.notes_rounded),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
                const SizedBox(height: 10),
                // Due date
                InkWell(onTap: _pickDue, borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(labelText: 'Due Date (optional)',
                        prefixIcon: const Icon(Icons.calendar_today_rounded),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                    child: Text(_dueDate == null ? 'Pick a date'
                        : DateFormat('EEEE, dd MMM yyyy').format(_dueDate!),
                        style: Theme.of(context).textTheme.bodyMedium),
                  )),
                const SizedBox(height: 10),
                // Priority
                Row(children: [
                  const Text('Priority:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(width: 10),
                  ..._priorities.map((p) {
                    final sel = _priority == p;
                    final c = _priorityColor(p);
                    return Padding(padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${p[0].toUpperCase()}${p.substring(1)}',
                            style: TextStyle(fontSize: 12, color: sel ? Colors.white : c,
                                fontWeight: FontWeight.w600)),
                        selected: sel,
                        selectedColor: c,
                        backgroundColor: c.withValues(alpha: 0.1),
                        side: BorderSide(color: c.withValues(alpha: 0.4)),
                        onSelected: (_) => setState(() => _priority = p),
                      ));
                  }),
                ]),
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: _addTask,
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Add to Checklist'),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00A896),
                      padding: const EdgeInsets.symmetric(vertical: 14)),
                )),
              ])),
            ),
            const SizedBox(height: 16),
          ],

          // Pending tasks
          if (pending.isNotEmpty) ...[
            Text('Pending (${pending.length})',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFFD97706))),
            const SizedBox(height: 8),
            ...pending.map((t) => _TaskCard(
              task: t,
              priorityColor: _priorityColor(t.priority),
              priorityIcon: _priorityIcon(t.priority),
              onToggle: () => setState(() => t.done = !t.done),
              onDelete: () => setState(() => _tasks.remove(t)),
            )),
            const SizedBox(height: 16),
          ],

          // Completed tasks
          if (completed.isNotEmpty) ...[
            Text('Completed (${completed.length})',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF16A34A))),
            const SizedBox(height: 8),
            ...completed.map((t) => _TaskCard(
              task: t,
              priorityColor: _priorityColor(t.priority),
              priorityIcon: _priorityIcon(t.priority),
              onToggle: () => setState(() => t.done = !t.done),
              onDelete: () => setState(() => _tasks.remove(t)),
            )),
          ],

          if (_tasks.isEmpty && !_showForm)
            Center(child: Padding(padding: const EdgeInsets.only(top: 60),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.checklist_rounded, size: 72, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                const Text('No tasks yet.', style: TextStyle(fontSize: 16, color: Colors.grey)),
                const SizedBox(height: 6),
                const Text('Tap + Add Task to create your personal checklist.',
                    style: TextStyle(fontSize: 12, color: Colors.grey), textAlign: TextAlign.center),
              ]),
            )),
        ]),
      ),
    );
  }
}

class _Task {
  _Task({required this.title, required this.note, required this.dueDate, required this.priority});
  final String title;
  final String note;
  final DateTime? dueDate;
  final String priority;
  bool done = false;
}

class _TaskStat extends StatelessWidget {
  const _TaskStat({required this.label, required this.count, required this.color});
  final String label; final int count; final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3))),
      child: Column(children: [
        Text('$count', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500)),
      ]),
    ));
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.priorityColor, required this.priorityIcon,
      required this.onToggle, required this.onDelete});
  final _Task task;
  final Color priorityColor;
  final IconData priorityIcon;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final overdue = task.dueDate != null && task.dueDate!.isBefore(DateTime.now()) && !task.done;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      color: task.done ? Colors.grey.shade50 : null,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: GestureDetector(
          onTap: onToggle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 28, height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: task.done ? const Color(0xFF16A34A) : Colors.transparent,
              border: Border.all(
                  color: task.done ? const Color(0xFF16A34A) : Colors.grey.shade400, width: 2),
            ),
            child: task.done ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
          ),
        ),
        title: Text(task.title,
            style: TextStyle(
                fontWeight: FontWeight.w600, fontSize: 14,
                decoration: task.done ? TextDecoration.lineThrough : null,
                color: task.done ? Colors.grey : null)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (task.note.isNotEmpty)
            Text(task.note, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          if (task.dueDate != null)
            Row(children: [
              Icon(Icons.calendar_today_rounded, size: 11,
                  color: overdue ? const Color(0xFFDC2626) : Colors.grey),
              const SizedBox(width: 4),
              Text(DateFormat('dd MMM yyyy').format(task.dueDate!),
                  style: TextStyle(fontSize: 11,
                      color: overdue ? const Color(0xFFDC2626) : Colors.grey,
                      fontWeight: overdue ? FontWeight.w600 : FontWeight.normal)),
              if (overdue) ...[
                const SizedBox(width: 4),
                const Text('Overdue', style: TextStyle(fontSize: 10, color: Color(0xFFDC2626), fontWeight: FontWeight.bold)),
              ],
            ]),
        ]),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: priorityColor.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(priorityIcon, size: 14, color: priorityColor)),
          const SizedBox(width: 4),
          IconButton(icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.grey),
              onPressed: onDelete, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
        ]),
      ),
    );
  }
}

// ─── Shared widgets & helpers ─────────────────────────────────────────────────
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final RequestStatus status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(status), size: 12, color: color),
          const SizedBox(width: 4),
          Text(status.label,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF00A896), Color(0xFF00A896)],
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
              profile.name.isNotEmpty ? profile.name[0].toUpperCase() : 'S',
              style: const TextStyle(
                  fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Welcome back,',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
                Text(profile.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                if (profile.classIds.isNotEmpty)
                  Text(profile.classIds.join(', '),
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

class _ProfileSummaryCard extends StatelessWidget {
  const _ProfileSummaryCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF00A896);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.15)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: accent.withValues(alpha: 0.12),
              child: Text(
                profile.name.isNotEmpty ? profile.name[0].toUpperCase() : 'S',
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: accent),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(profile.name,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              if (profile.admissionNo != null && profile.admissionNo!.isNotEmpty)
                Text(profile.admissionNo!,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              Text(profile.email,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  overflow: TextOverflow.ellipsis),
            ])),
          ]),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),
          _infoRow(context, Icons.class_rounded, 'Class',
              profile.classIds.isEmpty ? '—' : profile.classIds.join(', ')),
          if (profile.section != null && profile.section!.isNotEmpty)
            _infoRow(context, Icons.group_rounded, 'Section', profile.section!),
          if (profile.phoneNumber != null && profile.phoneNumber!.isNotEmpty)
            _infoRow(context, Icons.phone_rounded, 'Phone', profile.phoneNumber!),
          _infoRow(context, Icons.badge_rounded, 'Role',
              profile.roles.map((r) => r[0].toUpperCase() + r.substring(1)).join(', ')),
        ]),
      ),
    );
  }

  Widget _infoRow(BuildContext context, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(icon, size: 16, color: const Color(0xFF00A896)),
        const SizedBox(width: 8),
        Text('$label: ',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        Expanded(
          child: Text(value,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              overflow: TextOverflow.ellipsis),
        ),
      ]),
    );
  }
}

class _QuickActionsGrid extends StatelessWidget {
  const _QuickActionsGrid({required this.onNavigate});
  final void Function(int) onNavigate;

  @override
  Widget build(BuildContext context) {
    // Page indices in StudentDashboard pages list:
    // 0=Dashboard, 1=New Request, 2=Current, 3=History,
    // 4=Class Chat, 5=Pinned, 6=Notifications, 7=Announcements
    const actions = [
      (icon: Icons.note_add_rounded,         title: 'New Request',   subtitle: 'Submit forms',     color: Color(0xFF00A896), index: 1),
      (icon: Icons.hourglass_bottom_rounded, title: 'Current',       subtitle: 'Track submitted',  color: Color(0xFFD97706), index: 2),
      (icon: Icons.notifications_rounded,    title: 'Notifications', subtitle: 'Status updates',   color: Color(0xFF00A896), index: 6),
      (icon: Icons.campaign_rounded,         title: 'Announcements', subtitle: 'CR & Faculty',     color: Color(0xFF00A896), index: 7),
    ];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      childAspectRatio: 1.15,
      children: [
        for (final a in actions)
          _ActionCard(
            icon: a.icon,
            title: a.title,
            subtitle: a.subtitle,
            color: a.color,
            onTap: () => onNavigate(a.index),
          ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: color.withValues(alpha: 0.08),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
                child: Icon(icon, size: 26, color: color),
              ),
              const SizedBox(height: 10),
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13, color: color),
                  textAlign: TextAlign.center),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: TextStyle(
                      fontSize: 11, color: color.withValues(alpha: 0.7)),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField(
      {required this.label, required this.value, required this.onTap});
  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(
          value == null ? 'Select' : DateFormat('dd MMM yyyy').format(value!),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded,
                    color: Theme.of(context).colorScheme.error),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(message,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 64,
              color: Theme.of(context)
                  .colorScheme
                  .onSurfaceVariant
                  .withValues(alpha: 0.35)),
          const SizedBox(height: 12),
          Text(label,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.6))),
        ],
      ),
    );
  }
}

Widget _sectionLabel(BuildContext context, String text) => Text(
      text,
      style: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.3),
    );

Widget _infoRow(BuildContext context, String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

Widget _outlineField(TextEditingController ctrl, String label, IconData icon,
    {TextInputType? type}) =>
    TextField(
      controller: ctrl,
      keyboardType: type,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

Widget _card(BuildContext context,
    {required String title, required Widget child}) =>
    Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionLabel(context, title),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
