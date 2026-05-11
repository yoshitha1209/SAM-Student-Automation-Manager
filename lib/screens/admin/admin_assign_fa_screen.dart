import 'package:flutter/material.dart';

import '../../services/admin_backend_service.dart';
import '../../services/validators.dart';

class AdminAssignFaScreen extends StatefulWidget {
  const AdminAssignFaScreen({super.key});

  @override
  State<AdminAssignFaScreen> createState() => _AdminAssignFaScreenState();
}

class _AdminAssignFaScreenState extends State<AdminAssignFaScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _classIdCtrl = TextEditingController();
  final _admin = AdminBackendService();
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _classIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await _admin.assignFaToClass(
        email: _emailCtrl.text.trim(),
        classId: _classIdCtrl.text.trim().toUpperCase(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Faculty advisor assigned'), behavior: SnackBarBehavior.floating),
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
              'Assign faculty advisor',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'One primary FA per class on the class document; user classIds are updated server-side.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _emailCtrl,
              decoration: const InputDecoration(labelText: 'Faculty advisor email'),
              keyboardType: TextInputType.emailAddress,
              validator: Validators.validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _classIdCtrl,
              decoration: const InputDecoration(
                labelText: 'classId',
                hintText: '23AIEA',
              ),
              textCapitalization: TextCapitalization.characters,
              validator: (v) => (v == null || v.trim().isEmpty) ? 'classId required' : null,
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
