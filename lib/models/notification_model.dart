/// Notification model for WareSphere in-app notification / alert system.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseAlertDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  return fallback ?? DateTime.now();
}

DateTime? _parseOptionalAlertDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final bool isRead;
  final DateTime createdAt;
  final DateTime? readAt;
  final String targetUserId; // Recipient Firebase Auth UID
  final String? taskId; // Linked task ID
  final String? relatedEntityId; // e.g. task ID
  final String? relatedEntityType; // 'task', 'inventory', 'vehicle'

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.isRead = false,
    required this.createdAt,
    this.readAt,
    required this.targetUserId,
    this.taskId,
    this.relatedEntityId,
    this.relatedEntityType,
  });

  AppNotification copyWith({
    String? id,
    String? title,
    String? body,
    NotificationType? type,
    bool? isRead,
    DateTime? createdAt,
    DateTime? readAt,
    String? targetUserId,
    String? taskId,
    String? relatedEntityId,
    String? relatedEntityType,
  }) =>
      AppNotification(
        id: id ?? this.id,
        title: title ?? this.title,
        body: body ?? this.body,
        type: type ?? this.type,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt ?? this.createdAt,
        readAt: readAt ?? this.readAt,
        targetUserId: targetUserId ?? this.targetUserId,
        taskId: taskId ?? this.taskId,
        relatedEntityId: relatedEntityId ?? this.relatedEntityId,
        relatedEntityType: relatedEntityType ?? this.relatedEntityType,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type.name,
        'isRead': isRead,
        'createdAt': createdAt.toIso8601String(),
        'readAt': readAt?.toIso8601String(),
        'targetUserId': targetUserId,
        'taskId': taskId,
        'relatedEntityId': relatedEntityId,
        'relatedEntityType': relatedEntityType,
      };

  static AppNotification fromJson(Map<String, dynamic> json) => AppNotification(
        id: json['id'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        type: NotificationType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => NotificationType.info,
        ),
        isRead: json['isRead'] as bool? ?? false,
        createdAt: DateTime.parse(json['createdAt'] as String),
        readAt: _parseOptionalAlertDateTime(json['readAt']),
        targetUserId: (json['targetUserId'] as String?) ?? '',
        taskId: json['taskId'] as String?,
        relatedEntityId: json['relatedEntityId'] as String?,
        relatedEntityType: json['relatedEntityType'] as String?,
      );

  static AppNotification fromFirestore(String docId, Map<String, dynamic> data) {
    final linkedTaskId = (data['taskId'] as String?) ?? (data['relatedEntityId'] as String?);
    return AppNotification(
      id: (data['id'] as String?) ?? docId,
      title: (data['title'] as String?) ?? '',
      body: (data['body'] as String?) ?? '',
      type: NotificationType.values.firstWhere(
        (t) => t.name == data['type'],
        orElse: () => NotificationType.info,
      ),
      isRead: data['isRead'] as bool? ?? false,
      createdAt: _parseAlertDateTime(data['createdAt']),
      readAt: _parseOptionalAlertDateTime(data['readAt']),
      targetUserId: (data['targetUserId'] as String?) ?? '',
      taskId: linkedTaskId,
      relatedEntityId: (data['relatedEntityId'] as String?) ?? linkedTaskId,
      relatedEntityType: (data['relatedEntityType'] as String?) ??
          (linkedTaskId != null ? 'task' : null),
    );
  }

  /// Payload for an atomic Firestore task-assignment alert write.
  static Map<String, dynamic> taskAssignmentAlertData({
    required String alertId,
    required String targetUserId,
    required String taskId,
    required String title,
    required String body,
    String? createdByUserId,
  }) =>
      {
        'id': alertId,
        'targetUserId': targetUserId,
        'title': title,
        'body': body,
        'type': NotificationType.taskAssigned.name,
        'taskId': taskId,
        'relatedEntityId': taskId,
        'relatedEntityType': 'task',
        if (createdByUserId != null && createdByUserId.isNotEmpty)
          'createdByUserId': createdByUserId,
        'isRead': false,
        'readAt': null,
        'createdAt': FieldValue.serverTimestamp(),
      };
}

enum NotificationType {
  taskAssigned,
  taskUpdated,
  taskDeadline,
  lowStock,
  vehicleAlert,
  info,
}
