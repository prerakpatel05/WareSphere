/// Activity log model â€” records every significant action in HarborFlow WMS
library;

class ActivityLog {
  final String id;
  final String actorId;
  final String actorName;
  final String action; // human-readable description
  final ActivityEntityType entityType;
  final String entityId;
  final String entityName;
  final DateTime timestamp;
  final Map<String, dynamic>? metadata; // extra context (old value, new value)

  const ActivityLog({
    required this.id,
    required this.actorId,
    required this.actorName,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.entityName,
    required this.timestamp,
    this.metadata,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'actorId': actorId,
        'actorName': actorName,
        'action': action,
        'entityType': entityType.name,
        'entityId': entityId,
        'entityName': entityName,
        'timestamp': timestamp.toIso8601String(),
        'metadata': metadata,
      };

  static ActivityLog fromJson(Map<String, dynamic> json) => ActivityLog(
        id: json['id'],
        actorId: json['actorId'],
        actorName: json['actorName'],
        action: json['action'],
        entityType: ActivityEntityType.values.firstWhere(
          (t) => t.name == json['entityType'],
          orElse: () => ActivityEntityType.other,
        ),
        entityId: json['entityId'],
        entityName: json['entityName'],
        timestamp: DateTime.parse(json['timestamp']),
        metadata: json['metadata'] != null
            ? Map<String, dynamic>.from(json['metadata'])
            : null,
      );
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
