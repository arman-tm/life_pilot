import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';

/// Cloud Firestore implementation of [ChatRepository].
///
/// Stores data strictly under `users/{uid}/conversations/{conversationId}` and
/// `users/{uid}/conversations/{conversationId}/messages/{messageId}`.
class FirestoreChatRepository implements ChatRepository {
  FirestoreChatRepository({FirebaseFirestore? firestore})
    : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  bool get _isFirebaseActive => Firebase.apps.isNotEmpty;

  FirebaseFirestore? get _db {
    if (_firestore != null) return _firestore;
    if (_isFirebaseActive) return FirebaseFirestore.instance;
    return null;
  }

  CollectionReference<Map<String, dynamic>>? _conversationsCol(String userId) {
    if (userId.isEmpty) return null;
    return _db?.collection('users').doc(userId).collection('conversations');
  }

  CollectionReference<Map<String, dynamic>>? _messagesCol(
    String userId,
    String conversationId,
  ) {
    if (userId.isEmpty || conversationId.isEmpty) return null;
    return _conversationsCol(
      userId,
    )?.doc(conversationId).collection('messages');
  }

  @override
  Stream<List<ChatConversation>> watchConversations(String userId) {
    final col = _conversationsCol(userId);
    if (col == null) return Stream.value(const []);

    return col.orderBy('updatedAt', descending: true).snapshots().map((snap) {
      return snap.docs
          .map((d) => ChatConversation.fromMap(d.data(), fallbackId: d.id))
          .toList();
    });
  }

  @override
  Stream<List<ChatMessage>> watchMessages(
    String userId,
    String conversationId,
  ) {
    final col = _messagesCol(userId, conversationId);
    if (col == null) return Stream.value(const []);

    return col.orderBy('createdAt', descending: false).snapshots().map((snap) {
      return snap.docs
          .map((d) => ChatMessage.fromMap(d.data(), fallbackId: d.id))
          .toList();
    });
  }

  @override
  Future<ChatConversation> createConversation(
    String userId, {
    String title = 'Percakapan Baru',
  }) async {
    final col = _conversationsCol(userId);
    if (col == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final docRef = col.doc();
    final now = DateTime.now();
    final conversation = ChatConversation(
      conversationId: docRef.id,
      title: title.trim().isEmpty ? 'Percakapan Baru' : title.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await docRef.set(conversation.toMap());
    return conversation;
  }

  @override
  Future<void> renameConversation(
    String userId,
    String conversationId,
    String newTitle,
  ) async {
    final col = _conversationsCol(userId);
    if (col == null) return;
    await col.doc(conversationId).update({
      'title': newTitle.trim(),
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<void> deleteConversation(String userId, String conversationId) async {
    final msgCol = _messagesCol(userId, conversationId);
    final convCol = _conversationsCol(userId);
    if (msgCol == null || convCol == null) return;

    final msgs = await msgCol.get();
    for (final doc in msgs.docs) {
      await doc.reference.delete();
    }
    await convCol.doc(conversationId).delete();
  }

  @override
  Future<void> saveMessage(
    String userId,
    String conversationId,
    ChatMessage message, {
    String? lastMessagePreview,
  }) async {
    final msgCol = _messagesCol(userId, conversationId);
    final convCol = _conversationsCol(userId);
    if (msgCol == null || convCol == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }

    final msgId = message.messageId.isEmpty
        ? msgCol.doc().id
        : message.messageId;
    final persisted = message.copyWith(messageId: msgId);
    await msgCol.doc(msgId).set(persisted.toMap());

    final preview = lastMessagePreview ?? persisted.content;
    final boundedPreview = preview.length > 480
        ? '${preview.substring(0, 477)}...'
        : preview;

    await convCol.doc(conversationId).update({
      'lastMessage': boundedPreview,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
