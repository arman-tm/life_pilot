import '../entities/chat_conversation.dart';
import '../entities/chat_message.dart';

/// Contract for persisting AI chat conversations and messages scoped by UID.
abstract class ChatRepository {
  Stream<List<ChatConversation>> watchConversations(String userId);
  Stream<List<ChatMessage>> watchMessages(String userId, String conversationId);

  Future<ChatConversation> createConversation(
    String userId, {
    String title = 'Percakapan Baru',
  });

  Future<void> renameConversation(
    String userId,
    String conversationId,
    String newTitle,
  );

  Future<void> deleteConversation(String userId, String conversationId);

  Future<void> saveMessage(
    String userId,
    String conversationId,
    ChatMessage message, {
    String? lastMessagePreview,
  });
}
