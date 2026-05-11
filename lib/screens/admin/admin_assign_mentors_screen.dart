import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/mentor_assignment_service.dart';
import '../../services/validators.dart';

class AdminAssignMentorsScreen extends StatefulWidget {
  const AdminAssignMentorsScreen({super.key});

  @override
  State<AdminAssignMentorsScreen> createState() =>
      _AdminAssignMentorsScreenState();
}

class _AdminAssignMentorsScreenState extends State<AdminAssignMentorsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _svc = MentorAssignmentService();
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _classCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _classCtrl.dispose();
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await _svc.assign(
        mentorEmail: _emailCtrl.text.trim(),
        classId: _classCtrl.text.trim(),
        courseCode: _codeCtrl.text.trim(),
        courseName: _nameCtrl.text.trim(),
      );
      if (!mounted) return;
      _emailCtrl.clear();
      _classCtrl.clear();
      _codeCtrl.clear();
      _nameCtrl.clear();
      _snack('Mentor assigned and notified.', success: true);
    } catch (e) {
      if (!mounted) return;
      _snack('$e', success: false);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg, {required bool success}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor:
          success ? const Color(0xFF16A34A) : Theme.of(context).colorScheme.error,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Form ──────────────────────────────────────────────────────────
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.person_pin_rounded,
                              color: Color(0xFF7C3AED)),
                        ),
                        const SizedBox(width: 12),
                        Text('Assign Mentor to Course',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _dec('Mentor Email', Icons.email_outlined),
                      validator: Validators.validateEmail,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _classCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: _dec('Class ID', Icons.class_outlined,
                          hint: 'e.g. 23AIEA'),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _codeCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: _dec('Course Code', Icons.code_rounded,
                          hint: 'e.g. CS301'),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: _dec(
                          'Course Name', Icons.menu_book_rounded,
                          hint: 'e.g. Data Structures'),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _submit,
                        icon: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.assignment_ind_rounded),
                        label: Text(_loading ? 'Assigning…' : 'Assign Mentor'),
                        style: FilledButton.styleFrom(
                            padding:
                                const EdgeInsets.symmetric(vertical: 14)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          // ── Existing assignments ──────────────────────────────────────────
          Text('All Assignments',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          StreamBuilder<List<MentorAssignment>>(
            stream: _svc.streamAll(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final list = snap.data ?? [];
              if (list.isEmpty) {
                return const Center(
                    child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No assignments yet.',
                      style: TextStyle(color: Colors.grey)),
                ));
              }
              return Column(
                children: list
                    .map((a) => _AssignmentTile(
                        assignment: a,
                        onDelete: () async {
                          await _svc.delete(a.id);
                          if (context.mounted) {
                            _snack('Assignment removed.', success: true);
                          }
                        }))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(String label, IconData icon, {String? hint}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );
}

class _AssignmentTile extends StatelessWidget {
  const _AssignmentTile(
      {required this.assignment, required this.onDelete});
  final MentorAssignment assignment;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.person_rounded,
              color: Color(0xFF7C3AED), size: 20),
        ),
        title: Text(
          '${assignment.courseCode} — ${assignment.courseName}',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        subtitle: Text(
          '${assignment.mentorEmail}\nClass: ${assignment.classId} • '
          '${DateFormat('dd MMM yyyy').format(assignment.assignedAt)}',
          style: const TextStyle(fontSize: 11),
        ),
        isThreeLine: true,
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline_rounded,
              color: Color(0xFFDC2626)),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Remove assignment?'),
              content: Text(
                  'Remove ${assignment.courseCode} from ${assignment.mentorEmail}?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(context);
                    onDelete();
                  },
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626)),
                  child: const Text('Remove'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
