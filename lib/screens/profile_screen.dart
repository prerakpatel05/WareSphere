import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/screens/login_screen.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/utils/validators.dart';

/// Profile screen â€” view/edit profile, task stats, logout.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditing = false;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _deptCtrl;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    _nameCtrl = TextEditingController(text: user?.name);
    _phoneCtrl = TextEditingController(text: user?.phone);
    _deptCtrl = TextEditingController(text: user?.department);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _deptCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final updated = auth.currentUser!.copyWith(
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
      department: _deptCtrl.text.trim().isEmpty ? null : _deptCtrl.text.trim(),
    );
    await auth.updateProfile(updated);
    if (mounted) {
      setState(() => _isEditing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final tasks = context.watch<TaskProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final user = auth.currentUser;
    if (user == null) return const SizedBox.shrink();

    final userTasks = user.role == UserRole.worker
        ? tasks.getTasksForWorker(user.id)
        : tasks.allTasks;
    final completedTasks = userTasks.where((t) => t.status.name == 'completed').length;
    final overdueTasks = userTasks.where((t) => t.isOverdue).length;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => setState(() => _isEditing = true),
              tooltip: 'Edit Profile',
            )
          else
            TextButton(
              onPressed: () => setState(() => _isEditing = false),
              child: const Text('Cancel'),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
          children: [
            // Avatar & role badge
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Text(
                      initials(user.name),
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0, right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: user.role == UserRole.admin
                            ? theme.colorScheme.primary
                            : theme.colorScheme.secondary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.colorScheme.surface, width: 2),
                      ),
                      child: Text(
                        user.role == UserRole.admin ? 'ADMIN' : 'WORKER',
                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (!_isEditing) ...[
              Text(user.name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              Text(user.email, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withAlpha(150))),
              const SizedBox(height: 24),

              // Info card
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    ListTile(leading: Icon(Icons.phone_outlined, color: theme.colorScheme.primary), title: Text('Phone', style: theme.textTheme.bodySmall), subtitle: Text(user.phone ?? 'Not set', style: const TextStyle(fontWeight: FontWeight.w500))),
                    const Divider(height: 1, indent: 56),
                    ListTile(leading: Icon(Icons.business_outlined, color: theme.colorScheme.primary), title: Text('Department', style: theme.textTheme.bodySmall), subtitle: Text(user.department ?? 'Not set', style: const TextStyle(fontWeight: FontWeight.w500))),
                    const Divider(height: 1, indent: 56),
                    ListTile(leading: Icon(Icons.calendar_today_outlined, color: theme.colorScheme.primary), title: Text('Member Since', style: theme.textTheme.bodySmall), subtitle: Text(formatDate(user.createdAt), style: const TextStyle(fontWeight: FontWeight.w500))),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Task stats
              Text('Task Statistics', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _StatTile(label: 'Total', value: '${userTasks.length}', color: theme.colorScheme.primary, icon: Icons.list_alt_rounded)),
                  const SizedBox(width: 12),
                  Expanded(child: _StatTile(label: 'Done', value: '$completedTasks', color: Colors.green, icon: Icons.check_circle_outline_rounded)),
                  const SizedBox(width: 12),
                  Expanded(child: _StatTile(label: 'Overdue', value: '$overdueTasks', color: theme.colorScheme.error, icon: Icons.warning_amber_rounded)),
                ],
              ),
              const SizedBox(height: 20),

              // Theme toggle
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  leading: Icon(themeProvider.isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded),
                  title: Text(themeProvider.isDark ? 'Dark Mode' : 'Light Mode'),
                  trailing: Switch.adaptive(value: themeProvider.isDark, onChanged: (_) => themeProvider.toggleTheme()),
                ),
              ),
              const SizedBox(height: 16),

              // Logout
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Logout'),
                        content: const Text('Are you sure you want to logout?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Logout')),
                        ],
                      ),
                    );
                    if (ok == true && mounted) {
                      await auth.logout();
                      if (mounted) {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                          (route) => false,
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(color: theme.colorScheme.error),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ] else ...[
              // Edit form
              const SizedBox(height: 20),
              Form(
                key: _formKey,
                child: Column(children: [
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: 'Full Name', prefixIcon: const Icon(Icons.badge_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
                    validator: (v) => Validators.required(v, 'Full name'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: 'Phone (optional)', prefixIcon: const Icon(Icons.phone_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
                    validator: Validators.phone,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _deptCtrl,
                    decoration: InputDecoration(labelText: 'Department (optional)', prefixIcon: const Icon(Icons.business_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saveProfile,
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      child: const Text('Save Changes', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ]),
              ),
            ],
          ],
        ),
      ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label, value;
  final Color color;
  final IconData icon;
  const _StatTile({required this.label, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withAlpha(60))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: theme.textTheme.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.bold)),
        ),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(170)), textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}
