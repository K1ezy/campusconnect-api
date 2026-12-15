import '../entities/chat_message.dart';
import '../repositories/chat_repository.dart';

class GetAiInfoUseCase {
  final ChatRepository _repo;
  GetAiInfoUseCase(this._repo);

  Future<AiProviderInfo> call() => _repo.getProviderInfo();
}
