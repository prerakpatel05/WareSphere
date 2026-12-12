import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// HTTP client for WareSphere's Node.js + Express backend.
/// Uses `WARESPHERE_API_URL` dart-define (defaulting to `http://127.0.0.1:4000`
/// for `adb reverse` USB debugging) and attaches the signed-in user's Firebase ID token.
class ApiClient {
  static const String defaultBaseUrl = String.fromEnvironment(
    'WARESPHERE_API_URL',
    defaultValue: 'http://127.0.0.1:4000',
  );

  final String baseUrl;
  final http.Client _http;
  final Future<String?> Function()? _tokenProvider;
  final Duration timeout;

  ApiClient({
    String? baseUrl,
    http.Client? httpClient,
    Future<String?> Function()? tokenProvider,
    this.timeout = const Duration(seconds: 8),
  })  : baseUrl = _stripTrailingSlash(baseUrl ?? defaultBaseUrl),
        _http = httpClient ?? http.Client(),
        _tokenProvider = tokenProvider;

  static String _stripTrailingSlash(String raw) =>
      raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;

  Future<String?> _getIdToken() async {
    if (_tokenProvider != null) {
      return _tokenProvider!();
    }
    try {
      return await fb_auth.FirebaseAuth.instance.currentUser?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    bool requireAuth = true,
    Map<String, String>? queryParameters,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: (queryParameters == null || queryParameters.isEmpty)
          ? null
          : queryParameters,
    );

    final headers = <String, String>{
      'Accept': 'application/json',
    };

    if (requireAuth) {
      final token = await _getIdToken();
      if (token == null || token.isEmpty) {
        throw const ApiException(401, 'No Firebase ID token available.');
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final response = await _http.get(uri, headers: headers).timeout(timeout);
    Map<String, dynamic> body = {};
    if (response.body.isNotEmpty) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        body = decoded;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }

    final errMsg = (body['error'] as String?) ??
        (body['message'] as String?) ??
        'Request failed (${response.statusCode})';
    throw ApiException(response.statusCode, errMsg);
  }

  Future<Map<String, dynamic>> fetchHealth() =>
      _getJson('/api/health', requireAuth: false);

  Future<Map<String, dynamic>> fetchDashboard() => _getJson('/api/dashboard');

  Future<Map<String, dynamic>> fetchLowStock({
    double multiplier = 1,
    int limit = 50,
  }) =>
      _getJson(
        '/api/inventory/low-stock',
        queryParameters: {
          'multiplier': '$multiplier',
          'limit': '$limit',
        },
      );

  Future<Map<String, dynamic>> fetchWorkerPerformance(String workerUid) =>
      _getJson('/api/workers/${Uri.encodeComponent(workerUid)}/performance');

  Future<Map<String, dynamic>> fetchTaskReport({
    String? status,
    String? priority,
    String? workerId,
    int limit = 100,
  }) {
    final query = <String, String>{'limit': '$limit'};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (priority != null && priority.isNotEmpty) query['priority'] = priority;
    if (workerId != null && workerId.isNotEmpty) query['workerId'] = workerId;
    return _getJson('/api/reports/tasks', queryParameters: query);
  }

  void dispose() {
    _http.close();
  }
}
