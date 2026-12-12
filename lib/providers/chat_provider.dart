import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/models/user.dart';
import 'package:waresphere/services/chat_service.dart';

/// Manages live Firestore 1-to-1 admin–worker chat streams bound to the signed-in user.
/// Cancels all listeners immediately on sign-out or account switch.
class ChatProvider extends ChangeNotifier {
  final ChatService? _serviceOverride;
  ChatService get _service => _serviceOverride ?? ChatService.instance;

  ChatProvider({FirebaseFirestore? firestore, ChatService? service})
      : _serviceOverride = service ??
            (firestore != null ? ChatService.forFirestore(firestore) : null);

  User? _boundUser;
  bool _isDisposed = false;
  bool _isLoading = false;
  String? _error;

  List<User> _partners = [];
  Map<String, ChatConversation> _conversationsById = {};
  final Map<String, List<ChatMessage>> _messagesByConv = {};
  final Map<String, StreamSubscription<List<ChatMessage>>> _messageSubs = {};
  final Set<String> _markingMessageIds = {};

  StreamSubscription<List<User>>? _partnersSub;
  StreamSubscription<List<ChatConversation>>? _conversationsSub;

  User? get currentUser => _boundUser;
  List<User> get partners => _partners;
  bool get isLoading => _isLoading;
  String? get error => _error;

  @visibleForTesting
  int get activeMessageListenerCount => _messageSubs.length;

  @visibleForTesting
  bool get hasActiveListeners =>
      _partnersSub != null || _conversationsSub != null || _messageSubs.isNotEmpty;

  List<ChatMessage> messagesForConversation(String conversationId) =>
      _messagesByConv[conversationId] ?? const [];

  ChatConversation? conversationById(String conversationId) =>
      _conversationsById[conversationId];

  int unreadCountForConversation(String conversationId) {
    final uid = _boundUser?.id;
    if (uid == null) return 0;
    final msgs = _messagesByConv[conversationId];
    if (msgs == null) return 0;
    return msgs
        .where((m) => m.recipientId == uid && m.senderId != uid && !m.isRead)
        .length;
  }

  int unreadCountWithUser(String otherUserId) {
    final uid = _boundUser?.id;
    if (uid == null || uid == otherUserId) return 0;
    final convId = ChatConversation.directConversationId(uid, otherUserId);
    return unreadCountForConversation(convId);
  }

  int get totalUnreadCount {
    final uid = _boundUser?.id;
    if (uid == null) return 0;
    var count = 0;
    for (final msgs in _messagesByConv.values) {
      count += msgs
          .where((m) => m.recipientId == uid && m.senderId != uid && !m.isRead)
          .length;
    }
    return count;
  }

  /// Resolves the active admin partner for a signed-in worker.
  /// Prefers the admin from the most recent existing conversation, falling back
  /// to the first active admin in [partners].
  User? resolveAdminPartner() {
    final user = _boundUser;
    if (user == null || user.role != UserRole.worker) return null;

    if (_conversationsById.isNotEmpty) {
      final sortedConvs = _conversationsById.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      for (final conv in sortedConvs) {
        final admin = _partners.where((p) => p.id == conv.adminId).firstOrNull;
        if (admin != null) return admin;
        if (conv.adminId.isNotEmpty) {
          return User(
            id: conv.adminId,
            email: '',
            name: 'Admin',
            role: UserRole.admin,
            createdAt: conv.createdAt,
          );
        }
      }
    }

    return _partners.firstOrNull;
  }

  // ── Auth-bound Lifecycle ─────────────────────────────────────────────────

  void bindAuth(User? user) {
    if (_isDisposed) return;

    if (user == null) {
      if (_boundUser == null && !hasActiveListeners && _partners.isEmpty) {
        return;
      }
      _clearAndCancelAll();
      _boundUser = null;
      _isLoading = false;
      _error = null;
      Future.microtask(() {
        if (!_isDisposed) notifyListeners();
      });
      return;
    }

    if (_boundUser?.id == user.id &&
        _boundUser?.role == user.role &&
        hasActiveListeners) {
      _boundUser = user;
      return;
    }

    _clearAndCancelAll();
    _boundUser = user;
    _isLoading = true;
    _error = null;
    Future.microtask(() {
      if (!_isDisposed) notifyListeners();
    });

    final counterpartRole =
        user.role == UserRole.admin ? UserRole.worker : UserRole.admin;

    _partnersSub = _service.watchActiveUsersByRole(counterpartRole).listen(
      (users) {
        if (_isDisposed || _boundUser?.id != user.id) return;
        _partners = users;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundUser?.id != user.id) return;
        _isLoading = false;
        _error = 'Failed to load chat contacts.';
        notifyListeners();
      },
    );

    _conversationsSub = _service.watchUserConversations(user.id).listen(
      (conversations) {
        if (_isDisposed || _boundUser?.id != user.id) return;
        _syncConversationListeners(user.id, conversations);
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (_) {
        if (_isDisposed || _boundUser?.id != user.id) return;
        _isLoading = false;
        _error = 'Failed to load conversations.';
        notifyListeners();
      },
    );
  }

  void _syncConversationListeners(
    String expectedUserId,
    List<ChatConversation> conversations,
  ) {
    final nextMap = <String, ChatConversation>{
      for (final c in conversations) c.id: c,
    };
    _conversationsById = nextMap;

    // Cancel subscriptions for conversations no longer present.
    final removedIds =
        _messageSubs.keys.where((id) => !nextMap.containsKey(id)).toList();
    for (final convId in removedIds) {
      _messageSubs.remove(convId)?.cancel();
      _messagesByConv.remove(convId);
    }

    // Subscribe to newly discovered conversations.
    for (final convId in nextMap.keys) {
      if (_messageSubs.containsKey(convId)) continue;
      _messageSubs[convId] = _service.watchMessages(convId).listen(
        (messages) {
          if (_isDisposed || _boundUser?.id != expectedUserId) return;
          _messagesByConv[convId] = messages;
          notifyListeners();
        },
        onError: (_) {
          if (_isDisposed || _boundUser?.id != expectedUserId) return;
          _error = 'Failed to load messages.';
          notifyListeners();
        },
      );
    }
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  Future<void> sendMessage({
    required String recipientId,
    required String message,
  }) async {
    final sender = _boundUser;
    if (sender == null) {
      throw StateError('Sign in required to send messages.');
    }
    await _service.sendMessage(
      sender: sender,
      recipientId: recipientId,
      message: message,
    );
  }

  Future<void> markConversationRead(String conversationId) async {
    final uid = _boundUser?.id;
    if (uid == null) return;
    final msgs = _messagesByConv[conversationId];
    if (msgs == null || msgs.isEmpty) return;

    final pending = msgs
        .where(
          (m) =>
              m.recipientId == uid &&
              m.senderId != uid &&
              !m.isRead &&
              !_markingMessageIds.contains(m.id),
        )
        .toList();
    if (pending.isEmpty) return;

    final pendingIds = pending.map((m) => m.id).toSet();
    _markingMessageIds.addAll(pendingIds);
    try {
      await _service.markAllRead(
        conversationId: conversationId,
        recipientId: uid,
        cachedMessages: pending,
      );
    } finally {
      _markingMessageIds.removeAll(pendingIds);
    }
  }

  void _clearAndCancelAll() {
    _partnersSub?.cancel();
    _partnersSub = null;
    _conversationsSub?.cancel();
    _conversationsSub = null;
    for (final sub in _messageSubs.values) {
      sub.cancel();
    }
    _messageSubs.clear();
    _messagesByConv.clear();
    _conversationsById = {};
    _partners = [];
    _markingMessageIds.clear();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _clearAndCancelAll();
    super.dispose();
  }
}
