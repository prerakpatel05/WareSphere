/// Notification model for HarborFlow WMS in-app notification system
library;

class AppNotification {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final bool isRead;
  final DateTime createdAt;
  final String targetUserId; // '' means broadcast to all
  final String? relatedEntityId; // e.g. task ID
  final String? relatedEntityType; // 'task', 'inventory', 'vehicle'

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.isRead = false,
    required this.createdAt,
    required this.targetUserId,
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
    String? targetUserId,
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
        targetUserId: targetUserId ?? this.targetUserId,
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
        'targetUserId': targetUserId,
        'relatedEntityId': relatedEntityId,
        'relatedEntityType': relatedEntityType,
      };

  static AppNotification fromJson(Map<String, dynamic> json) => AppNotification(
        id: json['id'],
        title: json['title'],
        body: json['body'],
        type: NotificationType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => NotificationType.info,
        ),
        isRead: json['isRead'] ?? false,
        createdAt: DateTime.parse(json['createdAt']),
        targetUserId: json['targetUserId'] ?? '',
        relatedEntityId: json['relatedEntityId'],
        relatedEntityType: json['relatedEntityType'],
      );
}

enum NotificationType {
  taskAssigned,
  taskUpdated,
  taskDeadline,
  lowStock,
  vehicleAlert,
  info,
}
