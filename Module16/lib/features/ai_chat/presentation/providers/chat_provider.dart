import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/chat_repository_impl.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/usecases/clear_conversation_usecase.dart';
import '../../domain/usecases/get_ai_info_usecase.dart';
import '../../domain/usecases/get_chat_history_usecase.dart';
import '../../domain/usecases/send_chat_message_usecase.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepositoryImpl();
});

final sendChatMessageUseCaseProvider = Provider(
  (ref) => SendChatMessageUseCase(ref.watch(chatRepositoryProvider)),
);

final getChatHistoryUseCaseProvider = Provider(
  (ref) => GetChatHistoryUseCase(ref.watch(chatRepositoryProvider)),
);

final getAiInfoUseCaseProvider = Provider(
  (ref) => GetAiInfoUseCase(ref.watch(chatRepositoryProvider)),
);

final clearConversationUseCaseProvider = Provider(
  (ref) => ClearConversationUseCase(ref.watch(chatRepositoryProvider)),
);

class ChatState {
  final List<ChatMessage> messages;
  final bool isLoadingHistory;
  final bool isSending;
  final String? error;
  final String? conversationId;
  final AiProviderInfo? providerInfo;
  final List<String> suggestions;

  const ChatState({
    this.messages = const [],
    this.isLoadingHistory = false,
    this.isSending = false,
    this.error,
    this.conversationId,
    this.providerInfo,
    this.suggestions = const [],
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoadingHistory,
    bool? isSending,
    String? error,
    bool clearError = false,
    String? conversationId,
    bool clearConversationId = false,
    AiProviderInfo? providerInfo,
    List<String>? suggestions,
  }) =>
      ChatState(
        messages: messages ?? this.messages,
        isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
        isSending: isSending ?? this.isSending,
        error: clearError ? null : (error ?? this.error),
        conversationId: clearConversationId
            ? null
            : (conversationId ?? this.conversationId),
        providerInfo: providerInfo ?? this.providerInfo,
        suggestions: suggestions ?? this.suggestions,
      );
}

class ChatNotifier extends AutoDisposeNotifier<ChatState> {
  @override
  ChatState build() {
    Future.microtask(loadInitial);
    return const ChatState(isLoadingHistory: true);
  }

  SendChatMessageUseCase get _sendMessage =>
      ref.read(sendChatMessageUseCaseProvider);
  GetChatHistoryUseCase get _getHistory =>
      ref.read(getChatHistoryUseCaseProvider);
  GetAiInfoUseCase get _getInfo => ref.read(getAiInfoUseCaseProvider);
  ClearConversationUseCase get _clearConversation =>
      ref.read(clearConversationUseCaseProvider);

  Future<void> loadInitial() async {
    state = state.copyWith(isLoadingHistory: true, clearError: true);
    try {
      final results = await Future.wait([
        _getInfo(),
        _getHistory(),
      ]);
      final info = results[0] as AiProviderInfo;
      final history = results[1] as List<ChatMessage>;
      final latestConvId =
          history.isNotEmpty ? history.last.conversationId : null;

      state = state.copyWith(
        providerInfo: info,
        messages: history,
        conversationId: latestConvId,
        isLoadingHistory: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingHistory: false,
        error: e.toString(),
      );
    }
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isSending) return;

    final previousMessages = state.messages;
    final optimisticUserMessage = ChatMessage(
      id: 'temp_${DateTime.now().microsecondsSinceEpoch}',
      conversationId: state.conversationId ?? '',
      text: text,
      isUser: true,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...previousMessages, optimisticUserMessage],
      isSending: true,
      clearError: true,
    );

    try {
      final reply = await _sendMessage(
        text,
        conversationId: state.conversationId,
      );
      final persistedUserMessage = ChatMessage(
        id: 'user_${reply.id}',
        conversationId: reply.conversationId,
        text: text,
        isUser: true,
        timestamp: optimisticUserMessage.timestamp,
      );
      state = state.copyWith(
        messages: [...previousMessages, persistedUserMessage, reply],
        conversationId: reply.conversationId,
        suggestions: reply.suggestions,
        isSending: false,
      );
    } catch (e) {
      state = state.copyWith(
        messages: previousMessages,
        isSending: false,
        error: e.toString(),
      );
    }
  }

  void startNewConversation() {
    state = state.copyWith(
      messages: const [],
      clearConversationId: true,
      suggestions: const [],
      clearError: true,
    );
  }

  Future<void> clearCurrentConversation() async {
    final convId = state.conversationId;
    if (convId == null || convId.isEmpty) {
      startNewConversation();
      return;
    }

    try {
      await _clearConversation(convId);
      final remaining =
          state.messages.where((m) => m.conversationId != convId).toList();
      state = state.copyWith(
        messages: remaining,
        clearConversationId: true,
        suggestions: const [],
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }
}

final chatProvider = AutoDisposeNotifierProvider<ChatNotifier, ChatState>(
  ChatNotifier.new,
);
