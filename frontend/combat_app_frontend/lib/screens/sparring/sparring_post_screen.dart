import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/post_provider.dart';

/// Prototype `SparringModal`: announce to the community that you are looking
/// for a sparring partner. The announcement is a normal feed post (tag
/// `sparring`) — the backend has no separate "open call" entity.
class SparringPostScreen extends ConsumerStatefulWidget {
  const SparringPostScreen({super.key});

  @override
  ConsumerState<SparringPostScreen> createState() => _SparringPostScreenState();
}

class _SparringPostScreenState extends ConsumerState<SparringPostScreen> {
  static const _levels = ['beginner', 'intermediate', 'advanced', 'pro'];

  final _discipline = TextEditingController();
  final _weight = TextEditingController();
  final _place = TextEditingController();
  final _notes = TextEditingController();
  String? _level;
  DateTime? _date;

  @override
  void dispose() {
    _discipline.dispose();
    _weight.dispose();
    _place.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _levelLabel(AppLocalizations l10n, String level) {
    switch (level) {
      case 'beginner':
        return l10n.sparringLevelBeginner;
      case 'intermediate':
        return l10n.sparringLevelIntermediate;
      case 'advanced':
        return l10n.sparringLevelAdvanced;
      default:
        return l10n.sparringLevelPro;
    }
  }

  /// Builds the post text from whichever fields were filled in.
  String _compose(AppLocalizations l10n) {
    final lines = <String>['🥋 ${l10n.sparringPostHeadline}'];
    void add(String label, String value) {
      if (value.trim().isNotEmpty) lines.add('• $label: ${value.trim()}');
    }

    add(l10n.sparringDisciplineLabel, _discipline.text);
    if (_level != null) add(l10n.sparringLevelLabel, _levelLabel(l10n, _level!));
    add(l10n.sparringWeightLabel, _weight.text);
    add(l10n.sparringPlaceLabel, _place.text);
    if (_date != null) add(l10n.sparringDateLabel, MaterialLocalizations.of(context).formatMediumDate(_date!));
    if (_notes.text.trim().isNotEmpty) lines.add('\n${_notes.text.trim()}');
    return lines.join('\n');
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final content = _compose(l10n);
    if (content.length > 2000) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.sparringPostTooLong)));
      return;
    }
    final ok = await ref.read(feedProvider.notifier).createPost(content: content, tags: 'sparring');
    if (!mounted) return;
    if (ok) {
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.postPublished)));
    } else {
      messenger.showSnackBar(SnackBar(content: Text(ref.read(feedProvider).errorMessage ?? l10n.postFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isPosting = ref.watch(feedProvider.select((s) => s.isPosting));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: isPosting ? null : () => Navigator.of(context).pop(),
        ),
        title: Text(l10n.sparringPostTitle),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.sparringPostSubtitle, style: theme.textTheme.bodySmall),
              const SizedBox(height: 16),
              TextField(
                controller: _discipline,
                decoration: InputDecoration(labelText: l10n.sparringDisciplineLabel),
              ),
              const SizedBox(height: 12),
              Text(l10n.sparringLevelLabel, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final level in _levels)
                    ChoiceChip(
                      label: Text(_levelLabel(l10n, level)),
                      selected: _level == level,
                      onSelected: (v) => setState(() => _level = v ? level : null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(controller: _weight, decoration: InputDecoration(labelText: l10n.sparringWeightLabel)),
              const SizedBox(height: 12),
              TextField(
                controller: _place,
                decoration: InputDecoration(labelText: l10n.sparringPlaceLabel, prefixIcon: const Icon(Icons.place_outlined)),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date ?? now,
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 365)),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                icon: const Icon(Icons.event, size: 18),
                label: Text(_date == null
                    ? l10n.sparringPickDate
                    : MaterialLocalizations.of(context).formatMediumDate(_date!)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 3,
                decoration: InputDecoration(labelText: l10n.sparringNotesLabel, alignLabelWithHint: true),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: isPosting ? null : _submit,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: isPosting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.sparringPostSubmit, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
