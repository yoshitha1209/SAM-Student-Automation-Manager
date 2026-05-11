import 'package:flutter/material.dart';

import '../../services/admin_backend_service.dart';
import '../../services/validators.dart';

class AdminAssignClassesScreen extends StatefulWidget {
  const AdminAssignClassesScreen({super.key});

  @override
  State<AdminAssignClassesScreen> createState() => _AdminAssignClassesScreenState();
}

class _AdminAssignClassesScreenState extends State<AdminAssignClassesScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _classIdsCtrl = TextEditingController();
  final _admin = AdminBackendService();
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _classIdsCtrl.dispose();
    super.dispose();
  }

  List<String> _split(String raw) {
    return raw
        .split(',')
        .map((e) => e.trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await _admin.assignUserClasses(
        email: _emailCtrl.text.trim(),
        classIds: _split(_classIdsCtrl.text),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Class assignment updated'), behavior: SnackBarBehavior.floating),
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
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Assign classes',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Sets user document classIds (array). Use comma-separated class codes.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _emailCtrl,
              decoration: const InputDecoration(labelText: 'User email'),
              keyboardType: TextInputType.emailAddress,
              validator: Validators.validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _classIdsCtrl,
              decoration: const InputDecoration(
                labelText: 'classIds',
                hintText: '23AIEA, 23AIEB',
              ),
              validator: (v) => _split(v ?? '').isEmpty ? 'At least one classId' : null,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _loading ? null : _submit,
              icon: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_loading ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
