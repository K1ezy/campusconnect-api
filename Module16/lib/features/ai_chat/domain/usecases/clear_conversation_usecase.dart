import '../repositories/chat_repository.dart';

class ClearConversationUseCase {
  final ChatRepository _repo;
  ClearConversationUseCase(this._repo);

  Future<int> call(String conversationId) =>
      _repo.clearConversation(conversationId);
}
