import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../l10n/app_localizations.dart';

/// The centre "+" of the bottom bar: one place to start anything.
Future<void> showQuickCreateSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(sheetContext)!;
      final theme = Theme.of(sheetContext);
      final accent = theme.colorScheme.primary;

      Widget tile(IconData icon, String label, String route) {
        return SizedBox(
          width: 104,
          height: 104,
          child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.of(sheetContext).pop();
            context.push(route);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: accent, size: 28),
                const SizedBox(height: 6),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge),
              ],
            ),
          ),
          ),
        );
      }

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.quickCreateTitle,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  tile(Icons.sports_mma, l10n.quickCreateSparring, '/sparring/post'),
                  tile(Icons.fitness_center, l10n.quickCreateTraining, '/training/log'),
                  tile(Icons.edit_note, l10n.quickCreatePost, '/create-post'),
                  tile(Icons.movie_creation_outlined, l10n.quickCreateReel, '/reels/create'),
                  tile(Icons.auto_stories_outlined, l10n.quickCreateStory, '/stories/create'),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
