import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/screens/login_screen.dart';
import 'package:waresphere/utils/helpers.dart';

/// Admin navigation drawer — 10 destinations.
class WmsDrawer extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;

  const WmsDrawer({super.key, required this.selectedIndex, required this.onItemSelected});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final tp = context.watch<ThemeProvider>();
    final user = auth.currentUser;

    return NavigationDrawer(
      selectedIndex: selectedIndex,
      onDestinationSelected: onItemSelected,
      children: [
        // Header
        Container(
          padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [theme.colorScheme.primary, theme.colorScheme.primaryContainer], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(radius: 28, backgroundColor: theme.colorScheme.onPrimary.withAlpha(80),
                child: Text(initials(user?.name ?? 'A'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: theme.colorScheme.onPrimary))),
            const SizedBox(height: 12),
            Text(user?.name ?? 'Admin', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onPrimary, fontWeight: FontWeight.bold)),
            Text(user?.email ?? '', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onPrimary.withAlpha(200))),
            const SizedBox(height: 4),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: theme.colorScheme.onPrimary.withAlpha(50), borderRadius: BorderRadius.circular(12)),
                child: Text('ADMIN', style: TextStyle(color: theme.colorScheme.onPrimary, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1))),
          ]),
        ),

        const SizedBox(height: 8),

        const NavigationDrawerDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: Text('Dashboard')),
        const NavigationDrawerDestination(icon: Icon(Icons.task_outlined), selectedIcon: Icon(Icons.task_rounded), label: Text('Tasks')),
        const NavigationDrawerDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2_rounded), label: Text('Inventory')),
        const NavigationDrawerDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: Text('Zones')),
        const NavigationDrawerDestination(icon: Icon(Icons.local_shipping_outlined), selectedIcon: Icon(Icons.local_shipping_rounded), label: Text('Vehicles')),
        const NavigationDrawerDestination(icon: Icon(Icons.people_outline_rounded), selectedIcon: Icon(Icons.people_rounded), label: Text('Employees')),
        const NavigationDrawerDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart_rounded), label: Text('Analytics')),
        const NavigationDrawerDestination(icon: Icon(Icons.history_outlined), selectedIcon: Icon(Icons.history_rounded), label: Text('Activity Log')),
        const NavigationDrawerDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded), label: Text('Messages')),
        const NavigationDrawerDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: Text('Profile')),

        const Divider(indent: 16, endIndent: 16),

        // Theme toggle — value is tp.isDark (explicit, no system-mode ambiguity)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            Icon(tp.isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded, color: theme.colorScheme.onSurface.withAlpha(180), size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(tp.isDark ? 'Dark Mode' : 'Light Mode', style: theme.textTheme.bodyMedium)),
            Switch.adaptive(
              value: tp.isDark,
              onChanged: (_) => tp.toggleTheme(),
            ),
          ]),
        ),

        // Logout
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Logout'),
            iconColor: theme.colorScheme.error,
            textColor: theme.colorScheme.error,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onTap: () async {
              Navigator.pop(context);
              await auth.logout();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
          ),
        ),
      ],
    );
  }
}
