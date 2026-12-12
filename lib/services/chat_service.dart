import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:waresphere/models/chat_message.dart';
import 'package:waresphere/models/user.dart';

/// Firestore service for 1-to-1 admin–worker direct messaging.
class ChatService {
  static ChatService? _instance;
  static ChatService get instance => _instance ??= ChatService._();

  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;

  ChatService._({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  factory ChatService.forFirestore(FirebaseFirestore firestore) =>
      ChatService._(firestore: firestore);

  Stream<List<User>> watchActiveUsersByRole(UserRole role) {
    return _firestore
        .collection('users')
        .where('role', isEqualTo: role.name)
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snap) {
      final list = <User>[];
      for (final doc in snap.docs) {
        try {
          list.add(User.fromFirestore(doc.id, doc.data()));
        } catch (_) {
          // Skip invalid user profiles.
        }
      }
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  Stream<List<ChatConversation>> watchUserConversations(String userId) {
    return _firestore
        .collection('conversations')
        .where('participants', arrayContains: userId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((doc) => ChatConversation.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    });
  }

  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    return _firestore
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((doc) => ChatMessage.fromFirestore(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    });
  }

  Future<void> sendMessage({
    required User sender,
    required String recipientId,
    required String message,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    if (sender.id == recipientId) {
      throw ArgumentError('Cannot send a direct message to yourself.');
    }

    final convId = ChatConversation.directConversationId(sender.id, recipientId);
    final participants = ChatConversation.orderedParticipants(sender.id, recipientId);
    final adminId = sender.role == UserRole.admin ? sender.id : recipientId;
    final workerId = sender.role == UserRole.admin ? recipientId : sender.id;

    final convRef = _firestore.collection('conversations').doc(convId);
    final convSnap = await convRef.get();
    if (!convSnap.exists) {
      try {
        await convRef.set({
          'id': convId,
          'participants': participants,
          'adminId': adminId,
          'workerId': workerId,
          'lastMessage': '',
          'lastSenderId': '',
          'lastMessageAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } on FirebaseException {
        // Handle simultaneous initial creation race if the other participant created it first.
        final retrySnap = await convRef.get();
        if (!retrySnap.exists) rethrow;
      }
    }

    final msgRef = convRef.collection('messages').doc();
    final batch = _firestore.batch();
    batch.set(msgRef, {
      'id': msgRef.id,
      'conversationId': convId,
      'senderId': sender.id,
      'recipientId': recipientId,
      'senderName': sender.name,
      'isSenderAdmin': sender.role == UserRole.admin,
      'message': trimmed,
      'isRead': false,
      'readAt': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(convRef, {
      'lastMessage': trimmed,
      'lastSenderId': sender.id,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> markAllRead({
    required String conversationId,
    required String recipientId,
    Iterable<ChatMessage>? cachedMessages,
  }) async {
    final refs = <DocumentReference<Map<String, dynamic>>>[];

    if (cachedMessages != null) {
      for (final msg in cachedMessages) {
        if (msg.recipientId == recipientId && msg.senderId != recipientId && !msg.isRead) {
          refs.add(
            _firestore
                .collection('conversations')
                .doc(conversationId)
                .collection('messages')
                .doc(msg.id),
          );
        }
      }
    } else {
      final snap = await _firestore
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .where('isRead', isEqualTo: false)
          .get();
      for (final doc in snap.docs) {
        final data = doc.data();
        if (data['recipientId'] == recipientId && data['senderId'] != recipientId) {
          refs.add(doc.reference);
        }
      }
    }

    if (refs.isEmpty) return;

    for (var i = 0; i < refs.length; i += 450) {
      final end = (i + 450).clamp(0, refs.length);
      final batch = _firestore.batch();
      for (final ref in refs.sublist(i, end)) {
        batch.update(ref, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }
}
