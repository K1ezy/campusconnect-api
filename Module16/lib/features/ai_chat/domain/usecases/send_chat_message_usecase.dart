import '../entities/chat_message.dart';
import '../repositories/chat_repository.dart';

class SendChatMessageUseCase {
  final ChatRepository _repo;
  SendChatMessageUseCase(this._repo);

  Future<ChatMessage> call(String message, {String? conversationId}) =>
      _repo.sendMessage(message, conversationId: conversationId);
}
