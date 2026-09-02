import 'package:flutter/foundation.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the worker list with full CRUD support.
class WorkerProvider extends ChangeNotifier {
  List<Worker> _workers = [];
  bool _isLoading = false;
  String? _error;

  List<Worker> get workers => _workers;
  bool get isLoading => _isLoading;
  String? get error => _error;

  int get availableCount => _workers.where((w) => w.status == WorkerStatus.available).length;
  int get busyCount => _workers.where((w) => w.status == WorkerStatus.busy).length;

  Worker? findById(String id) {
    try {
      return _workers.firstWhere((w) => w.id == id);
    } catch (_) {
      return null;
    }
  }

  List<Worker> getSupervisors() =>
      _workers.where((w) => w.role == WorkerRole.supervisor).toList();

  List<Worker> getWorkersBySupervisor(String supervisorId) =>
      _workers.where((w) => w.supervisorId == supervisorId).toList();

  Future<void> loadWorkers() async {
    _isLoading = true;
    notifyListeners();
    try {
      _workers = await DataService.instance.getWorkers();
      _error = null;
    } catch (e) {
      _error = 'Failed to load workers.';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addWorker(Worker worker) async {
    final workers = await DataService.instance.getWorkers();
    workers.add(worker);
    await DataService.instance.saveWorkers(workers);
    await loadWorkers();
  }

  Future<void> updateWorker(Worker updated) async {
    await DataService.instance.updateWorker(updated);
    await loadWorkers();
  }

  Future<void> deleteWorker(String workerId) async {
    final workers = await DataService.instance.getWorkers();
    workers.removeWhere((w) => w.id == workerId);
    await DataService.instance.saveWorkers(workers);
    await loadWorkers();
  }

  Future<void> assignSupervisor(String workerId, String? supervisorId) async {
    final worker = findById(workerId);
    if (worker == null) return;
    final updated = supervisorId != null
        ? worker.copyWith(supervisorId: supervisorId)
        : worker.copyWith(clearSupervisor: true);
    await updateWorker(updated);
  }

  Future<void> updateStatus(String workerId, WorkerStatus status) async {
    final worker = findById(workerId);
    if (worker == null) return;
    await updateWorker(worker.copyWith(status: status));
  }

  /// Creates a new Worker with a generated ID.
  Worker createWorker({
    required String name,
    required String email,
    required String phone,
    required WorkerRole role,
    String? supervisorId,
  }) {
    final now = DateTime.now();
    return Worker(
      id: generateId(),
      name: name,
      email: email,
      phone: phone,
      role: role,
      hireDate: now,
      createdAt: now,
      supervisorId: supervisorId,
    );
  }
}
