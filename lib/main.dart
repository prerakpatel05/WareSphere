import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/firebase_options.dart';
import 'package:waresphere/services/push_notification_service.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/inbound_provider.dart';
import 'package:waresphere/providers/outbound_provider.dart';
import 'package:waresphere/providers/notification_provider.dart';
import 'package:waresphere/providers/theme_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/providers/chat_provider.dart';
import 'package:waresphere/providers/admin_workers_provider.dart';
import 'package:waresphere/providers/activity_log_provider.dart';
import 'package:waresphere/providers/api_reports_provider.dart';
import 'package:waresphere/providers/presence_provider.dart';
import 'package:waresphere/screens/login_screen.dart';
import 'package:waresphere/screens/account_status_screen.dart';
import 'package:waresphere/screens/complete_phone_profile_screen.dart';
import 'package:waresphere/screens/admin_dashboard.dart';
import 'package:waresphere/screens/worker_dashboard.dart';

/// Creates the eager [PresenceProvider] binding used by [main] so worker
/// heartbeats start as soon as an active worker signs in, without waiting
/// for any widget to read the provider or any lifecycle event.
@visibleForTesting
ChangeNotifierProxyProvider<AuthProvider, PresenceProvider>
    buildPresenceProxyProvider({
  PresenceProvider Function()? create,
}) {
  return ChangeNotifierProxyProvider<AuthProvider, PresenceProvider>(
    lazy: false,
    create: (_) => create?.call() ?? PresenceProvider(),
    update: (_, auth, presenceProv) =>
        (presenceProv ?? create?.call() ?? PresenceProvider())
          ..bindAuth(auth.currentUser),
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase before runApp
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  debugPrint('Firebase initialized: ${Firebase.app().name}');

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  // Initialise local data store and seed mock data on first run
  await DataService.instance.initialize();

  // Load persisted theme preference (defaults to light if never set)
  final themeProvider = ThemeProvider();
  await themeProvider.loadTheme();

  // Restore Firebase auth session via authStateChanges and validate users/{uid}
  final authProvider = AuthProvider();
  authProvider.beforeLogoutCallback =
      PushNotificationService.instance.unregisterBeforeSignOut;
  await authProvider.initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProxyProvider<AuthProvider, TaskProvider>(
          create: (_) => TaskProvider(),
          update: (_, auth, taskProv) =>
              (taskProv ?? TaskProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, InventoryProvider>(
          create: (_) => InventoryProvider(),
          update: (_, auth, invProv) =>
              (invProv ?? InventoryProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProvider(create: (_) => WorkerProvider()),
        ChangeNotifierProxyProvider<AuthProvider, VehicleProvider>(
          create: (_) => VehicleProvider(),
          update: (_, auth, vehProv) =>
              (vehProv ?? VehicleProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, InboundProvider>(
          create: (_) => InboundProvider(),
          update: (_, auth, inProv) =>
              (inProv ?? InboundProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, OutboundProvider>(
          create: (_) => OutboundProvider(),
          update: (_, auth, outProv) =>
              (outProv ?? OutboundProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, NotificationProvider>(
          create: (_) => NotificationProvider(),
          update: (_, auth, notifProv) =>
              (notifProv ?? NotificationProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ZoneProvider>(
          create: (_) => ZoneProvider(),
          update: (_, auth, zoneProv) =>
              (zoneProv ?? ZoneProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ChatProvider>(
          create: (_) => ChatProvider(),
          update: (_, auth, chatProv) =>
              (chatProv ?? ChatProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, AdminWorkersProvider>(
          create: (_) => AdminWorkersProvider(),
          update: (_, auth, awProv) =>
              (awProv ?? AdminWorkersProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ActivityLogProvider>(
          create: (_) => ActivityLogProvider(),
          update: (_, auth, logProv) =>
              (logProv ?? ActivityLogProvider())..bindAuth(auth.currentUser),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ApiReportsProvider>(
          create: (_) => ApiReportsProvider(),
          update: (_, auth, apiProv) =>
              (apiProv ?? ApiReportsProvider())..bindAuth(auth.currentUser),
        ),
        buildPresenceProxyProvider(),
      ],
      child: const WareSphereApp(),
    ),
  );
}

class WareSphereApp extends StatefulWidget {
  const WareSphereApp({super.key});

  @override
  State<WareSphereApp> createState() => _WareSphereAppState();
}

class _WareSphereAppState extends State<WareSphereApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  String? _lastSessionKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PushNotificationService.instance.initialize(
        onRouteRequested: (_) => _flushPendingPushNavigation(),
      );
      _syncPushAuth();
    });
  }

  void _syncPushAuth() {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    PushNotificationService.instance.bindAuthUser(auth.currentUser);
    _flushPendingPushNavigation();
  }

  void _flushPendingPushNavigation() {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;
    final nav = _navKey.currentState;
    if (user == null || nav == null) return;
    final target = PushNotificationService.instance.takePendingTarget();
    if (target == null) return;
    PushNotificationService.navigateToTarget(
      navigator: nav,
      currentUser: user,
      target: target,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    context.read<PresenceProvider>().handleAppLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final authProvider = context.watch<AuthProvider>();

    final String sessionKey = authProvider.isInitializing
        ? 'init'
        : authProvider.isLoggedIn
            ? 'active:${authProvider.currentUser!.id}:${authProvider.currentUser!.role.name}'
            : authProvider.needsPhoneProfileCompletion
                ? 'phone_profile:${authProvider.pendingPhoneNumber ?? ''}'
                : authProvider.isPendingApproval
                    ? 'pending:${authProvider.profileUser?.id ?? ''}'
                    : authProvider.isDeactivated
                        ? 'inactive:${authProvider.profileUser?.id ?? ''}'
                        : 'signed_out';

    if (_lastSessionKey != null && _lastSessionKey != sessionKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navKey.currentState?.popUntil((route) => route.isFirst);
        _syncPushAuth();
      });
    } else if (_lastSessionKey != sessionKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncPushAuth());
    }
    _lastSessionKey = sessionKey;

    Widget home;
    if (authProvider.isInitializing) {
      home = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (authProvider.isLoggedIn) {
      home = authProvider.isAdmin
          ? const AdminDashboard()
          : const WorkerDashboard();
    } else if (authProvider.needsPhoneProfileCompletion) {
      home = const CompletePhoneProfileScreen();
    } else if (authProvider.isPendingApproval) {
      home = const AccountStatusScreen(isPending: true);
    } else if (authProvider.isDeactivated) {
      home = const AccountStatusScreen(isPending: false);
    } else {
      home = const LoginScreen();
    }

    return MaterialApp(
      navigatorKey: _navKey,
      title: 'WareSphere – Warehouse Management',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      // themeMode is driven by ThemeProvider (persisted in SharedPreferences)
      themeMode: themeProvider.themeMode,
      home: home,
    );
  }
}