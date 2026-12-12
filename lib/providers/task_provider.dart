import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/activity_log.dart';
import 'package:waresphere/models/notification_model.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/models/worker.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:waresphere/utils/helpers.dart';

/// Manages the lifecycle of Tasks via Firestore real-time streams.
/// - Admins stream all tasks and active Firestore workers.
/// - Workers stream only tasks where `assignedWorkerIds` contains their UID.
class TaskProvider extends ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  TaskProvider({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  List<Task> _tasks = [];
  List<User> _assignableWorkers = [];
  bool _isLoading = false;
  String? _error;

  String? _boundUserId;
  String? _boundUserName;
  UserRole? _boundRole;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tasksSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _workersSub;
  bool _isDisposed = false;

  // Active filters
  TaskStatus? _filterStatus;
  TaskPriority? _filterPriority;
  String _searchQuery = '';

  List<Task> get tasks => _applyFilters(_tasks);
  List<Task> get allTasks => _tasks;
  List<User> get assignableWorkers => _assignableWorkers;
  bool get isLoading => _isLoading;
  String? get error => _error;
  TaskStatus? get filterStatus => _filterStatus;
  TaskPriority? get filterPriority => _filterPriority;
  String get searchQuery => _searchQuery;

  int get pendingCount => _tasks.where((t) => t.status == TaskStatus.pending).length;
  int get inProgressCount => _tasks.where((t) => t.status == TaskStatus.inProgress).length;
  int get completedCount => _tasks.where((t) => t.status == TaskStatus.completed).length;
  int get overdueCount => _tasks.where((t) => t.isOverdue).length;

  /// Count of completed tasks whose completion timestamp falls on today's local date.
  int get completedTodayCount => completedTodayCountAt();

  int completedTodayCountAt([DateTime? now]) {
    final ref = (now ?? DateTime.now()).toLocal();
    return _tasks.where((t) {
      if (t.status != TaskStatus.completed) return false;
      final completed = t.completedDate;
      if (completed == null) return false;
      final localCompleted = completed.toLocal();
      return localCompleted.year == ref.year &&
          localCompleted.month == ref.month &&
          localCompleted.day == ref.day;
    }).length;
  }

  // ── Stream Binding ───────────────────────────────────────────────────────

  /// Binds Firestore task & active-worker streams to the signed-in [user].
  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null) {
      if (_boundUserId == null && _tasks.isEmpty && _assignableWorkers.isEmpty) {
        return;
      }
      _cancelSubscriptions();
      _boundUserId = null;
      _boundUserName = null;
      _boundRole = null;
      _tasks = [];
      _assignableWorkers = [];
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUserId == user.id && _boundRole == user.role && _tasksSub != null) {
      _boundUserName = user.name;
      return;
    }

    _cancelSubscriptions();
    _boundUserId = user.id;
    _boundUserName = user.name;
    _boundRole = user.role;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    _subscribeTasks(user);
    if (user.role == UserRole.admin) {
      _subscribeActiveWorkers();
    } else {
      _assignableWorkers = [];
    }
  }

  void _subscribeTasks(User user) {
    final Query<Map<String, dynamic>> query = user.role == UserRole.admin
        ? _firestore.collection('tasks').orderBy('createdAt', descending: true)
        : _firestore
            .collection('tasks')
            .where('assignedWorkerIds', arrayContains: user.id);

    _tasksSub = query.snapshots().listen(
      (snap) {
        if (_isDisposed) return;
        final list = snap.docs
            .map((doc) => Task.fromFirestore(doc.id, doc.data()))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _tasks = list;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        if (_isDisposed) return;
        _isLoading = false;
        _error = 'Failed to stream tasks.';
        notifyListeners();
      },
    );
  }

  void _subscribeActiveWorkers() {
    _workersSub = _firestore
        .collection('users')
        .where('role', isEqualTo: 'worker')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .listen(
      (snap) {
        if (_isDisposed) return;
        final workers = <User>[];
        for (final doc in snap.docs) {
          try {
            workers.add(User.fromFirestore(doc.id, doc.data()));
          } catch (_) {
            // Skip malformed inactive/invalid user docs
          }
        }
        workers.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _assignableWorkers = workers;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed) return;
        _assignableWorkers = [];
        notifyListeners();
      },
    );
  }

  void _cancelSubscriptions() {
    _tasksSub?.cancel();
    _tasksSub = null;
    _workersSub?.cancel();
    _workersSub = null;
  }

  /// Kept for caller compatibility — Firestore snapshots update in real time.
  void startPolling({int intervalSeconds = 5}) {}

  /// Kept for caller compatibility.
  void stopPolling() {}

  @override
  void dispose() {
    _isDisposed = true;
    _cancelSubscriptions();
    super.dispose();
  }

  // ── Queries & Helpers ────────────────────────────────────────────────────

  Future<void> loadTasks() async {
    if (_isDisposed || _boundUserId == null || _boundRole == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      final Query<Map<String, dynamic>> query = _boundRole == UserRole.admin
          ? _firestore.collection('tasks').orderBy('createdAt', descending: true)
          : _firestore
              .collection('tasks')
              .where('assignedWorkerIds', arrayContains: _boundUserId);
      final snap = await query.get();
      if (_isDisposed) return;
      _tasks = snap.docs
          .map((doc) => Task.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      if (_boundRole == UserRole.admin) {
        final wSnap = await _firestore
            .collection('users')
            .where('role', isEqualTo: 'worker')
            .where('isActive', isEqualTo: true)
            .get();
        if (_isDisposed) return;
        final workers = <User>[];
        for (final doc in wSnap.docs) {
          try {
            workers.add(User.fromFirestore(doc.id, doc.data()));
          } catch (_) {}
        }
        workers.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _assignableWorkers = workers;
      }
      _error = null;
    } catch (_) {
      _error = 'Failed to load tasks.';
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  /// Returns tasks assigned to a specific worker UID.
  List<Task> getTasksForWorker(String workerId) {
    return allTasks
        .where((t) =>
            t.assignedWorkerIds.contains(workerId) ||
            t.assignedWorkerId == workerId)
        .toList();
  }

  /// Resolves display name(s) for a task's assigned Firestore worker(s).
  String? assigneeNameFor(Task task, {String? fallbackName}) {
    final ids = task.assignedWorkerIds.isNotEmpty
        ? task.assignedWorkerIds
        : (task.assignedWorkerId.isNotEmpty ? [task.assignedWorkerId] : <String>[]);
    if (ids.isEmpty) return fallbackName;

    final names = ids.map((id) {
      final user = _assignableWorkers.where((w) => w.id == id).firstOrNull;
      return user?.name;
    }).whereType<String>().toList();

    if (names.isNotEmpty) return names.join(', ');
    return fallbackName;
  }

  // ── CRUD ─────────────────────────────────────────────────────────────────

  static Set<String> effectiveAssigneeIds(Task task) => {
        ...task.assignedWorkerIds
            .map((id) => id.trim())
            .where((id) => id.isNotEmpty),
        if (task.assignedWorkerId.trim().isNotEmpty)
          task.assignedWorkerId.trim(),
      };

  static Set<String> extractAssigneeIdsFromData(Map<String, dynamic> data) {
    final ids = <String>{};
    final rawList = data['assignedWorkerIds'];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is String && item.trim().isNotEmpty) {
          ids.add(item.trim());
        }
      }
    }
    final primary = data['assignedWorkerId'];
    if (primary is String && primary.trim().isNotEmpty) {
      ids.add(primary.trim());
    }
    return ids;
  }

  /// Computes which worker UIDs are newly assigned compared to [previousIds].
  static Set<String> newlyAssignedWorkerIds({
    required Iterable<String> previousIds,
    required Task updated,
  }) {
    final prev = previousIds.map((id) => id.trim()).where((id) => id.isNotEmpty).toSet();
    return effectiveAssigneeIds(updated).difference(prev);
  }

  String _formatAssigneeLabel(Iterable<String> uids) {
    final names = uids.map((uid) {
      final w = _assignableWorkers.where((u) => u.id == uid).firstOrNull;
      return w?.name ?? uid;
    }).toList();
    return names.join(', ');
  }

  Future<void> createTask(Task task, {String? actorId, String? actorName}) async {
    final effectiveActorId = actorId ?? _boundUserId;
    final effectiveActorName = actorName ?? _boundUserName ?? effectiveActorId ?? 'Admin';
    final taskRef = _firestore.collection('tasks').doc(task.id);
    final assigneeIds = effectiveAssigneeIds(task);

    final batch = _firestore.batch();
    batch.set(taskRef, task.toFirestoreCreate(actorUid: effectiveActorId));
    for (final workerUid in assigneeIds) {
      final alertRef = _firestore.collection('alerts').doc();
      batch.set(
        alertRef,
        AppNotification.taskAssignmentAlertData(
          alertId: alertRef.id,
          targetUserId: workerUid,
          taskId: task.id,
          title: 'New Task Assigned',
          body: 'You have been assigned: ${task.title}',
          createdByUserId: effectiveActorId,
        ),
      );
    }
    if (effectiveActorId != null && assigneeIds.isNotEmpty) {
      final logRef = _firestore.collection('activity_logs').doc();
      final assigneeLabel = _formatAssigneeLabel(assigneeIds);
      batch.set(
        logRef,
        ActivityLog.taskEventData(
          logId: logRef.id,
          actorUid: effectiveActorId,
          actorName: effectiveActorName,
          taskId: task.id,
          taskTitle: task.title,
          eventType: 'task_assigned',
          action: 'Assigned task "${task.title}" to $assigneeLabel',
          metadata: {'assignedWorkerIds': assigneeIds.toList()},
        ),
      );
    }
    await batch.commit();
  }

  Future<void> updateTask(Task updated, {String? actorId, String? actorName}) async {
    final docRef = _firestore.collection('tasks').doc(updated.id);
    final effectiveActorId = actorId ?? _boundUserId;
    final effectiveActorName = actorName ?? _boundUserName ?? effectiveActorId ?? 'User';

    if (_boundRole == UserRole.admin) {
      final nextAssignees = effectiveAssigneeIds(updated);

      await _firestore.runTransaction((tx) async {
        final snap = await tx.get(docRef);
        final previousData = snap.data() ?? const <String, dynamic>{};
        final previousAssignees = extractAssigneeIdsFromData(previousData);
        final previousStatus = previousData['status'] as String?;
        final newlyAssigned = nextAssignees.difference(previousAssignees);
        final assigneesChanged =
            previousAssignees.length != nextAssignees.length ||
                !previousAssignees.containsAll(nextAssignees);

        tx.update(docRef, updated.toFirestoreAdminUpdate());
        for (final workerUid in newlyAssigned) {
          final alertRef = _firestore.collection('alerts').doc();
          tx.set(
            alertRef,
            AppNotification.taskAssignmentAlertData(
              alertId: alertRef.id,
              targetUserId: workerUid,
              taskId: updated.id,
              title: 'Task Assigned',
              body: 'You have been assigned: ${updated.title}',
              createdByUserId: effectiveActorId,
            ),
          );
        }

        if (effectiveActorId != null && assigneesChanged && nextAssignees.isNotEmpty) {
          final logRef = _firestore.collection('activity_logs').doc();
          final assigneeLabel = _formatAssigneeLabel(nextAssignees);
          tx.set(
            logRef,
            ActivityLog.taskEventData(
              logId: logRef.id,
              actorUid: effectiveActorId,
              actorName: effectiveActorName,
              taskId: updated.id,
              taskTitle: updated.title,
              eventType: 'task_reassigned',
              action: 'Reassigned task "${updated.title}" to $assigneeLabel',
              metadata: {
                'previousWorkerIds': previousAssignees.toList(),
                'assignedWorkerIds': nextAssignees.toList(),
              },
            ),
          );
        }

        if (effectiveActorId != null &&
            updated.status == TaskStatus.completed &&
            previousStatus != TaskStatus.completed.name) {
          final logRef = _firestore.collection('activity_logs').doc();
          tx.set(
            logRef,
            ActivityLog.taskEventData(
              logId: logRef.id,
              actorUid: effectiveActorId,
              actorName: effectiveActorName,
              taskId: updated.id,
              taskTitle: updated.title,
              eventType: 'task_completed',
              action: 'Completed task "${updated.title}"',
            ),
          );
        }
      });
    } else {
      await _firestore.runTransaction((tx) async {
        final snap = await tx.get(docRef);
        final previousData = snap.data() ?? const <String, dynamic>{};
        final previousStatus = previousData['status'] as String?;
        final taskTitle = (previousData['title'] as String?) ?? updated.title;

        tx.update(docRef, {
          'progressPercent': updated.progressPercent.clamp(0, 100),
          'status': updated.status.name,
          if (updated.status == TaskStatus.completed)
            'completedDate': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        if (effectiveActorId != null &&
            updated.status == TaskStatus.completed &&
            previousStatus != TaskStatus.completed.name) {
          final logRef = _firestore.collection('activity_logs').doc();
          tx.set(
            logRef,
            ActivityLog.taskEventData(
              logId: logRef.id,
              actorUid: effectiveActorId,
              actorName: effectiveActorName,
              taskId: updated.id,
              taskTitle: taskTitle,
              eventType: 'task_completed',
              action: 'Completed task "$taskTitle"',
            ),
          );
        }
      });
    }
  }

  Future<void> updateTaskProgress(
    String taskId,
    int progressPercent, {
    String? actorId,
    String? actorName,
  }) async {
    final clamped = progressPercent.clamp(0, 100);
    await _firestore.collection('tasks').doc(taskId).update({
      'progressPercent': clamped,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (actorId != null && actorName != null) {
      final task = _tasks.where((t) => t.id == taskId).firstOrNull;
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Updated progress on "${task?.title ?? taskId}" → $clamped%',
        entityType: ActivityEntityType.task,
        entityId: taskId,
        entityName: task?.title ?? taskId,
        timestamp: DateTime.now(),
      ));
    }
  }

  Future<void> updateTaskStatus(
    String taskId,
    TaskStatus newStatus, {
    String? actorId,
    String? actorName,
  }) async {
    final task = _tasks.where((t) => t.id == taskId).firstOrNull;
    final effectiveActorId = actorId ?? _boundUserId;
    final effectiveActorName = actorName ?? _boundUserName ?? effectiveActorId ?? 'User';
    final taskRef = _firestore.collection('tasks').doc(taskId);

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(taskRef);
      final data = snap.data() ?? const <String, dynamic>{};
      final previousStatus = data['status'] as String?;
      final taskTitle = (data['title'] as String?) ?? task?.title ?? taskId;

      tx.update(taskRef, {
        'status': newStatus.name,
        'updatedAt': FieldValue.serverTimestamp(),
        if (newStatus == TaskStatus.completed) ...{
          'progressPercent': 100,
          'completedDate': FieldValue.serverTimestamp(),
        },
      });

      if (effectiveActorId != null &&
          newStatus == TaskStatus.completed &&
          previousStatus != TaskStatus.completed.name) {
        final logRef = _firestore.collection('activity_logs').doc();
        tx.set(
          logRef,
          ActivityLog.taskEventData(
            logId: logRef.id,
            actorUid: effectiveActorId,
            actorName: effectiveActorName,
            taskId: taskId,
            taskTitle: taskTitle,
            eventType: 'task_completed',
            action: 'Completed task "$taskTitle"',
          ),
        );
      }
    });
  }

  // ── Comments Subcollection ───────────────────────────────────────────────

  Stream<List<TaskComment>> watchComments(String taskId) {
    return _firestore
        .collection('tasks')
        .doc(taskId)
        .collection('comments')
        .orderBy('createdAt')
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => TaskComment.fromFirestore(doc.id, doc.data()))
            .toList());
  }

  Future<void> addComment(String taskId, TaskComment comment) async {
    await _firestore
        .collection('tasks')
        .doc(taskId)
        .collection('comments')
        .doc(comment.id)
        .set(comment.toFirestoreCreate());
  }

  Future<void> deleteTask(String taskId, {String? actorId, String? actorName}) async {
    final task = _tasks.where((t) => t.id == taskId).firstOrNull;
    final taskRef = _firestore.collection('tasks').doc(taskId);
    final commentsSnap = await taskRef.collection('comments').get();

    final batch = _firestore.batch();
    for (final doc in commentsSnap.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(taskRef);
    await batch.commit();

    if (actorId != null && actorName != null) {
      await DataService.instance.addActivityLog(ActivityLog(
        id: generateId(),
        actorId: actorId,
        actorName: actorName,
        action: 'Deleted task "${task?.title ?? taskId}"',
        entityType: ActivityEntityType.task,
        entityId: taskId,
        entityName: task?.title ?? taskId,
        timestamp: DateTime.now(),
      ));
    }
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
