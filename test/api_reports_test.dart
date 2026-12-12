import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/providers/api_reports_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/task_provider.dart';
import 'package:waresphere/providers/worker_provider.dart';
import 'package:waresphere/screens/analytics_screen.dart';
import 'package:waresphere/services/api_client.dart';

class _StubTaskProvider extends TaskProvider {
  @override
  List<Task> get allTasks => const [];
  @override
  bool get isLoading => false;
  @override
  Future<void> loadTasks() async {}
}

class _StubInventoryProvider extends InventoryProvider {
  @override
  List<Product> get allProducts => const [];
  @override
  Future<void> loadProducts() async {}
}

class _StubWorkerProvider extends WorkerProvider {
  @override
  List<Worker> get workers => const [];
  @override
  Future<void> loadWorkers() async {}
}

void main() {
  final adminUser = User(
    id: 'admin1',
    email: 'admin@waresphere.test',
    name: 'Alice Admin',
    role: UserRole.admin,
    status: AccountStatus.active,
    isActive: true,
    createdAt: DateTime(2026, 12, 11),
  );

  test('ApiClient sends Bearer token and parses REST endpoints & errors', () async {
    final seenPaths = <String>[];
    String? seenAuth;

    final mockHttp = MockClient((req) async {
      seenPaths.add(req.url.path + (req.url.hasQuery ? '?${req.url.query}' : ''));
      seenAuth = req.headers['Authorization'];

      if (req.url.path == '/api/health') {
        return http.Response(jsonEncode({'status': 'ok', 'firebaseInitialized': true}), 200);
      }
      if (req.url.path == '/api/reports/tasks') {
        if (req.url.queryParameters['status'] == 'forbidden') {
          return http.Response(jsonEncode({'error': 'Insufficient permissions'}), 403);
        }
        return http.Response(
          jsonEncode({
            'summary': {'total': 2, 'completed': 1, 'overdue': 0, 'completionRate': 50},
            'items': [
              {'id': 't1', 'title': 'Unload Bay 1', 'status': 'pending'},
            ],
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'ok': true}), 200);
    });

    final client = ApiClient(
      baseUrl: 'http://127.0.0.1:4000/',
      httpClient: mockHttp,
      tokenProvider: () async => 'firebase-id-token-123',
    );

    final health = await client.fetchHealth();
    expect(health['status'], 'ok');
    expect(seenAuth, isNull);

    final report = await client.fetchTaskReport(status: 'pending', limit: 25);
    expect(seenAuth, 'Bearer firebase-id-token-123');
    expect(seenPaths.last, '/api/reports/tasks?limit=25&status=pending');
    expect((report['items'] as List).length, 1);

    await expectLater(
      () => client.fetchTaskReport(status: 'forbidden'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403)),
    );

    client.dispose();
  });

  testWidgets('AnalyticsScreen displays API task & low-stock reports and filters via API', (tester) async {
    final requestedUrls = <String>[];
    final mockHttp = MockClient((req) async {
      requestedUrls.add('${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''}');
      if (req.url.path == '/api/health') {
        return http.Response(jsonEncode({'status': 'ok'}), 200);
      }
      if (req.url.path == '/api/dashboard') {
        return http.Response(jsonEncode({'role': 'admin', 'summary': {}}), 200);
      }
      if (req.url.path == '/api/inventory/low-stock') {
        return http.Response(
          jsonEncode({
            'totalLowStock': 1,
            'items': [
              {'id': 'p1', 'name': 'Steel Bolts', 'sku': 'SB-1', 'quantity': 2, 'minStockLevel': 10},
            ],
          }),
          200,
        );
      }
      if (req.url.path == '/api/reports/tasks') {
        final status = req.url.queryParameters['status'];
        if (status == 'pending') {
          return http.Response(
            jsonEncode({
              'summary': {'total': 1, 'overdue': 1, 'completionRate': 0},
              'items': [
                {'id': 't1', 'title': 'Pending Audit', 'status': 'pending'},
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'summary': {'total': 3, 'overdue': 1, 'completionRate': 33.3},
            'items': [
              {'id': 't1', 'title': 'All Tasks Sample', 'status': 'completed'},
            ],
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final client = ApiClient(
      baseUrl: 'http://127.0.0.1:4000',
      httpClient: mockHttp,
      tokenProvider: () async => 'admin-jwt',
    );
    final apiProv = ApiReportsProvider(client: client)..bindAuth(adminUser);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>(create: (_) => _StubTaskProvider()),
          ChangeNotifierProvider<InventoryProvider>(create: (_) => _StubInventoryProvider()),
          ChangeNotifierProvider<WorkerProvider>(create: (_) => _StubWorkerProvider()),
          ChangeNotifierProvider<ApiReportsProvider>.value(value: apiProv),
        ],
        child: const MaterialApp(home: AnalyticsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Backend REST API Reports'), findsOneWidget);
    expect(find.textContaining('Tasks Report (3 matching'), findsOneWidget);
    expect(find.text('All Tasks Sample'), findsOneWidget);
    expect(find.textContaining('Steel Bolts: 2 left'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Pending'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
    await tester.pumpAndSettle();

    expect(requestedUrls, contains('/api/reports/tasks?limit=100&status=pending'));
    expect(find.text('Pending Audit'), findsOneWidget);

    // Clearing auth clears cached API reports
    apiProv.bindAuth(null);
    await tester.pump();
    expect(apiProv.taskReport, isNull);
    expect(apiProv.lowStockReport, isNull);

    apiProv.dispose();
  });
}
