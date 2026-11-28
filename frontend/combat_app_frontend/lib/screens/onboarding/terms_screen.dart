import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Terms of use + privacy notice for the tester release.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final sections = [
      (l10n.termsBetaTitle, l10n.termsBetaBody),
      (l10n.termsDataTitle, l10n.termsDataBody),
      (l10n.termsServicesTitle, l10n.termsServicesBody),
      (l10n.termsConductTitle, l10n.termsConductBody),
      (l10n.termsSafetyTitle, l10n.termsSafetyBody),
      (l10n.termsRightsTitle, l10n.termsRightsBody),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.termsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final s in sections) ...[
            Text(s.$1, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s.$2, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
            const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }
}
