import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/screens/admin_dashboard.dart';
import 'package:waresphere/screens/worker_dashboard.dart';
import 'package:waresphere/screens/signup_screen.dart';
import 'package:waresphere/utils/constants.dart';
import 'package:waresphere/utils/validators.dart';

/// Login screen with AuthProvider integration and signup navigation.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final ok = await auth.login(_emailCtrl.text.trim(), _passwordCtrl.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => auth.currentUser?.role == UserRole.admin
              ? const AdminDashboard()
              : const WorkerDashboard(),
        ),
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.error ?? 'Login failed'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      auth.clearError();
    }
  }

  void _quickFill(String email) {
    _emailCtrl.text = email;
    _passwordCtrl.text = AppConstants.demoPassword;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo â€” shrinks on small screens / when keyboard is open
                Builder(builder: (context) {
                  final screenH = MediaQuery.of(context).size.height;
                  final keyboardH = MediaQuery.of(context).viewInsets.bottom;
                  final showFullLogo = (screenH - keyboardH) > 550;
                  return AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    child: showFullLogo
                        ? Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.warehouse_rounded, size: 60, color: theme.colorScheme.primary),
                          )
                        : const SizedBox.shrink(),
                  );
                }),
                const SizedBox(height: 16),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.displaySmall?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                Text(
                  AppConstants.appSubtitle,
                  style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Form
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          filled: true,
                        ),
                        validator: Validators.email,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          filled: true,
                        ),
                        validator: Validators.password,
                        onFieldSubmitted: (_) => _handleLogin(),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: auth.isLoading ? null : _handleLogin,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: auth.isLoading
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('Sign In', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupScreen())),
                  child: const Text("Don't have an account? Create one"),
                ),

                const SizedBox(height: 32),

                // Demo credentials card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withAlpha(120),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.colorScheme.primary.withAlpha(60)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.info_outline_rounded, size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Text('Demo Credentials', style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 10),
                      _DemoTile(
                        role: 'Admin',
                        email: AppConstants.demoAdminEmail,
                        password: AppConstants.demoPassword,
                        onTap: () => _quickFill(AppConstants.demoAdminEmail),
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: 6),
                      _DemoTile(
                        role: 'Worker',
                        email: AppConstants.demoWorkerEmail,
                        password: AppConstants.demoPassword,
                        onTap: () => _quickFill(AppConstants.demoWorkerEmail),
                        color: theme.colorScheme.secondary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoTile extends StatelessWidget {
  final String role, email, password;
  final VoidCallback onTap;
  final Color color;
  const _DemoTile({required this.role, required this.email, required this.password, required this.onTap, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withAlpha(25),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
              child: Text(role, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(email, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                  Text('Password: $password', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150))),
                ],
              ),
            ),
            Icon(Icons.touch_app_rounded, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}