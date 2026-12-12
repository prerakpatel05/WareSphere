/// Chat models for WareSphere 1-to-1 admin–worker Firestore messaging.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseChatDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  return fallback ?? DateTime.now();
}

DateTime? _parseOptionalChatDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class ChatConversation {
  final String id;
  final List<String> participants;
  final String adminId;
  final String workerId;
  final String lastMessage;
  final String lastSenderId;
  final DateTime? lastMessageAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ChatConversation({
    required this.id,
    required this.participants,
    required this.adminId,
    required this.workerId,
    this.lastMessage = '',
    this.lastSenderId = '',
    this.lastMessageAt,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Canonical 1-to-1 conversation document ID for two Firebase Auth UIDs.
  static String directConversationId(String uidA, String uidB) {
    final pair = [uidA, uidB]..sort();
    return '${pair[0]}_${pair[1]}';
  }

  /// Ordered 2-element participants list matching [directConversationId].
  static List<String> orderedParticipants(String uidA, String uidB) {
    return [uidA, uidB]..sort();
  }

  static ChatConversation fromFirestore(String docId, Map<String, dynamic> data) {
    final rawParticipants = data['participants'];
    final participants = rawParticipants is List
        ? rawParticipants.whereType<String>().toList()
        : <String>[];
    final createdAt = _parseChatDateTime(data['createdAt']);
    return ChatConversation(
      id: (data['id'] as String?) ?? docId,
      participants: participants,
      adminId: (data['adminId'] as String?) ?? '',
      workerId: (data['workerId'] as String?) ?? '',
      lastMessage: (data['lastMessage'] as String?) ?? '',
      lastSenderId: (data['lastSenderId'] as String?) ?? '',
      lastMessageAt: _parseOptionalChatDateTime(data['lastMessageAt']),
      createdAt: createdAt,
      updatedAt: _parseChatDateTime(data['updatedAt'], fallback: createdAt),
    );
  }
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String recipientId;
  final String senderName;
  final bool isSenderAdmin;
  final String message;
  final DateTime createdAt;
  final bool isRead;
  final DateTime? readAt;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.recipientId = '',
    required this.senderName,
    required this.isSenderAdmin,
    required this.message,
    required this.createdAt,
    this.isRead = false,
    this.readAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'conversationId': conversationId,
        'senderId': senderId,
        'recipientId': recipientId,
        'senderName': senderName,
        'isSenderAdmin': isSenderAdmin,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
        'isRead': isRead,
        'readAt': readAt?.toIso8601String(),
      };

  static ChatMessage fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        conversationId: json['conversationId'] as String,
        senderId: json['senderId'] as String,
        recipientId: (json['recipientId'] as String?) ?? '',
        senderName: json['senderName'] as String,
        isSenderAdmin: json['isSenderAdmin'] as bool? ?? false,
        message: json['message'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        isRead: json['isRead'] as bool? ?? false,
        readAt: _parseOptionalChatDateTime(json['readAt']),
      );

  static ChatMessage fromFirestore(String docId, Map<String, dynamic> data) => ChatMessage(
        id: (data['id'] as String?) ?? docId,
        conversationId: (data['conversationId'] as String?) ?? '',
        senderId: (data['senderId'] as String?) ?? '',
        recipientId: (data['recipientId'] as String?) ?? '',
        senderName: (data['senderName'] as String?) ?? 'User',
        isSenderAdmin: data['isSenderAdmin'] as bool? ?? false,
        message: (data['message'] as String?) ?? '',
        createdAt: _parseChatDateTime(data['createdAt']),
        isRead: data['isRead'] as bool? ?? false,
        readAt: _parseOptionalChatDateTime(data['readAt']),
      );

  ChatMessage copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? recipientId,
    String? senderName,
    bool? isSenderAdmin,
    String? message,
    DateTime? createdAt,
    bool? isRead,
    DateTime? readAt,
  }) =>
      ChatMessage(
        id: id ?? this.id,
        conversationId: conversationId ?? this.conversationId,
        senderId: senderId ?? this.senderId,
        recipientId: recipientId ?? this.recipientId,
        senderName: senderName ?? this.senderName,
        isSenderAdmin: isSenderAdmin ?? this.isSenderAdmin,
        message: message ?? this.message,
        createdAt: createdAt ?? this.createdAt,
        isRead: isRead ?? this.isRead,
        readAt: readAt ?? this.readAt,
      );
}
