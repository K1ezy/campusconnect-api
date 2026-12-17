import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/chat_message.dart';
import '../providers/chat_provider.dart';

class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key});

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _inputCtrl.clear();
    await ref.read(chatProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  void _showEthicsDialog(BuildContext context, AiProviderInfo? info) {
    final guidelines = info?.ethicalGuidelines ??
        const [
          'AI API keys are stored strictly on the Laravel backend—never in Flutter.',
          'Use AI to learn concepts, not to complete graded exams or plagiarize.',
          'Always verify official deadlines and policies with campus offices.',
        ];
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.shield_outlined),
            SizedBox(width: 8),
            Expanded(child: Text('AI Security & Ethics')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Active Mode: ${_providerLabel(info)}',
                style: Theme.of(dialogCtx).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              ...guidelines.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• '),
                      Expanded(child: Text(item)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  String _providerLabel(AiProviderInfo? info) {
    if (info == null) return 'Connecting...';
    if (!info.liveAiEnabled) return 'Rule-based fallback';
    final name = switch (info.provider) {
      'github' => 'GitHub Models',
      'deepseek' => 'DeepSeek',
      'groq' => 'Groq',
      'openrouter' => 'OpenRouter',
      'local' => 'Local Gemma 4',
      'gemini' => 'Gemini',
      _ => 'OpenAI',
    };
    return info.model != null ? '$name (${info.model})' : name;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatProvider);
    final info = state.providerInfo;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('AI Campus Assistant'),
            Text(
              _providerLabel(info),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'AI Security & Ethics',
            icon: const Icon(Icons.shield_outlined),
            onPressed: () => _showEthicsDialog(context, info),
          ),
          IconButton(
            tooltip: 'Clear conversation',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: state.isSending
                ? null
                : () => ref
                    .read(chatProvider.notifier)
                    .clearCurrentConversation(),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: colors.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    info?.disclaimer ??
                        'AI responses may be inaccurate. Verify official deadlines and grades with campus offices.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          if (state.error != null)
            MaterialBanner(
              content: Text(state.error!),
              backgroundColor: colors.errorContainer,
              actions: [
                TextButton(
                  onPressed: () =>
                      ref.read(chatProvider.notifier).loadInitial(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          Expanded(
            child: state.isLoadingHistory
                ? const Center(child: CircularProgressIndicator())
                : state.messages.isEmpty
                    ? _EmptyAssistantView(
                        templates: info?.promptTemplates ?? const [],
                        onSelectPrompt: _send,
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.all(14),
                        itemCount:
                            state.messages.length + (state.isSending ? 1 : 0),
                        itemBuilder: (ctx, i) {
                          if (i == state.messages.length) {
                            return const _TypingIndicator();
                          }
                          return _MessageBubble(message: state.messages[i]);
                        },
                      ),
          ),
          if (state.suggestions.isNotEmpty && !state.isSending)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: state.suggestions
                    .map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(s),
                          onPressed: () => _send(s),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Ask about events, enrollment, study tips...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: state.isSending ? null : () => _send(),
                    child: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyAssistantView extends StatelessWidget {
  final List<PromptTemplate> templates;
  final ValueChanged<String> onSelectPrompt;

  const _EmptyAssistantView({
    required this.templates,
    required this.onSelectPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final defaults = templates.isNotEmpty
        ? templates
        : const [
            PromptTemplate(
              label: 'Upcoming Events',
              prompt: 'What upcoming campus events can I join?',
            ),
            PromptTemplate(
              label: 'Enrollment Steps',
              prompt: 'Give me a checklist for campus enrollment.',
            ),
            PromptTemplate(
              label: 'Study Plan',
              prompt: 'Help me plan a 1-week midterm study schedule.',
            ),
          ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Ask Campus AI',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Server-proxied AI assistant with campus context & safety guardrails.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: defaults
                  .map(
                    (t) => ActionChip(
                      avatar: const Icon(Icons.bolt, size: 16),
                      label: Text(t.label),
                      onPressed: () => onSelectPrompt(t.prompt),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isUser = message.isUser;
    final bgColor = isUser
        ? colors.primary
        : message.blocked
            ? colors.errorContainer
            : colors.surfaceContainerHigh;
    final fgColor = isUser
        ? colors.onPrimary
        : message.blocked
            ? colors.onErrorContainer
            : colors.onSurface;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 340),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.blocked)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.gpp_maybe_outlined, size: 16, color: fgColor),
                    const SizedBox(width: 4),
                    Text(
                      'Safety Guardrail',
                      style: TextStyle(
                        color: fgColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            Text(message.text, style: TextStyle(color: fgColor)),
            if (!isUser &&
                (message.poweredBy != null || message.tokensUsed != null))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  [
                    if (message.poweredBy != null) message.poweredBy!,
                    if (message.tokensUsed != null)
                      '${message.tokensUsed} tokens',
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 11,
                    color: fgColor.withValues(alpha: 0.72),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('Campus is thinking...'),
          ],
        ),
      ),
    );
  }
}
