import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Admin navigation drawer — 7 operational destinations.
class WmsDrawer extends StatelessWidget {
  final int? selectedIndex;
  final Function(int) onItemSelected;

  const WmsDrawer({
    super.key,
    this.selectedIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final tp = context.watch<ThemeProvider>();
    final user = auth.currentUser;

    return NavigationDrawer(
      backgroundColor: isDark
          ? WareSphereColors.darkCardBackground
          : WareSphereColors.cardBackground,
      indicatorColor: isDark
          ? const Color(0xFF3A311D)
          : WareSphereColors.softMustard,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      selectedIndex: selectedIndex,
      onDestinationSelected: onItemSelected,
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          padding: const EdgeInsets.fromLTRB(18, 28, 18, 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                WareSphereColors.charcoal,
                WareSphereColors.charcoalElevated,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: WareSphereColors.mustard.withAlpha(70),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  WmsAvatar(
                    name: user?.name ?? 'Admin',
                    radius: 26,
                    darkSurface: true,
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: WareSphereColors.mustard,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'ADMIN',
                      style: TextStyle(
                        color: WareSphereColors.charcoal,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                user?.name ?? 'Admin',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                user?.displayContact ?? '',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withAlpha(190),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const NavigationDrawerDestination(
          icon: Icon(Icons.task_outlined),
          selectedIcon: Icon(Icons.task_rounded),
          label: Text('Tasks'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.inventory_2_outlined),
          selectedIcon: Icon(Icons.inventory_2_rounded),
          label: Text('Inventory'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: Text('Zones'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.local_shipping_outlined),
          selectedIcon: Icon(Icons.local_shipping_rounded),
          label: Text('Vehicles'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.move_to_inbox_outlined),
          selectedIcon: Icon(Icons.move_to_inbox_rounded),
          label: Text('Inbound'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.outbox_outlined),
          selectedIcon: Icon(Icons.outbox_rounded),
          label: Text('Outbound'),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.manage_accounts_outlined),
          selectedIcon: Icon(Icons.manage_accounts_rounded),
          label: Text('Workers'),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Divider(height: 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Icon(
                tp.isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                color: theme.colorScheme.onSurfaceVariant,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tp.isDark ? 'Dark Mode' : 'Light Mode',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Switch.adaptive(
                value: tp.isDark,
                activeColor: WareSphereColors.mustard,
                onChanged: (_) => tp.toggleTheme(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Logout'),
            iconColor: theme.colorScheme.error,
            textColor: theme.colorScheme.error,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onTap: () async {
              Navigator.pop(context);
              await auth.logout();
              if (context.mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
          ),
        ),
      ],
    );
  }
}
