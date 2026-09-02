import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the full lifecycle of Tasks (create, read, update, delete, filter).
/// Includes 5-second polling so workers see newly assigned tasks automatically.
class TaskProvider extends ChangeNotifier {
  List<Task> _tasks = [];
  bool _isLoading = false;
  String? _error;
  Timer? _pollingTimer;

  // Active filters
  TaskStatus? _filterStatus;
  TaskPriority? _filterPriority;
  String _searchQuery = '';

  List<Task> get tasks => _applyFilters(_tasks);
  List<Task> get allTasks => _tasks;
  bool get isLoading => _isLoading;
  String? get error => _error;
  TaskStatus? get filterStatus => _filterStatus;
  TaskPriority? get filterPriority => _filterPriority;
  String get searchQuery => _searchQuery;

  int get pendingCount => _tasks.where((t) => t.status == TaskStatus.pending).length;
  int get inProgressCount => _tasks.where((t) => t.status == TaskStatus.inProgress).length;
  int get completedCount => _tasks.where((t) => t.status == TaskStatus.completed).length;
  int get overdueCount => _tasks.where((t) => t.isOverdue).length;

  // ── Polling ──────────────────────────────────────────────────────────────

  /// Start polling the data store every [intervalSeconds] seconds.
  void startPolling({int intervalSeconds = 5}) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(
      Duration(seconds: intervalSeconds),
      (_) => _silentRefresh(),
    );
  }

  /// Stop polling.
  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// Refresh without showing a loading indicator.
  Future<void> _silentRefresh() async {
    try {
      final fresh = await DataService.instance.getTasks();
      if (fresh.length != _tasks.length ||
          fresh.any((t) {
            final old = _tasks.where((o) => o.id == t.id).firstOrNull;
            return old == null || old.status != t.status || old.progressPercent != t.progressPercent;
          })) {
        _tasks = fresh;
        notifyListeners();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  // ── CRUD ─────────────────────────────────────────────────────────────────

  Future<void> loadTasks() async {
    _isLoading = true;
    notifyListeners();
    try {
      _tasks = await DataService.instance.getTasks();
      _error = null;
    } catch (e) {
      _error = 'Failed to load tasks.';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Returns tasks assigned to a specific worker
  List<Task> getTasksForWorker(String workerId) {
    return _tasks
        .where((t) =>
            t.assignedWorkerId == workerId ||
            t.assignedWorkerIds.contains(workerId))
        .toList();
  }

  Future<void> createTask(Task task, {String? actorId, String? actorName}) async {
    await DataService.instance.addTask(task);

    // Create a notification for the assigned worker
    final notification = AppNotification(
      id: generateId(),
      title: 'New Task Assigned',
      body: 'You have been assigned: ${task.title}',
      type: NotificationType.taskAssigned,
      createdAt: DateTime.now(),
      targetUserId: task.assignedWorkerId,
      relatedEntityId: task.id,
      relatedEntityType: 'task',
    );
    await DataService.instance.addNotification(notification);

    // Activity log
    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Created task "${task.title}"',
        entityType: ActivityEntityType.task,
        entityId: task.id,
        entityName: task.title,
        timestamp: DateTime.now(),
      ));
    }

    await loadTasks();
  }

  Future<void> updateTask(Task updated, {String? actorId, String? actorName}) async {
    await DataService.instance.updateTask(updated);

    // Activity log
    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Updated task "${updated.title}" → ${updated.status.name}',
        entityType: ActivityEntityType.task,
        entityId: updated.id,
        entityName: updated.title,
        timestamp: DateTime.now(),
      ));
    }

    await loadTasks();
  }

  Future<void> updateTaskStatus(
    String taskId,
    TaskStatus newStatus, {
    String? actorId,
    String? actorName,
  }) async {
    final task = _tasks.firstWhere((t) => t.id == taskId);
    final updated = task.copyWith(
      status: newStatus,
      completedDate: newStatus == TaskStatus.completed ? DateTime.now() : task.completedDate,
      progressPercent: newStatus == TaskStatus.completed ? 100 : task.progressPercent,
    );
    await updateTask(updated, actorId: actorId, actorName: actorName);
  }

  Future<void> addComment(String taskId, TaskComment comment) async {
    final task = _tasks.firstWhere((t) => t.id == taskId);
    final updatedComments = [...task.comments, comment];
    final updated = task.copyWith(comments: updatedComments);
    await DataService.instance.updateTask(updated);
    await loadTasks();
  }

  Future<void> deleteTask(String taskId, {String? actorId, String? actorName}) async {
    final task = _tasks.firstWhere((t) => t.id == taskId);
    await DataService.instance.deleteTask(taskId);

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Deleted task "${task.title}"',
        entityType: ActivityEntityType.task,
        entityId: taskId,
        entityName: task.title,
        timestamp: DateTime.now(),
      ));
    }

    await loadTasks();
  }

  // ── Filters ──────────────────────────────────────────────────────────────

  void setFilterStatus(TaskStatus? status) {
    _filterStatus = status;
    notifyListeners();
  }

  void setFilterPriority(TaskPriority? priority) {
    _filterPriority = priority;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void clearFilters() {
    _filterStatus = null;
    _filterPriority = null;
    _searchQuery = '';
    notifyListeners();
  }

  List<Task> _applyFilters(List<Task> tasks) {
    return tasks.where((t) {
      if (_filterStatus != null && t.status != _filterStatus) return false;
      if (_filterPriority != null && t.priority != _filterPriority) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!t.title.toLowerCase().contains(q) &&
            !t.description.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        // Overdue first, then by priority desc
        if (a.isOverdue && !b.isOverdue) return -1;
        if (!a.isOverdue && b.isOverdue) return 1;
        return b.priority.index.compareTo(a.priority.index);
      });
  }
}
