import 'package:campus_connect/features/ai_chat/data/datasources/chat_remote_ds.dart';
import 'package:campus_connect/features/ai_chat/data/repositories/chat_repository_impl.dart';
import 'package:campus_connect/features/ai_chat/domain/entities/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

@GenerateMocks([ChatRemoteDataSource])
import 'chat_repository_test.mocks.dart';

void main() {
  late MockChatRemoteDataSource mockRemote;
  late ChatRepositoryImpl repo;

  setUp(() {
    mockRemote = MockChatRemoteDataSource();
    repo = ChatRepositoryImpl(remote: mockRemote);
  });

  final reply = ChatMessage(
    id: 'bot_1',
    conversationId: 'conv_1',
    text: 'AI Bootcamp is tomorrow!',
    isUser: false,
    timestamp: DateTime(2026, 12, 16),
    provider: 'gemini',
    model: 'gemini-2.5-flash',
    tokensUsed: 95,
  );

  test('sendMessage delegates to remote data source', () async {
    when(mockRemote.sendMessage('Events?', conversationId: 'conv_1'))
        .thenAnswer((_) async => reply);

    final result = await repo.sendMessage('Events?', conversationId: 'conv_1');

    expect(result.text, 'AI Bootcamp is tomorrow!');
    expect(result.tokensUsed, 95);
    verify(mockRemote.sendMessage('Events?', conversationId: 'conv_1'))
        .called(1);
  });

  test('getHistory and clearConversation delegate to remote', () async {
    when(mockRemote.getHistory()).thenAnswer((_) async => [reply]);
    when(mockRemote.clearConversation('conv_1')).thenAnswer((_) async => 1);

    final history = await repo.getHistory();
    final deleted = await repo.clearConversation('conv_1');

    expect(history.length, 1);
    expect(deleted, 1);
  });
}
