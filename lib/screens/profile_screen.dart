import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/phone_otp_panel.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Profile screen — grouped rounded sections, initials avatar, security linking,
/// task summary, appearance toggle, and logout.
class ProfileScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onMenuPressed;

  const ProfileScreen({
    super.key,
    this.embedded = false,
    this.onMenuPressed,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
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
    final completedTasks =
        userTasks.where((t) => t.status.name == 'completed').length;
    final overdueTasks = userTasks.where((t) => t.isOverdue).length;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        leading: widget.embedded && widget.onMenuPressed != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded),
                tooltip: 'Open navigation menu',
                onPressed: widget.onMenuPressed,
              )
            : null,
        title: const Text('My Profile'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Identity card inspired by clean grouped account UI
              WmsSurfaceCard(
                radius: WareSphereRadius.hero,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        WmsAvatar(name: user.name, radius: 42),
                        Positioned(
                          bottom: -2,
                          right: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: WareSphereColors.charcoal,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: WareSphereColors.mustard,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              user.role == UserRole.admin ? 'ADMIN' : 'WORKER',
                              style: const TextStyle(
                                color: WareSphereColors.mustard,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      user.name,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.displayContact,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _ProfileStatTile(
                            label: 'Total',
                            value: '${userTasks.length}',
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ProfileStatTile(
                            label: 'Completed',
                            value: '$completedTasks',
                            color: WareSphereColors.success,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ProfileStatTile(
                            label: 'Overdue',
                            value: '$overdueTasks',
                            color: WareSphereColors.error,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              const _ProfileSectionHeading('ACCOUNT DETAILS'),
              const SizedBox(height: 8),
              WmsGroupedListCard(
                children: [
                  WmsGroupedTile(
                    icon: Icons.mail_outline_rounded,
                    title: 'Email Address',
                    subtitle: user.email.isNotEmpty
                        ? user.email
                        : 'Phone-verified account',
                    showChevron: false,
                  ),
                  WmsGroupedTile(
                    icon: Icons.business_outlined,
                    title: 'Department',
                    subtitle: user.department ?? 'Not assigned',
                    showChevron: false,
                  ),
                  WmsGroupedTile(
                    icon: Icons.calendar_today_outlined,
                    title: 'Member Since',
                    subtitle: formatDate(user.createdAt),
                    showChevron: false,
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const _ProfileSectionHeading('SECURITY & CREDENTIALS'),
              const SizedBox(height: 8),
              WmsGroupedListCard(
                children: [
                  WmsGroupedTile(
                    icon: Icons.phone_outlined,
                    title: 'Phone Number',
                    subtitle: auth.linkedPhoneNumber ??
                        user.phone ??
                        'Not linked yet',
                    trailing: auth.hasLinkedPhone
                        ? WmsStatusPill.success(label: 'Verified')
                        : TextButton(
                            onPressed: () => _showLinkPhoneSheet(context),
                            child: const Text('Link Phone'),
                          ),
                    onTap: auth.hasLinkedPhone
                        ? null
                        : () => _showLinkPhoneSheet(context),
                    showChevron: !auth.hasLinkedPhone,
                  ),
                  WmsGroupedTile(
                    icon: Icons.verified_user_outlined,
                    title: 'Account Status',
                    subtitle: enumLabel(user.status.name),
                    trailing: WmsStatusPill.mustard(
                      label: user.isActive ? 'Active' : 'Restricted',
                    ),
                    showChevron: false,
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const _ProfileSectionHeading('PREFERENCES'),
              const SizedBox(height: 8),
              WmsGroupedListCard(
                children: [
                  WmsGroupedTile(
                    icon: themeProvider.isDark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    title: 'Theme Appearance',
                    subtitle:
                        themeProvider.isDark ? 'Dark Mode' : 'Light Mode',
                    trailing: Switch.adaptive(
                      value: themeProvider.isDark,
                      activeColor: WareSphereColors.mustard,
                      onChanged: (_) => themeProvider.toggleTheme(),
                    ),
                    onTap: themeProvider.toggleTheme,
                    showChevron: false,
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const _ProfileSectionHeading('SESSION'),
              const SizedBox(height: 8),
              WmsGroupedListCard(
                children: [
                  WmsGroupedTile(
                    icon: Icons.logout_rounded,
                    title: 'Logout',
                    subtitle: 'Sign out of this device and clear listeners',
                    iconColor: WareSphereColors.error,
                    iconBackground: WareSphereColors.error.withAlpha(24),
                    titleColor: WareSphereColors.error,
                    onTap: () => _confirmLogout(context, auth),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, AuthProvider auth) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await auth.logout();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  Future<void> _showLinkPhoneSheet(BuildContext context) async {
    context.read<AuthProvider>().resetPhoneAuthState();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _LinkPhoneSheet(),
    );
  }
}

class _ProfileSectionHeading extends StatelessWidget {
  final String text;
  const _ProfileSectionHeading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 0.9,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _ProfileStatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ProfileStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? WareSphereColors.darkElevatedCard
            : WareSphereColors.appBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? WareSphereColors.borderDark
              : WareSphereColors.borderLight,
        ),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _LinkPhoneSheet extends StatelessWidget {
  const _LinkPhoneSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: theme.bottomSheetTheme.backgroundColor ??
              theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: WmsSheetContainer(
          title: 'Link Phone Number',
          subtitle:
              'Link a phone credential while keeping your existing UID and profile.',
          child: PhoneOtpPanel(
            isLinking: true,
            submitLabel: 'Verify & Link Phone',
            onSuccess: () {
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Phone number linked successfully.'),
                  ),
                );
              }
            },
          ),
        ),
      ),
    );
  }
}
