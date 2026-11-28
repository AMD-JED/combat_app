import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/error_text.dart';
import '../../l10n/app_localizations.dart';
import '../../services/moderation_service.dart';

/// Lets a tester tell the organizer what works, what breaks and what is missing.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  String _category = 'idea';
  int? _rating;
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  String get _platform {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (_message.text.trim().length < 3) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.feedbackTooShort)));
      return;
    }
    setState(() => _sending = true);
    try {
      await ModerationService().sendFeedback(
        category: _category,
        message: _message.text,
        rating: _rating,
        appVersion: appVersion,
        platform: _platform,
      );
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.feedbackThanks)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(l10n, e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final labels = {
      'bug': l10n.feedbackCategoryBug,
      'idea': l10n.feedbackCategoryIdea,
      'other': l10n.feedbackCategoryOther,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.feedbackTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(l10n.feedbackIntro, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final e in labels.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _category == e.key,
                  onSelected: (_) => setState(() => _category = e.key),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _message,
            maxLines: 6,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: l10n.feedbackMessageLabel,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.feedbackRatingLabel, style: theme.textTheme.labelLarge),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () => setState(() => _rating = _rating == i ? null : i),
                  icon: Icon(
                    (_rating ?? 0) >= i ? Icons.star : Icons.star_border,
                    color: (_rating ?? 0) >= i ? Colors.amber : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: _sending
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.feedbackSend),
          ),
        ],
      ),
    );
  }
}
