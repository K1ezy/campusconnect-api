import '../entities/chat_message.dart';
import '../repositories/chat_repository.dart';

class GetChatHistoryUseCase {
  final ChatRepository _repo;
  GetChatHistoryUseCase(this._repo);

  Future<List<ChatMessage>> call() => _repo.getHistory();
}
