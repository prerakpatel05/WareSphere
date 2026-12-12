import 'package:flutter/foundation.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/services/api_client.dart';

/// Fetches REST API summaries and reports from `/backend` while leaving
/// real-time Firestore listeners intact.
class ApiReportsProvider extends ChangeNotifier {
  final ApiClient _client;

  ApiReportsProvider({ApiClient? client}) : _client = client ?? ApiClient();

  User? _boundUser;
  bool _isDisposed = false;
  bool _isLoading = false;
  String? _error;
  bool _isHealthy = false;
  String? _selectedTaskStatus;

  Map<String, dynamic>? _dashboardSummary;
  Map<String, dynamic>? _lowStockReport;
  Map<String, dynamic>? _taskReport;
  final Map<String, Map<String, dynamic>> _workerPerformances = {};

  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isApiConnected => _isHealthy && _error == null;
  String? get selectedTaskStatus => _selectedTaskStatus;
  Map<String, dynamic>? get dashboardSummary => _dashboardSummary;
  Map<String, dynamic>? get lowStockReport => _lowStockReport;
  Map<String, dynamic>? get taskReport => _taskReport;

  Map<String, dynamic>? performanceForWorker(String uid) =>
      _workerPerformances[uid];

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null || !user.isActive || user.status != AccountStatus.active) {
      if (_boundUser == null &&
          _dashboardSummary == null &&
          _lowStockReport == null &&
          _taskReport == null &&
          _workerPerformances.isEmpty) {
        return;
      }
      _boundUser = null;
      _isHealthy = false;
      _isLoading = false;
      _error = null;
      _selectedTaskStatus = null;
      _dashboardSummary = null;
      _lowStockReport = null;
      _taskReport = null;
      _workerPerformances.clear();
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUser?.id == user.id && _boundUser?.role == user.role) {
      _boundUser = user;
      return;
    }

    _boundUser = user;
    _dashboardSummary = null;
    _lowStockReport = null;
    _taskReport = null;
    _workerPerformances.clear();
    _error = null;
    _isHealthy = false;
  }

  Future<void> loadOverview() async {
    final user = _boundUser;
    if (_isDisposed || user == null) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final health = await _client.fetchHealth();
      _isHealthy = health['status'] == 'ok' || health['status'] == 'degraded';

      if (user.role == UserRole.admin) {
        final results = await Future.wait([
          _client.fetchDashboard(),
          _client.fetchLowStock(limit: 20),
          _client.fetchTaskReport(status: _selectedTaskStatus, limit: 100),
        ]);
        if (_isDisposed || _boundUser?.id != user.id) return;
        _dashboardSummary = results[0];
        _lowStockReport = results[1];
        _taskReport = results[2];
      } else {
        final results = await Future.wait([
          _client.fetchDashboard(),
          _client.fetchLowStock(limit: 20),
          _client.fetchWorkerPerformance(user.id),
        ]);
        if (_isDisposed || _boundUser?.id != user.id) return;
        _dashboardSummary = results[0];
        _lowStockReport = results[1];
        _workerPerformances[user.id] = results[2];
      }
      _error = null;
    } catch (e) {
      if (_isDisposed || _boundUser?.id != user.id) return;
      _isHealthy = false;
      _error = e is ApiException
          ? e.message
          : 'Backend API unreachable (${_client.baseUrl}). Using live Firestore.';
    } finally {
      if (!_isDisposed && _boundUser?.id == user.id) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadTaskReport({String? status}) async {
    final user = _boundUser;
    if (_isDisposed || user == null || user.role != UserRole.admin) return;

    _selectedTaskStatus = status;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final report = await _client.fetchTaskReport(status: status, limit: 100);
      if (_isDisposed || _boundUser?.id != user.id) return;
      _taskReport = report;
      _isHealthy = true;
      _error = null;
    } catch (e) {
      if (_isDisposed || _boundUser?.id != user.id) return;
      _isHealthy = false;
      _error = e is ApiException
          ? e.message
          : 'Failed to load task report from API.';
    } finally {
      if (!_isDisposed && _boundUser?.id == user.id) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadWorkerPerformance(String workerUid) async {
    final user = _boundUser;
    if (_isDisposed || user == null) return;
    if (user.role != UserRole.admin && user.id != workerUid) return;

    try {
      final perf = await _client.fetchWorkerPerformance(workerUid);
      if (_isDisposed || _boundUser?.id != user.id) return;
      _workerPerformances[workerUid] = perf;
      _isHealthy = true;
      notifyListeners();
    } catch (_) {
      // Leave live Firestore stats visible if backend is offline.
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _client.dispose();
    super.dispose();
  }
}
