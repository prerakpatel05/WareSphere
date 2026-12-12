/// Activity log model — records warehouse audit events in Firestore.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseActivityDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  return DateTime.now();
}

class ActivityLog {
  final String id;
  final String actorUid;
  final String actorId;
  final String actorName;
  final String action; // human-readable description
  final ActivityEntityType entityType;
  final String entityId;
  final String? taskId;
  final String entityName;
  final String? eventType;
  final DateTime timestamp;
  final Map<String, dynamic>? metadata;

  const ActivityLog({
    required this.id,
    String? actorUid,
    required this.actorId,
    required this.actorName,
    required this.action,
    required this.entityType,
    required this.entityId,
    this.taskId,
    required this.entityName,
    this.eventType,
    required this.timestamp,
    this.metadata,
  }) : actorUid = actorUid ?? actorId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'actorUid': actorUid,
        'actorId': actorId,
        'actorName': actorName,
        'action': action,
        'entityType': entityType.name,
        'entityId': entityId,
        if (taskId != null) 'taskId': taskId,
        'entityName': entityName,
        if (eventType != null) 'eventType': eventType,
        'timestamp': timestamp.toIso8601String(),
        'metadata': metadata,
      };

  static ActivityLog fromJson(Map<String, dynamic> json) => ActivityLog(
        id: json['id'] as String,
        actorUid: (json['actorUid'] as String?) ?? (json['actorId'] as String?),
        actorId: (json['actorId'] as String?) ?? (json['actorUid'] as String?) ?? '',
        actorName: (json['actorName'] as String?) ?? 'User',
        action: (json['action'] as String?) ?? '',
        entityType: ActivityEntityType.values.firstWhere(
          (t) => t.name == json['entityType'],
          orElse: () => ActivityEntityType.other,
        ),
        entityId: (json['entityId'] as String?) ?? (json['taskId'] as String?) ?? '',
        taskId: json['taskId'] as String?,
        entityName: (json['entityName'] as String?) ?? '',
        eventType: json['eventType'] as String?,
        timestamp: DateTime.parse(json['timestamp'] as String),
        metadata: json['metadata'] != null
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : null,
      );

  static ActivityLog fromFirestore(String docId, Map<String, dynamic> data) {
    final actorUid = (data['actorUid'] as String?) ?? (data['actorId'] as String?) ?? '';
    final taskId = data['taskId'] as String?;
    final entityId = (data['entityId'] as String?) ?? taskId ?? '';
    return ActivityLog(
      id: (data['id'] as String?) ?? docId,
      actorUid: actorUid,
      actorId: actorUid,
      actorName: (data['actorName'] as String?) ?? 'User',
      action: (data['action'] as String?) ?? '',
      entityType: ActivityEntityType.values.firstWhere(
        (t) => t.name == data['entityType'],
        orElse: () => ActivityEntityType.other,
      ),
      entityId: entityId,
      taskId: taskId,
      entityName: (data['entityName'] as String?) ?? '',
      eventType: data['eventType'] as String?,
      timestamp: _parseActivityDateTime(data['timestamp'] ?? data['createdAt']),
      metadata: data['metadata'] is Map
          ? Map<String, dynamic>.from(data['metadata'] as Map)
          : null,
    );
  }

  /// Payload for an atomic Firestore task activity event write.
  static Map<String, dynamic> taskEventData({
    required String logId,
    required String actorUid,
    required String actorName,
    required String taskId,
    required String taskTitle,
    required String eventType,
    required String action,
    Map<String, dynamic>? metadata,
  }) =>
      {
        'id': logId,
        'actorUid': actorUid,
        'actorId': actorUid,
        'actorName': actorName.trim().isNotEmpty ? actorName.trim() : actorUid,
        'taskId': taskId,
        'entityId': taskId,
        'entityType': ActivityEntityType.task.name,
        'entityName': taskTitle.trim().isNotEmpty ? taskTitle.trim() : taskId,
        'eventType': eventType,
        'action': action,
        if (metadata != null) 'metadata': metadata,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      };
}

enum ActivityEntityType {
  task,
  inventory,
  vehicle,
  worker,
  user,
  zone,
  other,
}
