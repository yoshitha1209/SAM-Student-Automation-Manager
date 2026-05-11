import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../models/admin_user_type.dart';
import '../../services/admin_backend_service.dart';
import '../../services/excel_template_service.dart';
import '../../services/validators.dart';

/// Single + bulk Excel flows with dynamic fields per user type.
class AdminAddUsersScreen extends StatefulWidget {
  const AdminAddUsersScreen({super.key});

  @override
  State<AdminAddUsersScreen> createState() => _AdminAddUsersScreenState();
}

class _AdminAddUsersScreenState extends State<AdminAddUsersScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _admin = AdminBackendService();
  final _singleFormKey = GlobalKey<FormState>();

  /// false = single user, true = multiple (Excel)
  bool _bulkMode = false;

  AdminUserType _userType = AdminUserType.student;
  bool _mentorAlsoFa = false;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _sectionCtrl = TextEditingController();
  final _adminPasswordCtrl = TextEditingController();
  final _studentClassCtrl = TextEditingController();
  final _mentorClassIdsCtrl = TextEditingController();
  final _faClassIdsCtrl = TextEditingController();
  final _mentorIdCtrl = TextEditingController();
  final _facultyIdCtrl = TextEditingController();

  bool _submitting = false;
  bool _bulkWorking = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _sectionCtrl.dispose();
    _adminPasswordCtrl.dispose();
    _studentClassCtrl.dispose();
    _mentorClassIdsCtrl.dispose();
    _faClassIdsCtrl.dispose();
    _mentorIdCtrl.dispose();
    _facultyIdCtrl.dispose();
    super.dispose();
  }

  List<String> _splitIds(String raw) {
    return raw
        .split(',')
        .map((e) => e.trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Future<void> _submitSingle() async {
    if (!_singleFormKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final email = _emailCtrl.text.trim();
      switch (_userType) {
        case AdminUserType.student:
          await _admin.createUser(
            name: _nameCtrl.text.trim(),
            email: email,
            password: _passwordCtrl.text,
            roles: const ['student'],
            classIds: [_studentClassCtrl.text.trim().toUpperCase()],
            section: _sectionCtrl.text.trim(),
            adminPassword: _adminPasswordCtrl.text,
          );
          break;
        case AdminUserType.mentor:
          await _admin.createUser(
            name: _nameCtrl.text.trim(),
            email: email,
            password: _passwordCtrl.text,
            roles: _mentorAlsoFa ? const ['mentor', 'fa'] : const ['mentor'],
            classIds: _splitIds(_mentorClassIdsCtrl.text),
            section: _sectionCtrl.text.trim(),
            mentorId: _mentorIdCtrl.text.trim().isEmpty ? null : _mentorIdCtrl.text.trim(),
            adminPassword: _adminPasswordCtrl.text,
          );
          break;
        case AdminUserType.fa:
          await _admin.createUser(
            name: _nameCtrl.text.trim(),
            email: email,
            password: _passwordCtrl.text,
            roles: const ['fa'],
            classIds: _splitIds(_faClassIdsCtrl.text),
            section: _sectionCtrl.text.trim(),
            facultyId: _facultyIdCtrl.text.trim().isEmpty ? null : _facultyIdCtrl.text.trim(),
            adminPassword: _adminPasswordCtrl.text,
          );
          break;
        case AdminUserType.admin:
          await _admin.createUser(
            name: _nameCtrl.text.trim(),
            email: email,
            password: _passwordCtrl.text,
            roles: const ['admin'],
            classIds: const [],
            section: '',
            adminPassword: _adminPasswordCtrl.text,
          );
          break;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'User created and written to Firestore. Admin is kept logged in.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AdminBackendService.formatAuthError(e)),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _downloadTemplate() async {
    try {
      await ExcelTemplateService.shareTemplate(_userType);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not share template: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _uploadExcel() async {
    setState(() => _bulkWorking = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowMultiple: false,
        withData: true,
        allowedExtensions: const ['xlsx'],
      );
      if (result == null || result.files.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No file selected')),
          );
        }
        return;
      }
      final bytes = result.files.single.bytes;
      if (bytes == null) {
        throw Exception('Could not read file bytes');
      }
      final bulk = await _admin.bulkCreateUsers(
        bytes,
        adminPassword: _adminPasswordCtrl.text,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Bulk upload result'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Success: ${bulk.created} / ${bulk.total}'),
                Text('Failed: ${bulk.failed}'),
                const SizedBox(height: 8),
                Text(
                  'Each successful row is written to Firestore `users/{email}` (admin is signed back in after every created user).',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                const Text('Failures:', style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(
                  height: 200,
                  child: bulk.rows.where((r) => r.status != 'created').isEmpty
                      ? const Center(child: Text('No row-level errors.'))
                      : ListView(
                          children: bulk.rows
                              .where((r) => r.status != 'created')
                              .map(
                                (r) => ListTile(
                                  dense: true,
                                  title: Text(r.email, style: const TextStyle(fontSize: 13)),
                                  subtitle: Text(
                                    r.error ?? r.code ?? '',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AdminBackendService.formatAuthError(e)),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _bulkWorking = false);
    }
  }

  Widget _buildDynamicSingleFields() {
    switch (_userType) {
      case AdminUserType.student:
        return Column(
          children: [
            TextFormField(
              controller: _studentClassCtrl,
              decoration: const InputDecoration(
                labelText: 'classId (single class)',
                hintText: 'e.g. 23AIEA',
              ),
              textCapitalization: TextCapitalization.characters,
              validator: (v) {
                if ((v ?? '').trim().isEmpty) return 'Class is required';
                return null;
              },
            ),
            TextFormField(
              controller: _sectionCtrl,
              decoration: const InputDecoration(
                labelText: 'section',
                hintText: 'e.g. AIE-A',
              ),
            ),
          ],
        );
      case AdminUserType.mentor:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              title: const Text('Also assign Faculty Advisor (FA) role'),
              subtitle: const Text('roles → ["mentor","fa"]'),
              value: _mentorAlsoFa,
              onChanged: (v) => setState(() => _mentorAlsoFa = v),
            ),
            TextFormField(
              controller: _mentorClassIdsCtrl,
              decoration: const InputDecoration(
                labelText: 'classIds (comma-separated)',
                hintText: '23AIEA, 23AIEB',
              ),
              validator: (v) {
                if (_splitIds(v ?? '').isEmpty) return 'At least one classId required';
                return null;
              },
            ),
            TextFormField(
              controller: _sectionCtrl,
              decoration: const InputDecoration(
                labelText: 'section (optional)',
              ),
            ),
            TextFormField(
              controller: _mentorIdCtrl,
              decoration: const InputDecoration(
                labelText: 'mentorId (optional)',
              ),
            ),
          ],
        );
      case AdminUserType.fa:
        return Column(
          children: [
            TextFormField(
              controller: _faClassIdsCtrl,
              decoration: const InputDecoration(
                labelText: 'classIds (comma-separated, or single)',
                hintText: '23AIEA or 23AIEA,23AIEB',
              ),
              validator: (v) {
                if (_splitIds(v ?? '').isEmpty) return 'At least one classId required';
                return null;
              },
            ),
            TextFormField(
              controller: _sectionCtrl,
              decoration: const InputDecoration(
                labelText: 'section (optional)',
              ),
            ),
            TextFormField(
              controller: _facultyIdCtrl,
              decoration: const InputDecoration(
                labelText: 'facultyId (optional)',
              ),
            ),
          ],
        );
      case AdminUserType.admin:
        return const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Admin profile: no class assignment. roles → ["admin"], classIds → [].',
            style: TextStyle(fontSize: 13),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add users',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose single entry or bulk Excel. Roles and classIds are always stored as arrays on the server.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(value: false, label: Text('Single user'), icon: Icon(Icons.person)),
              ButtonSegment<bool>(value: true, label: Text('Multiple users'), icon: Icon(Icons.groups)),
            ],
            selected: {_bulkMode},
            onSelectionChanged: (s) => setState(() => _bulkMode = s.first),
          ),
          const SizedBox(height: 20),
          InputDecorator(
            decoration: const InputDecoration(labelText: 'User type'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<AdminUserType>(
                value: _userType,
                isExpanded: true,
                items: AdminUserType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(t.label),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _userType = v);
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (!_bulkMode) ...[
            Form(
              key: _singleFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'name (roll number for students)',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  TextFormField(
                    controller: _emailCtrl,
                    decoration: const InputDecoration(labelText: 'email'),
                    keyboardType: TextInputType.emailAddress,
                    validator: Validators.validateEmail,
                  ),
                  TextFormField(
                    controller: _passwordCtrl,
                    decoration: const InputDecoration(labelText: 'password'),
                    obscureText: true,
                    validator: Validators.validatePassword,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _adminPasswordCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Admin password (required to stay logged in)',
                    ),
                    obscureText: true,
                    validator: Validators.validatePassword,
                  ),
                  _buildDynamicSingleFields(),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submitSingle,
                    icon: _submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(_submitting ? 'Creating…' : 'Create user'),
                  ),
                ],
              ),
            ),
          ] else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Excel template for ${_userType.label}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _bulkHelpText(_userType),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _adminPasswordCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Admin password (required to stay logged in)',
                      ),
                      obscureText: true,
                      validator: Validators.validatePassword,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _downloadTemplate,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Download Excel template'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _bulkWorking ? null : _uploadExcel,
                      icon: _bulkWorking
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.upload_file_rounded),
                      label: Text(_bulkWorking ? 'Processing…' : 'Upload filled .xlsx'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _bulkHelpText(AdminUserType t) {
    switch (t) {
      case AdminUserType.student:
        return 'Columns: name, email, password, roles, classIds, section. '
            'Use comma-separated roles/classIds in cells.';
      case AdminUserType.mentor:
        return 'Columns: name, email, password, roles, classIds, section, mentorId. '
            'Example roles cell: mentor,fa';
      case AdminUserType.fa:
        return 'Columns: name, email, password, roles, classIds, section, facultyId.';
      case AdminUserType.admin:
        return 'Columns: name, email, password, roles only.';
    }
  }
}
