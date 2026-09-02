import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/login_screen.dart';
import 'package:waresphere/screens/admin_dashboard.dart';
import 'package:waresphere/screens/worker_dashboard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialise local data store and seed mock data on first run
  await DataService.instance.initialize();

  // Load persisted theme preference (defaults to light if never set)
  final themeProvider = ThemeProvider();
  await themeProvider.loadTheme();

  // Load persisted auth session
  final authProvider = AuthProvider();
  await authProvider.loadCurrentUser();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => TaskProvider()),
        ChangeNotifierProvider(create: (_) => InventoryProvider()),
        ChangeNotifierProvider(create: (_) => WorkerProvider()),
        ChangeNotifierProvider(create: (_) => VehicleProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => ZoneProvider()),
      ],
      child: const WareSphereApp(),
    ),
  );
}

class WareSphereApp extends StatelessWidget {
  const WareSphereApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final authProvider = context.watch<AuthProvider>();

    return MaterialApp(
      title: 'WareSphere – Warehouse Management',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      // themeMode is driven by ThemeProvider (persisted in SharedPreferences)
      themeMode: themeProvider.themeMode,
      home: authProvider.isLoggedIn
          ? (authProvider.isAdmin ? const AdminDashboard() : const WorkerDashboard())
          : const LoginScreen(),
    );
  }
}