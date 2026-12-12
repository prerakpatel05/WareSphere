import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:waresphere/utils/helpers.dart';

DateTime? _parsePresenceDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

/// Live presence record stored at `worker_presence/{workerUid}`.
class WorkerPresence {
  /// Heartbeats younger than 2 minutes count as "Active now".
  static const Duration activeThreshold = Duration(minutes: 2);
  static const String statusOnline = 'online';
  static const String statusInactive = 'inactive';

  final String uid;
  final String name;
  final String status;
  final DateTime? lastHeartbeatAt;
  final DateTime? updatedAt;

  const WorkerPresence({
    required this.uid,
    required this.name,
    this.status = statusOnline,
    this.lastHeartbeatAt,
    this.updatedAt,
  });

  DateTime? get effectiveLastSeen => lastHeartbeatAt ?? updatedAt;

  /// Returns true when the worker is online and the latest check-in is under 2 minutes old.
  bool isActiveNow([DateTime? now]) {
    if (status == statusInactive) return false;
    final ts = effectiveLastSeen;
    if (ts == null) return false;
    final ref = now ?? DateTime.now();
    return ref.difference(ts) < activeThreshold;
  }

  /// Human-readable status: "Active now", "Last seen ...", or "No activity yet".
  String statusLabel([DateTime? now]) {
    final ts = effectiveLastSeen;
    if (ts == null) return 'No activity yet';

    final ref = now ?? DateTime.now();
    if (isActiveNow(ref)) return 'Active now';

    final diff = ref.difference(ts);
    if (diff.isNegative || diff.inSeconds < 60) return 'Last seen just now';
    if (diff.inMinutes < 60) return 'Last seen ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Last seen ${diff.inHours}h ago';
    if (diff.inDays < 7) return 'Last seen ${diff.inDays}d ago';
    return 'Last seen ${formatDate(ts)}';
  }

  static WorkerPresence fromFirestore(String docId, Map<String, dynamic> data) {
    final rawUid = data['uid'] as String?;
    return WorkerPresence(
      uid: (rawUid != null && rawUid.isNotEmpty) ? rawUid : docId,
      name: (data['name'] as String?) ?? '',
      status: (data['status'] as String?) ?? statusOnline,
      lastHeartbeatAt: _parsePresenceDateTime(data['lastHeartbeatAt']),
      updatedAt: _parsePresenceDateTime(data['updatedAt']),
    );
  }

  /// Firestore payload written by an active worker check-in or background update.
  static Map<String, dynamic> heartbeatData({
    required String uid,
    required String name,
    String status = statusOnline,
  }) =>
      {
        'uid': uid,
        'userId': uid,
        'name': name.trim().isNotEmpty ? name.trim() : uid,
        'status': status == statusInactive ? statusInactive : statusOnline,
        'lastHeartbeatAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
}
