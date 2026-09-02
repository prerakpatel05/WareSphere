import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/utils/constants.dart';
import 'package:waresphere/utils/helpers.dart';

/// Service for local chat message persistence.
/// Conversation IDs:
///  - Direct (admin ↔ worker): 'global_{workerId}'
///  - Per-task:                 taskId
class ChatService {
  static ChatService? _instance;
  static ChatService get instance => _instance ??= ChatService._();
  ChatService._();

  SharedPreferences? _prefs;

  Future<void> initialize() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  // ── Read ─────────────────────────────────────────────────────────────────

  Future<List<ChatMessage>> getMessages(String conversationId) async {
    await initialize();
    final key = '${AppConstants.keyChatMessages}_$conversationId';
    final list = _prefs!.getStringList(key) ?? [];
    final msgs = list
        .map((j) => ChatMessage.fromJson(jsonDecode(j)))
        .toList();
    msgs.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return msgs;
  }

  /// Returns unread count for messages addressed to [userId] in [conversationId]
  Future<int> getUnreadCount(String conversationId, String userId) async {
    final msgs = await getMessages(conversationId);
    return msgs.where((m) => m.senderId != userId && !m.isRead).length;
  }

  // ── Write ────────────────────────────────────────────────────────────────

  Future<ChatMessage> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required bool isSenderAdmin,
    required String message,
  }) async {
    await initialize();
    final msg = ChatMessage(
      id: generateId(),
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      isSenderAdmin: isSenderAdmin,
      message: message,
      createdAt: DateTime.now(),
    );
    final existing = await getMessages(conversationId);
    existing.add(msg);
    await _save(conversationId, existing);
    return msg;
  }

  Future<void> markAllRead(String conversationId, String userId) async {
    await initialize();
    final msgs = await getMessages(conversationId);
    final updated = msgs.map((m) {
      if (m.senderId != userId && !m.isRead) {
        return m.copyWith(isRead: true);
      }
      return m;
    }).toList();
    await _save(conversationId, updated);
  }

  Future<void> _save(String conversationId, List<ChatMessage> msgs) async {
    final key = '${AppConstants.keyChatMessages}_$conversationId';
    await _prefs!.setStringList(
      key,
      msgs.map((m) => jsonEncode(m.toJson())).toList(),
    );
  }
}
