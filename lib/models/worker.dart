/// Worker and Task models for WareSphere WMS
library;

import 'package:cloud_firestore/cloud_firestore.dart';

DateTime? _parseOptionalDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

DateTime _parseRequiredDateTime(dynamic value, {DateTime? fallback}) {
  return _parseOptionalDateTime(value) ?? fallback ?? DateTime.now();
}

// ---------------------------------------------------------------------------
// Worker
// ---------------------------------------------------------------------------

class Worker {
  final String id;
  final String name;
  final String email;
  final String phone;
  final WorkerRole role;
  final WorkerStatus status;
  final List<String> skills;
  final double performanceRating;
  final int tasksCompleted;
  final DateTime hireDate;
  final DateTime createdAt;
  /// ID of the supervisor assigned to this worker (optional)
  final String? supervisorId;

  const Worker({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.status = WorkerStatus.available,
    this.skills = const [],
    this.performanceRating = 0.0,
    this.tasksCompleted = 0,
    required this.hireDate,
    required this.createdAt,
    this.supervisorId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role.name,
        'status': status.name,
        'skills': skills,
        'performanceRating': performanceRating,
        'tasksCompleted': tasksCompleted,
        'hireDate': hireDate.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'supervisorId': supervisorId,
      };

  static Worker fromJson(Map<String, dynamic> json) => Worker(
        id: json['id'],
        name: json['name'],
        email: json['email'],
        phone: json['phone'],
        role: WorkerRole.values.firstWhere((r) => r.name == json['role']),
        status: WorkerStatus.values.firstWhere((s) => s.name == json['status']),
        skills: List<String>.from(json['skills'] ?? []),
        performanceRating: json['performanceRating']?.toDouble() ?? 0.0,
        tasksCompleted: json['tasksCompleted'] ?? 0,
        hireDate: DateTime.parse(json['hireDate']),
        createdAt: DateTime.parse(json['createdAt']),
        supervisorId: json['supervisorId'],
      );

  Worker copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    WorkerRole? role,
    WorkerStatus? status,
    List<String>? skills,
    double? performanceRating,
    int? tasksCompleted,
    DateTime? hireDate,
    DateTime? createdAt,
    String? supervisorId,
    bool clearSupervisor = false,
  }) =>
      Worker(
        id: id ?? this.id,
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        role: role ?? this.role,
        status: status ?? this.status,
        skills: skills ?? this.skills,
        performanceRating: performanceRating ?? this.performanceRating,
        tasksCompleted: tasksCompleted ?? this.tasksCompleted,
        hireDate: hireDate ?? this.hireDate,
        createdAt: createdAt ?? this.createdAt,
        supervisorId: clearSupervisor ? null : (supervisorId ?? this.supervisorId),
      );
}

// ---------------------------------------------------------------------------
// TaskComment — chat-style comment inside a task
// ---------------------------------------------------------------------------

class TaskComment {
  final String id;
  final String authorId;
  final String authorName;
  final String message;
  final DateTime createdAt;

  const TaskComment({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.message,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'authorId': authorId,
        'authorName': authorName,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
      };

  static TaskComment fromJson(Map<String, dynamic> json) => TaskComment(
        id: json['id'],
        authorId: json['authorId'],
        authorName: json['authorName'],
        message: json['message'],
        createdAt: DateTime.parse(json['createdAt']),
      );

  Map<String, dynamic> toFirestoreCreate() => {
        'id': id,
        'authorId': authorId,
        'authorName': authorName,
        'message': message,
        'createdAt': FieldValue.serverTimestamp(),
      };

  static TaskComment fromFirestore(String id, Map<String, dynamic> data) =>
      TaskComment(
        id: (data['id'] as String?) ?? id,
        authorId: (data['authorId'] as String?) ?? '',
        authorName: (data['authorName'] as String?) ?? 'User',
        message: (data['message'] as String?) ?? '',
        createdAt: _parseRequiredDateTime(data['createdAt']),
      );
}

// ---------------------------------------------------------------------------
// Task
// ---------------------------------------------------------------------------

class Task {
  final String id;
  final String title;
  final String description;
  final TaskType type;
  final TaskPriority priority;
  final TaskStatus status;

  /// Primary assigned worker UID (kept for backwards compatibility)
  final String assignedWorkerId;

  /// Assigned worker Firebase Auth UIDs
  final List<String> assignedWorkerIds;

  final DateTime dueDate;
  final DateTime? completedDate;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? createdByUserId;

  /// 0–100 progress percentage
  final int progressPercent;

  /// Inline chat / comments (legacy local cache; Firestore uses subcollection)
  final List<TaskComment> comments;

  const Task({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.priority,
    this.status = TaskStatus.pending,
    required this.assignedWorkerId,
    List<String>? assignedWorkerIds,
    required this.dueDate,
    this.completedDate,
    this.notes,
    required this.createdAt,
    this.updatedAt,
    this.createdByUserId,
    this.progressPercent = 0,
    this.comments = const [],
  }) : assignedWorkerIds =
            assignedWorkerIds ?? const [];

  bool get isOverdue =>
      status != TaskStatus.completed &&
      status != TaskStatus.cancelled &&
      DateTime.now().isAfter(dueDate);

  bool isDueOn(DateTime date) {
    if (status == TaskStatus.completed || status == TaskStatus.cancelled) {
      return false;
    }
    final localDue = dueDate.toLocal();
    final ref = date.toLocal();
    return localDue.year == ref.year &&
        localDue.month == ref.month &&
        localDue.day == ref.day;
  }

  Task copyWith({
    String? id,
    String? title,
    String? description,
    TaskType? type,
    TaskPriority? priority,
    TaskStatus? status,
    String? assignedWorkerId,
    List<String>? assignedWorkerIds,
    DateTime? dueDate,
    DateTime? completedDate,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdByUserId,
    int? progressPercent,
    List<TaskComment>? comments,
  }) =>
      Task(
        id: id ?? this.id,
        title: title ?? this.title,
        description: description ?? this.description,
        type: type ?? this.type,
        priority: priority ?? this.priority,
        status: status ?? this.status,
        assignedWorkerId: assignedWorkerId ?? this.assignedWorkerId,
        assignedWorkerIds: assignedWorkerIds ?? this.assignedWorkerIds,
        dueDate: dueDate ?? this.dueDate,
        completedDate: completedDate ?? this.completedDate,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        createdByUserId: createdByUserId ?? this.createdByUserId,
        progressPercent: progressPercent ?? this.progressPercent,
        comments: comments ?? this.comments,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'type': type.name,
        'priority': priority.name,
        'status': status.name,
        'assignedWorkerId': assignedWorkerId,
        'assignedWorkerIds': assignedWorkerIds,
        'dueDate': dueDate.toIso8601String(),
        'completedDate': completedDate?.toIso8601String(),
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'createdByUserId': createdByUserId,
        'progressPercent': progressPercent,
        'comments': comments.map((c) => c.toJson()).toList(),
      };

  static Task fromJson(Map<String, dynamic> json) => Task(
        id: json['id'],
        title: json['title'],
        description: json['description'],
        type: TaskType.values.firstWhere((t) => t.name == json['type']),
        priority:
            TaskPriority.values.firstWhere((p) => p.name == json['priority']),
        status: TaskStatus.values.firstWhere((s) => s.name == json['status']),
        assignedWorkerId: json['assignedWorkerId'],
        assignedWorkerIds:
            List<String>.from(json['assignedWorkerIds'] ?? []),
        dueDate: DateTime.parse(json['dueDate']),
        completedDate: json['completedDate'] != null
            ? DateTime.parse(json['completedDate'])
            : null,
        notes: json['notes'],
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: _parseOptionalDateTime(json['updatedAt']),
        createdByUserId: json['createdByUserId'],
        progressPercent: json['progressPercent'] ?? 0,
        comments: (json['comments'] as List<dynamic>? ?? [])
            .map((c) => TaskComment.fromJson(c as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toFirestoreCreate({String? actorUid}) {
    final ids = <String>{
      ...assignedWorkerIds.where((id) => id.trim().isNotEmpty),
      if (assignedWorkerId.trim().isNotEmpty) assignedWorkerId.trim(),
    }.toList();
    final primaryId = assignedWorkerId.trim().isNotEmpty
        ? assignedWorkerId.trim()
        : (ids.isNotEmpty ? ids.first : '');

    return {
      'id': id,
      'title': title,
      'description': description,
      'type': type.name,
      'priority': priority.name,
      'status': status.name,
      'assignedWorkerId': primaryId,
      'assignedWorkerIds': ids,
      'dueDate': Timestamp.fromDate(dueDate),
      if (completedDate != null)
        'completedDate': Timestamp.fromDate(completedDate!),
      if (notes != null) 'notes': notes,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdByUserId': createdByUserId ?? actorUid,
      'progressPercent': progressPercent,
    };
  }

  Map<String, dynamic> toFirestoreAdminUpdate() {
    final ids = <String>{
      ...assignedWorkerIds.where((id) => id.trim().isNotEmpty),
      if (assignedWorkerId.trim().isNotEmpty) assignedWorkerId.trim(),
    }.toList();
    final primaryId = assignedWorkerId.trim().isNotEmpty
        ? assignedWorkerId.trim()
        : (ids.isNotEmpty ? ids.first : '');

    return {
      'title': title,
      'description': description,
      'type': type.name,
      'priority': priority.name,
      'status': status.name,
      'assignedWorkerId': primaryId,
      'assignedWorkerIds': ids,
      'dueDate': Timestamp.fromDate(dueDate),
      'notes': notes,
      'progressPercent': progressPercent,
      if (status == TaskStatus.completed && completedDate == null)
        'completedDate': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static Task fromFirestore(String docId, Map<String, dynamic> data) {
    final rawIds = (data['assignedWorkerIds'] as List<dynamic>? ?? [])
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();
    final primaryRaw = data['assignedWorkerId'];
    final primaryId = (primaryRaw is String && primaryRaw.isNotEmpty)
        ? primaryRaw
        : (rawIds.isNotEmpty ? rawIds.first : '');
    final mergedIds = <String>{
      ...rawIds,
      if (primaryId.isNotEmpty) primaryId,
    }.toList();

    return Task(
      id: (data['id'] as String?) ?? docId,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      type: TaskType.values.firstWhere(
        (t) => t.name == data['type'],
        orElse: () => TaskType.pick,
      ),
      priority: TaskPriority.values.firstWhere(
        (p) => p.name == data['priority'],
        orElse: () => TaskPriority.medium,
      ),
      status: TaskStatus.values.firstWhere(
        (s) => s.name == data['status'],
        orElse: () => TaskStatus.pending,
      ),
      assignedWorkerId: primaryId,
      assignedWorkerIds: mergedIds,
      dueDate: _parseRequiredDateTime(data['dueDate']),
      completedDate: _parseOptionalDateTime(data['completedDate']),
      notes: data['notes'] as String?,
      createdAt: _parseRequiredDateTime(data['createdAt']),
      updatedAt: _parseOptionalDateTime(data['updatedAt']),
      createdByUserId: data['createdByUserId'] as String?,
      progressPercent: (data['progressPercent'] as num?)?.toInt() ?? 0,
      comments: const [],
    );
  }
}

// ---------------------------------------------------------------------------
// Enums
// ---------------------------------------------------------------------------

enum WorkerRole { picker, packer, loader, forkliftOperator, supervisor, auditor }

enum WorkerStatus { available, busy, onBreak, offDuty }

enum TaskType { pick, pack, load, unload, audit, maintenance, cleaning }

enum TaskPriority { low, medium, high, urgent }

enum TaskStatus { pending, inProgress, completed, cancelled }