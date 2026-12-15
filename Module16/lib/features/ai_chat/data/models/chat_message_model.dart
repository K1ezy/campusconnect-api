import '../../domain/entities/chat_message.dart';

class ChatMessageModel {
  ChatMessageModel._();

  static ChatMessage fromReplyJson(Map<String, dynamic> json) {
    final rawSuggestions = json['suggestions'];
    final suggestions = rawSuggestions is List
        ? rawSuggestions.map((e) => e.toString()).toList()
        : const <String>[];

    return ChatMessage(
      id: 'bot_${json['id']}',
      conversationId: (json['conversation_id'] ?? '') as String,
      text: (json['bot_response'] ?? '') as String,
      isUser: false,
      timestamp: _parseDate(json['response_at']),
      poweredBy: json['powered_by'] as String?,
      provider: json['provider'] as String?,
      model: json['model'] as String?,
      tokensUsed: json['tokens_used'] is int
          ? json['tokens_used'] as int
          : int.tryParse('${json['tokens_used'] ?? ''}'),
      blocked: json['blocked'] == true,
      suggestions: suggestions,
    );
  }

  /// Expands a stored `chatbot_messages` row into a user + assistant message pair.
  static List<ChatMessage> fromHistoryRow(Map<String, dynamic> json) {
    final id = json['id'];
    final convId = (json['conversation_id'] ?? '') as String;
    final ts = _parseDate(json['created_at']);
    final tokens = json['tokens_used'] is int
        ? json['tokens_used'] as int
        : int.tryParse('${json['tokens_used'] ?? ''}');

    return [
      ChatMessage(
        id: 'user_$id',
        conversationId: convId,
        text: (json['message'] ?? '') as String,
        isUser: true,
        timestamp: ts,
      ),
      ChatMessage(
        id: 'bot_$id',
        conversationId: convId,
        text: (json['response'] ?? '') as String,
        isUser: false,
        timestamp: ts,
        tokensUsed: tokens,
      ),
    ];
  }

  static AiProviderInfo providerInfoFromJson(Map<String, dynamic> json) {
    final guidelines = (json['ethical_guidelines'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final templates = (json['prompt_templates'] as List? ?? const [])
        .whereType<Map>()
        .map((raw) {
          final map = Map<String, dynamic>.from(raw);
          return PromptTemplate(
            label: (map['label'] ?? '') as String,
            prompt: (map['prompt'] ?? '') as String,
          );
        })
        .toList();

    return AiProviderInfo(
      provider: (json['provider'] ?? 'rule_based') as String,
      model: json['model'] as String?,
      liveAiEnabled: json['live_ai_enabled'] == true,
      apiKeyStoredServerSide: json['api_key_stored_server_side'] != false,
      disclaimer: (json['disclaimer'] ??
              'AI responses may be inaccurate. Verify official details with campus offices.')
          as String,
      ethicalGuidelines: guidelines,
      promptTemplates: templates,
    );
  }

  static DateTime _parseDate(dynamic raw) {
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw.replaceFirst(' ', 'T')) ?? DateTime.now();
    }
    return DateTime.now();
  }
}
