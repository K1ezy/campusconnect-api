import 'package:campus_connect/core/errors/app_exception.dart';
import 'package:campus_connect/features/ai_chat/domain/entities/chat_message.dart';
import 'package:campus_connect/features/ai_chat/domain/repositories/chat_repository.dart';
import 'package:campus_connect/features/ai_chat/presentation/providers/chat_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeChatRepository implements ChatRepository {
  bool failNextSend = false;

  _FakeChatRepository();

  @override
  Future<AiProviderInfo> getProviderInfo() async => const AiProviderInfo(
        provider: 'gemini',
        model: 'gemini-2.5-flash',
        liveAiEnabled: true,
        apiKeyStoredServerSide: true,
        disclaimer: 'Verify official campus info.',
        ethicalGuidelines: ['No cheating'],
        promptTemplates: [
          PromptTemplate(label: 'Events', prompt: 'List upcoming events'),
        ],
      );

  @override
  Future<List<ChatMessage>> getHistory() async => const [];

  @override
  Future<ChatMessage> sendMessage(
    String message, {
    String? conversationId,
  }) async {
    if (failNextSend) {
      failNextSend = false;
      throw const NetworkException('Offline');
    }
    return ChatMessage(
      id: 'bot_10',
      conversationId: conversationId ?? 'conv_new',
      text: 'Reply to: $message',
      isUser: false,
      timestamp: DateTime(2026, 12, 16),
      poweredBy: 'Google Gemini (gemini-2.5-flash)',
      provider: 'gemini',
      tokensUsed: 64,
      suggestions: const ['Next question?'],
    );
  }

  @override
  Future<int> clearConversation(String conversationId) async => 1;
}

void main() {
  ProviderContainer makeContainer(_FakeChatRepository repo) {
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('loads provider info, sends message, rolls back on error, and clears',
      () async {
    final repo = _FakeChatRepository();
    final container = makeContainer(repo);

    final sub = container.listen(chatProvider, (_, __) {});
    addTearDown(sub.close);

    await container.read(chatProvider.notifier).loadInitial();
    expect(container.read(chatProvider).providerInfo?.provider, 'gemini');
    expect(container.read(chatProvider).messages, isEmpty);

    await container.read(chatProvider.notifier).sendMessage('Hello AI');
    expect(container.read(chatProvider).messages.length, 2);
    expect(container.read(chatProvider).conversationId, 'conv_new');
    expect(container.read(chatProvider).messages.last.tokensUsed, 64);

    // Failed send rolls back optimistic user message and sets error.
    repo.failNextSend = true;
    await container.read(chatProvider.notifier).sendMessage('Will fail');
    expect(container.read(chatProvider).messages.length, 2);
    expect(container.read(chatProvider).error, contains('Offline'));

    // Clear removes messages for current conversation.
    await container.read(chatProvider.notifier).clearCurrentConversation();
    expect(container.read(chatProvider).messages, isEmpty);
    expect(container.read(chatProvider).conversationId, isNull);
  });
}
