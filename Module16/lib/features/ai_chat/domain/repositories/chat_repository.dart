import '../entities/chat_message.dart';

abstract interface class ChatRepository {
  Future<ChatMessage> sendMessage(String message, {String? conversationId});
  Future<List<ChatMessage>> getHistory();
  Future<AiProviderInfo> getProviderInfo();
  Future<int> clearConversation(String conversationId);
}
