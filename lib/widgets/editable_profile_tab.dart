import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/profile_service.dart';
import '../services/auth_service.dart';
import '../services/hosteller_notification_service.dart';
import 'package:file_picker/file_picker.dart';

/// Reusable editable profile tab for Student, Mentor, FA, Admin, CR.
/// Pass [accentColor] to match each role's theme.
class EditableProfileTab extends StatefulWidget {
  const EditableProfileTab({
    super.key,
    required this.profile,
    this.accentColor = const Color(0xFF00A896),
    this.showAdmissionNo = false,
    this.showDepartment = false,
  });

  final UserProfile profile;
  final Color accentColor;
  final bool showAdmissionNo;
  final bool showDepartment;

  @override
  State<EditableProfileTab> createState() => _EditableProfileTabState();
}

class _EditableProfileTabState extends State<EditableProfileTab> {
  final _svc = ProfileService();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _deptCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _admissionCtrl;
  // Password change
  final _newPassCtrl    = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  bool _showPassSection = false;
  bool _changingPass    = false;
  bool _obscureNew      = true;
  bool _obscureConfirm  = true;
  bool _saving = false;
  bool _loading = true;
  Map<String, dynamic>? _row;
  String? _accommodationType;
  String? _profilePictureUrl;
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.profile.name);
    _phoneCtrl = TextEditingController(text: widget.profile.phoneNumber ?? '');
    _deptCtrl = TextEditingController();
    _bioCtrl = TextEditingController();
    _admissionCtrl = TextEditingController(text: widget.profile.admissionNo ?? '');
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await _svc.fetchProfile(widget.profile.email);
    if (!mounted) return;
    setState(() {
      _row = data;
      _loading = false;
      if (data != null) {
        _nameCtrl.text = data['name']?.toString() ?? widget.profile.name;
        _phoneCtrl.text = data['phoneNumber']?.toString() ?? '';
        _deptCtrl.text = data['department']?.toString() ?? '';
        _bioCtrl.text = data['bio']?.toString() ?? '';
        _accommodationType = data['accommodationType']?.toString();
        _profilePictureUrl = data['profilePictureUrl']?.toString();
        _notificationsEnabled = data['notificationsEnabled'] as bool? ?? true;
        if (widget.showAdmissionNo) {
          final adm = data['admissionNo']?.toString() ?? '';
          if (adm.isNotEmpty) _admissionCtrl.text = adm;
        }
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _deptCtrl.dispose();
    _bioCtrl.dispose();
    _admissionCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      _snack('Name cannot be empty.');
      return;
    }
    if (widget.showAdmissionNo && _admissionCtrl.text.trim().isEmpty) {
      _snack('Admission number is mandatory.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _svc.updateProfile(
        name: _nameCtrl.text,
        phoneNumber: _phoneCtrl.text,
        department: widget.showDepartment ? _deptCtrl.text : null,
        bio: _bioCtrl.text,
        admissionNo: widget.showAdmissionNo ? _admissionCtrl.text : null,
        accommodationType: widget.profile.isStudent ? _accommodationType : null,
        profilePictureUrl: _profilePictureUrl,
        notificationsEnabled: _notificationsEnabled,
      );
      
      // Initialize hosteller notifications if student
      if (widget.profile.isStudent) {
        HostellerNotificationService.instance.updateAccommodationType(_accommodationType);
      }
      
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      _snack('Profile updated successfully.');
    } catch (e) {
      if (!mounted) return;
      _snack('Update failed: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));

  Future<void> _pickProfilePicture() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      
      if (result == null || result.files.isEmpty || !mounted) return;
      
      final file = result.files.first;
      if (file.bytes == null) return;
      
      // Convert to base64 and store
      final base64String = 'data:image/${file.extension?.substring(1) ?? 'jpg'};base64,${base64Encode(file.bytes!)}';
      
      setState(() {
        _profilePictureUrl = base64String;
      });
      
      _snack('Profile picture updated! Tap Save to apply changes.');
    } catch (e) {
      _snack('Failed to pick image: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor;
    final cs = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // ── Avatar banner ─────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [accent, accent.withValues(alpha: 0.7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _pickProfilePicture,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        backgroundImage: _profilePictureUrl != null && _profilePictureUrl!.isNotEmpty
                            ? NetworkImage(_profilePictureUrl!) as ImageProvider
                            : null,
                        child: _profilePictureUrl == null || _profilePictureUrl!.isEmpty
                            ? Text(
                                widget.profile.name.isNotEmpty
                                    ? widget.profile.name[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                    fontSize: 30,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold),
                              )
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _loading ? widget.profile.name : (_nameCtrl.text.isNotEmpty ? _nameCtrl.text : widget.profile.name),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.profile.email,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    widget.profile.primaryRole.toUpperCase(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Editable fields ───────────────────────────────────────────
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel(context, 'Edit Profile'),
                  const SizedBox(height: 16),
                  _field(_nameCtrl, 'Full Name', Icons.person_outline_rounded),
                  const SizedBox(height: 12),
                  _field(_phoneCtrl, 'Phone Number', Icons.phone_outlined,
                      type: TextInputType.phone),
                  if (widget.showDepartment) ...[
                    const SizedBox(height: 12),
                    _field(_deptCtrl, 'Department',
                        Icons.business_center_outlined),
                  ],
                  if (widget.showAdmissionNo) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _admissionCtrl,
                      decoration: InputDecoration(
                        labelText: 'Admission Number *',
                        prefixIcon: const Icon(Icons.badge_outlined),
                        helperText: 'e.g. BL.EN.U4AIE23007',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _bioCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Bio (optional)',
                      prefixIcon: const Icon(Icons.info_outline_rounded),
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  if (widget.profile.isStudent) ...[
                    const SizedBox(height: 16),
                    _accommodationTypeSection(),
                  ],
                  const SizedBox(height: 16),
                  _notificationSettingsSection(),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_rounded),
                      label: Text(_saving ? 'Saving…' : 'Save Profile'),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        padding:
                            const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Change Password ───────────────────────────────────────────
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.lock_outline_rounded, color: accent)),
                  const SizedBox(width: 12),
                  _sectionLabel(context, 'Change Password'),
                  const Spacer(),
                  IconButton(
                    icon: Icon(_showPassSection ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded),
                    onPressed: () => setState(() => _showPassSection = !_showPassSection),
                    padding: EdgeInsets.zero, constraints: const BoxConstraints(),
                  ),
                ]),
                if (_showPassSection) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: _newPassCtrl,
                    obscureText: _obscureNew,
                    decoration: InputDecoration(
                      labelText: 'New Password',
                      prefixIcon: const Icon(Icons.lock_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureNew ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscureNew = !_obscureNew),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmPassCtrl,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      labelText: 'Confirm New Password',
                      prefixIcon: const Icon(Icons.lock_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _changingPass ? null : () async {
                        final np = _newPassCtrl.text;
                        final cp = _confirmPassCtrl.text;
                        if (np.length < 6) { _snack('Password must be at least 6 characters.'); return; }
                        if (np != cp) { _snack('Passwords do not match.'); return; }
                        setState(() => _changingPass = true);
                        try {
                          await _svc.changePassword(np);
                          if (!mounted) return;
                          _newPassCtrl.clear(); _confirmPassCtrl.clear();
                          setState(() { _showPassSection = false; _changingPass = false; });
                          _snack('Password changed successfully.');
                        } catch (e) {
                          if (!mounted) return;
                          setState(() => _changingPass = false);
                          _snack('Failed: $e');
                        }
                      },
                      icon: _changingPass
                          ? const SizedBox(width: 18, height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.lock_reset_rounded),
                      label: Text(_changingPass ? 'Updating…' : 'Update Password'),
                      style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                    ),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 16),

          // ── Read-only info ────────────────────────────────────────────
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel(context, 'Account Details'),
                  const SizedBox(height: 14),
                  if (_loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_row == null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: cs.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Could not load profile. Contact admin.',
                              style: TextStyle(color: cs.error, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _infoRow(context, 'Email',
                        _row!['email']?.toString() ?? widget.profile.email),
                    _infoRow(context, 'Role',
                        widget.profile.primaryRole.toUpperCase()),
                    if (widget.profile.classIds.isNotEmpty)
                      _infoRow(context, 'Classes',
                          widget.profile.classIds.join(', ')),
                    if (widget.profile.section != null)
                      _infoRow(
                          context, 'Section', widget.profile.section!),
                    if (widget.showAdmissionNo &&
                        _row!['admissionNo'] != null)
                      _infoRow(context, 'Admission No',
                          _row!['admissionNo'].toString()),
                    if (_row!['department'] != null &&
                        (_row!['department'] as String).isNotEmpty)
                      _infoRow(context, 'Department',
                          _row!['department'].toString()),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notificationSettingsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: widget.accentColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_outlined,
                color: widget.accentColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'App Notifications',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: widget.accentColor,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('Enable Notifications'),
            subtitle: const Text('Receive push notifications and alerts'),
            value: _notificationsEnabled,
            onChanged: (value) => setState(() => _notificationsEnabled = value),
            contentPadding: EdgeInsets.zero,
            dense: true,
            activeColor: widget.accentColor,
          ),
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: Colors.blue,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Toggle to enable or disable app notifications',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blue.shade700,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _accommodationTypeSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: widget.accentColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.home_work_outlined,
                color: widget.accentColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Accommodation Type',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: widget.accentColor,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('Day Scholar'),
                  value: 'dayscholar',
                  groupValue: _accommodationType,
                  onChanged: (value) => setState(() => _accommodationType = value),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('Hosteller'),
                  value: 'hosteller',
                  groupValue: _accommodationType,
                  onChanged: (value) => setState(() => _accommodationType = value),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
            ],
          ),
          if (_accommodationType == 'hosteller')
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    color: Colors.orange,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'You\'ll receive funny notifications between 8-9:30 PM for attendance!',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.orange.shade700,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon,
      {TextInputType? type}) =>
      TextField(
        controller: ctrl,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border:
              OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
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
                    color:
                        Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
