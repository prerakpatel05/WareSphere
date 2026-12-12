import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Displays live onboarding/session status for signed-in accounts that are
/// pending admin approval or have been deactivated.
class AccountStatusScreen extends StatelessWidget {
  final bool isPending;

  const AccountStatusScreen({
    super.key,
    required this.isPending,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final profile = auth.profileUser;
    final accent =
        isPending ? WareSphereColors.mustardHover : WareSphereColors.error;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: WmsSurfaceCard(
                radius: WareSphereRadius.hero,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isPending
                            ? WareSphereColors.softMustard
                            : WareSphereColors.error.withAlpha(24),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isPending
                            ? Icons.hourglass_top_rounded
                            : Icons.block_rounded,
                        size: 48,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      isPending
                          ? 'Account Pending Approval'
                          : 'Account Deactivated',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    if (profile != null) ...[
                      WmsStatusPill.mustard(
                        label: '${profile.name} (${profile.displayContact})',
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      isPending
                          ? 'Your worker profile has been created and is waiting for an administrator to approve access. This screen updates automatically once approved.'
                          : 'Your account is currently inactive. Warehouse listeners and session data have been cleared. Contact your administrator to reactivate your account.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => auth.logout(),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Sign Out'),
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
