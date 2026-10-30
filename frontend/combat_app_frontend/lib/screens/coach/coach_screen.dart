import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../models/coach_model.dart';
import '../../providers/coach_provider.dart';
import '../feed/widgets/feed_helpers.dart';
import '../search/widgets/search_helpers.dart';
import 'coach_markdown.dart';

/// AI Coach chat (`POST /ai-coach/chat`, Gemini on the backend). Reached from
/// the profile screen. Conversations are kept server-side; the history sheet
/// reopens or deletes them.
class CoachScreen extends ConsumerStatefulWidget {
  const CoachScreen({super.key});

  @override
  ConsumerState<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends ConsumerState<CoachScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty) return;
    _controller.clear();
    final code = Localizations.localeOf(context).languageCode;
    final error = await ref
        .read(coachProvider.notifier)
        .send(text, language: const {'ar', 'fr', 'en'}.contains(code) ? code : null);
    if (error != null && mounted) {
      if (preset == null) _controller.text = text; // give the text back
      showMessage(context, error);
    }
  }

  void _showHistory() {
    ref.read(coachProvider.notifier).loadHistory();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _HistorySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final state = ref.watch(coachProvider);
    final messages = state.messages;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, color: accent),
            const SizedBox(width: 8),
            Text(l10n.coachTitle),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.coachHistory,
            icon: const Icon(Icons.history),
            onPressed: _showHistory,
          ),
          IconButton(
            tooltip: l10n.coachNewChat,
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: state.sending ? null : () => ref.read(coachProvider.notifier).newChat(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: state.loadingConversation
                ? Center(child: CircularProgressIndicator(color: accent))
                : messages.isEmpty
                    ? _Welcome(onPick: _send)
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length + (state.sending ? 1 : 0),
                        itemBuilder: (context, i) {
                          // reverse: index 0 is the newest entry.
                          if (state.sending && i == 0) return const _TypingBubble();
                          final m = messages[messages.length - 1 - (i - (state.sending ? 1 : 0))];
                          return _Bubble(message: m);
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: theme.cardTheme.color,
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 4000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: l10n.coachHint,
                        counterText: '',
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(color: theme.dividerColor),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: state.sending ? null : _send,
                    icon: const DirectionalSendIcon(size: 20, color: Colors.white),
                    style: IconButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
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

class _Welcome extends StatelessWidget {
  final void Function(String) onPick;
  const _Welcome({required this.onPick});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final prompts = [l10n.coachSuggestion1, l10n.coachSuggestion2, l10n.coachSuggestion3];

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(Icons.smart_toy_outlined, size: 34, color: accent),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.coachWelcomeTitle,
            textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(l10n.coachWelcomeBody, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        const SizedBox(height: 20),
        for (final p in prompts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => onPick(p),
              style: OutlinedButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              child: Text(p),
            ),
          ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final CoachMessage message;
  const _Bubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isUser ? accent : theme.cardTheme.color,
          borderRadius: BorderRadius.circular(18),
          border: isUser ? null : Border.all(color: theme.dividerColor),
        ),
        child: SelectableText.rich(
          coachMarkdown(
            message.content,
            theme.textTheme.bodyMedium?.copyWith(color: isUser ? Colors.white : null, height: 1.4) ??
                const TextStyle(),
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.dividerColor),
        ),
        child: const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    );
  }
}

class _HistorySheet extends ConsumerWidget {
  const _HistorySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final history = ref.watch(coachProvider.select((s) => s.history));

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: history.isEmpty
          ? Center(child: Text(l10n.coachHistoryEmpty))
          : ListView.builder(
              itemCount: history.length,
              itemBuilder: (context, i) {
                final c = history[i];
                return ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(formatDateTime(context, c.createdAt)),
                  trailing: IconButton(
                    tooltip: l10n.deleteButton,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => ref.read(coachProvider.notifier).deleteConversation(c.id),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    ref.read(coachProvider.notifier).openConversation(c.id);
                  },
                );
              },
            ),
    );
  }
}
