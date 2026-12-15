import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/chat_remote_ds.dart';

class ChatRepositoryImpl implements ChatRepository {
  final ChatRemoteDataSource _remote;

  ChatRepositoryImpl({ChatRemoteDataSource? remote})
      : _remote = remote ?? ChatRemoteDataSource();

  @override
  Future<ChatMessage> sendMessage(
    String message, {
    String? conversationId,
  }) =>
      _remote.sendMessage(message, conversationId: conversationId);

  @override
  Future<List<ChatMessage>> getHistory() => _remote.getHistory();

  @override
  Future<AiProviderInfo> getProviderInfo() => _remote.getProviderInfo();

  @override
  Future<int> clearConversation(String conversationId) =>
      _remote.clearConversation(conversationId);
}
