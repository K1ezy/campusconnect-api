class ChatMessage {
  final String id;
  final String conversationId;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String? poweredBy;
  final String? provider;
  final String? model;
  final int? tokensUsed;
  final bool blocked;
  final List<String> suggestions;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.poweredBy,
    this.provider,
    this.model,
    this.tokensUsed,
    this.blocked = false,
    this.suggestions = const [],
  });
}

class PromptTemplate {
  final String label;
  final String prompt;

  const PromptTemplate({
    required this.label,
    required this.prompt,
  });
}

class AiProviderInfo {
  final String provider;
  final String? model;
  final bool liveAiEnabled;
  final bool apiKeyStoredServerSide;
  final String disclaimer;
  final List<String> ethicalGuidelines;
  final List<PromptTemplate> promptTemplates;

  const AiProviderInfo({
    required this.provider,
    this.model,
    required this.liveAiEnabled,
    required this.apiKeyStoredServerSide,
    required this.disclaimer,
    required this.ethicalGuidelines,
    required this.promptTemplates,
  });
}
