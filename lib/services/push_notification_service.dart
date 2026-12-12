import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:waresphere/firebase_options.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/screens/admin_workers_screen.dart';
import 'package:waresphere/screens/chat_screen.dart';
import 'package:waresphere/screens/inventory_screen.dart';
import 'package:waresphere/screens/task_detail_screen.dart';
import 'package:waresphere/screens/worker_item_locator_screen.dart';

enum PushDestination { task, chat, inventory, workers, dashboard }

class PushRouteTarget {
  final PushDestination destination;
  final String? entityId;
  final String? secondaryId;
  final String? label;

  const PushRouteTarget({
    required this.destination,
    this.entityId,
    this.secondaryId,
    this.label,
  });

  @override
  bool operator ==(Object other) =>
      other is PushRouteTarget &&
      other.destination == destination &&
      other.entityId == entityId &&
      other.secondaryId == secondaryId &&
      other.label == label;

  @override
  int get hashCode => Object.hash(destination, entityId, secondaryId, label);
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (_) {}
}

/// Manages FCM permissions, local notification channel/display, multi-device
/// token sync (`users/{uid}/fcm_tokens/{id}`), and notification tap routing.
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  static const AndroidNotificationChannel alertChannel =
      AndroidNotificationChannel(
    'waresphere_alerts',
    'WareSphere Alerts',
    description: 'Warehouse task assignments, messages, approvals, and stock alerts',
    importance: Importance.max,
    playSound: true,
  );

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  String? _boundUid;
  String? _currentToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  PushRouteTarget? _pendingTarget;
  void Function(PushRouteTarget target)? _onRouteRequested;

  @visibleForTesting
  static String tokenDocId(String token) {
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (final unit in token.codeUnits) {
      h1 ^= unit;
      h1 = (h1 * 0x01000193) & 0x7fffffff;
      h2 = ((h2 << 5) - h2 + unit) & 0x7fffffff;
    }
    return 'tok_${h1.toRadixString(16)}_${h2.toRadixString(16)}_${token.length}';
  }

  /// Parses notification data payloads sent by `/backend` into a screen target.
  static PushRouteTarget? parsePayload(Map<String, dynamic> data) {
    final screen = data['screen']?.toString().trim();
    switch (screen) {
      case 'task':
        final taskId = data['taskId']?.toString().trim();
        if (taskId == null || taskId.isEmpty) return null;
        return PushRouteTarget(
          destination: PushDestination.task,
          entityId: taskId,
        );
      case 'chat':
        final convId = data['conversationId']?.toString().trim();
        if (convId == null || convId.isEmpty) return null;
        return PushRouteTarget(
          destination: PushDestination.chat,
          entityId: convId,
          secondaryId: data['partnerId']?.toString().trim(),
          label: data['partnerName']?.toString().trim(),
        );
      case 'inventory':
        return PushRouteTarget(
          destination: PushDestination.inventory,
          entityId: data['productId']?.toString().trim(),
        );
      case 'workers':
        return PushRouteTarget(
          destination: PushDestination.workers,
          entityId: data['workerUid']?.toString().trim(),
        );
      case 'dashboard':
        return const PushRouteTarget(destination: PushDestination.dashboard);
      default:
        return null;
    }
  }

  static bool canAccessTarget(User user, PushRouteTarget target) {
    if (!user.isActive || user.status != AccountStatus.active) return false;
    if (target.destination == PushDestination.workers &&
        user.role != UserRole.admin) {
      return false;
    }
    return true;
  }

  static Widget? buildScreenForTarget(User user, PushRouteTarget target) {
    if (!canAccessTarget(user, target)) return null;
    switch (target.destination) {
      case PushDestination.task:
        if (target.entityId == null || target.entityId!.isEmpty) return null;
        return TaskDetailScreen(taskId: target.entityId!);
      case PushDestination.chat:
        if (target.entityId == null || target.entityId!.isEmpty) return null;
        return ChatScreen(
          conversationId: target.entityId!,
          recipientId: target.secondaryId ?? '',
          recipientName: (target.label?.isNotEmpty ?? false) ? target.label! : 'Chat',
        );
      case PushDestination.inventory:
        return user.role == UserRole.admin
            ? const InventoryScreen()
            : const WorkerItemLocatorScreen();
      case PushDestination.workers:
        return const AdminWorkersScreen();
      case PushDestination.dashboard:
        return null; // Handled by popping to root dashboard
    }
  }

  static Future<void> navigateToTarget({
    required NavigatorState navigator,
    required User currentUser,
    required PushRouteTarget target,
  }) async {
    if (!canAccessTarget(currentUser, target)) return;
    if (target.destination == PushDestination.dashboard) {
      navigator.popUntil((route) => route.isFirst);
      return;
    }
    final page = buildScreenForTarget(currentUser, target);
    if (page == null) return;
    navigator.popUntil((route) => route.isFirst);
    await navigator.push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> initialize({
    required void Function(PushRouteTarget target) onRouteRequested,
  }) async {
    _onRouteRequested = onRouteRequested;
    if (_initialized) return;
    _initialized = true;

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/launcher_icon');
      const initSettings = InitializationSettings(android: androidInit);

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (resp) {
          final payload = resp.payload;
          if (payload == null || payload.isEmpty) return;
          try {
            final decoded = jsonDecode(payload);
            if (decoded is Map<String, dynamic>) {
              final target = parsePayload(decoded);
              if (target != null) _dispatchTarget(target);
            }
          } catch (_) {}
        },
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(alertChannel);
      await androidPlugin?.requestNotificationsPermission();

      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _foregroundSub =
          FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final target = parsePayload(message.data);
        if (target != null) _dispatchTarget(target);
      });

      final initialMsg = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMsg != null) {
        final target = parsePayload(initialMsg.data);
        if (target != null) _pendingTarget = target;
      } else {
        final launchDetails =
            await _localNotifications.getNotificationAppLaunchDetails();
        final payload = launchDetails?.notificationResponse?.payload;
        if (launchDetails?.didNotificationLaunchApp == true &&
            payload != null &&
            payload.isNotEmpty) {
          try {
            final decoded = jsonDecode(payload);
            if (decoded is Map<String, dynamic>) {
              _pendingTarget = parsePayload(decoded);
            }
          } catch (_) {}
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('PushNotificationService init error: ${e.runtimeType}');
      }
    }
  }

  PushRouteTarget? takePendingTarget() {
    final target = _pendingTarget;
    _pendingTarget = null;
    return target;
  }

  void _dispatchTarget(PushRouteTarget target) {
    _pendingTarget = target;
    _onRouteRequested?.call(target);
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        alertChannel.id,
        alertChannel.name,
        channelDescription: alertChannel.description,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        icon: '@mipmap/launcher_icon',
      ),
    );

    await _localNotifications.show(
      message.hashCode,
      title ?? 'WareSphere',
      body ?? '',
      details,
      payload: jsonEncode(message.data),
    );
  }

  Future<void> bindAuthUser(User? user) async {
    if (user == null || !user.isActive || user.status != AccountStatus.active) {
      _boundUid = null;
      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = null;
      return;
    }

    if (_boundUid == user.id && _tokenRefreshSub != null) return;
    _boundUid = user.id;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty && _boundUid == user.id) {
        await _saveToken(user.id, token);
        if (kDebugMode) {
          debugPrint('FCM token registered');
        }
      } else if (kDebugMode) {
        debugPrint('FCM token unavailable during registration');
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen(
        (newToken) async {
          final uid = _boundUid;
          if (uid == null || newToken.isEmpty) return;
          final previousToken = _currentToken;
          if (previousToken != null && previousToken != newToken) {
            await _deleteToken(uid, previousToken);
          }
          await _saveToken(uid, newToken);
        },
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM token registration skipped (${e.runtimeType})');
      }
    }
  }

  Future<void> unregisterBeforeSignOut() async {
    final uid = _boundUid;
    final token = _currentToken;
    _boundUid = null;
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    if (uid != null && token != null && token.isNotEmpty) {
      await _deleteToken(uid, token);
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    _currentToken = token;
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : (kIsWeb ? 'web' : 'android');
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('fcm_tokens')
        .doc(tokenDocId(token))
        .set({
      'uid': uid,
      'token': token,
      'platform': platform,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _deleteToken(String uid, String token) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('fcm_tokens')
          .doc(tokenDocId(token))
          .delete();
      if (_currentToken == token) _currentToken = null;
    } catch (_) {}
  }

  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    await _openedAppSub?.cancel();
    await _tokenRefreshSub?.cancel();
    _foregroundSub = null;
    _openedAppSub = null;
    _tokenRefreshSub = null;
  }
}
