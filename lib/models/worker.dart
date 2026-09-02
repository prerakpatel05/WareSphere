/// Worker and Task models for WareSphere WMS
library;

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

  /// Primary assigned worker ID (kept for backwards compatibility)
  final String assignedWorkerId;

  /// Additional assignees (can include assignedWorkerId)
  final List<String> assignedWorkerIds;

  final DateTime dueDate;
  final DateTime? completedDate;
  final String? notes;
  final DateTime createdAt;
  final String? createdByUserId;

  /// 0–100 progress percentage
  final int progressPercent;

  /// Inline chat / comments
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
    this.createdByUserId,
    this.progressPercent = 0,
    this.comments = const [],
  }) : assignedWorkerIds =
            assignedWorkerIds ?? const [];

  bool get isOverdue =>
      status != TaskStatus.completed && DateTime.now().isAfter(dueDate);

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
        createdByUserId: json['createdByUserId'],
        progressPercent: json['progressPercent'] ?? 0,
        comments: (json['comments'] as List<dynamic>? ?? [])
            .map((c) => TaskComment.fromJson(c as Map<String, dynamic>))
            .toList(),
      );
}

// ---------------------------------------------------------------------------
// Enums
// ---------------------------------------------------------------------------

enum WorkerRole { picker, packer, loader, forkliftOperator, supervisor, auditor }

enum WorkerStatus { available, busy, onBreak, offDuty }

enum TaskType { pick, pack, load, unload, audit, maintenance, cleaning }

enum TaskPriority { low, medium, high, urgent }

enum TaskStatus { pending, inProgress, completed, cancelled }