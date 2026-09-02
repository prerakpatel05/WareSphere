/// ChatMessage model for WareSphere global messaging system.
library;

class ChatMessage {
  final String id;
  final String conversationId; // 'global_{workerId}' or taskId for per-task chat
  final String senderId;
  final String senderName;
  final bool isSenderAdmin;
  final String message;
  final DateTime createdAt;
  final bool isRead;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.isSenderAdmin,
    required this.message,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'conversationId': conversationId,
        'senderId': senderId,
        'senderName': senderName,
        'isSenderAdmin': isSenderAdmin,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
        'isRead': isRead,
      };

  static ChatMessage fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'],
        conversationId: json['conversationId'],
        senderId: json['senderId'],
        senderName: json['senderName'],
        isSenderAdmin: json['isSenderAdmin'] ?? false,
        message: json['message'],
        createdAt: DateTime.parse(json['createdAt']),
        isRead: json['isRead'] ?? false,
      );

  ChatMessage copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? senderName,
    bool? isSenderAdmin,
    String? message,
    DateTime? createdAt,
    bool? isRead,
  }) =>
      ChatMessage(
        id: id ?? this.id,
        conversationId: conversationId ?? this.conversationId,
        senderId: senderId ?? this.senderId,
        senderName: senderName ?? this.senderName,
        isSenderAdmin: isSenderAdmin ?? this.isSenderAdmin,
        message: message ?? this.message,
        createdAt: createdAt ?? this.createdAt,
        isRead: isRead ?? this.isRead,
      );
}
