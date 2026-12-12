import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/validators.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Shown when a first-time phone auth user signs in without an existing
/// `users/{uid}` Firestore profile. Creates only a pending worker record.
class CompletePhoneProfileScreen extends StatefulWidget {
  const CompletePhoneProfileScreen({super.key});

  @override
  State<CompletePhoneProfileScreen> createState() =>
      _CompletePhoneProfileScreenState();
}

class _CompletePhoneProfileScreenState
    extends State<CompletePhoneProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _deptCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _deptCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _deptCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final ok = await auth.completePhoneWorkerProfile(
      name: _nameCtrl.text.trim(),
      department: _deptCtrl.text.trim(),
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'Could not create worker profile'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final verifiedPhone = auth.pendingPhoneNumber ?? 'Verified Phone';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Complete Worker Profile'),
        automaticallyImplyLeading: false,
        actions: [
          TextButton.icon(
            onPressed: auth.isLoading ? null : () => auth.logout(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign Out'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WmsSurfaceCard(
                      color: WareSphereColors.success.withAlpha(20),
                      borderColor: WareSphereColors.success.withAlpha(70),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_rounded,
                            color: WareSphereColors.success,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Phone verified: $verifiedPhone',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Enter your worker details to submit your account for administrator approval.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    WmsSurfaceCard(
                      radius: WareSphereRadius.hero,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameCtrl,
                            enabled: !auth.isLoading,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Full Name *',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (v) =>
                                Validators.required(v, 'Full name'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _deptCtrl,
                            enabled: !auth.isLoading,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Department (optional)',
                              prefixIcon: Icon(Icons.business_outlined),
                            ),
                          ),
                          const SizedBox(height: 22),
                          FilledButton(
                            onPressed: auth.isLoading ? null : _submit,
                            child: auth.isLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: WareSphereColors.charcoal,
                                    ),
                                  )
                                : const Text('Submit for Approval'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
