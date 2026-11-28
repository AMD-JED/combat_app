import '../l10n/app_localizations.dart';

/// The backend answers in English. For the cases a tester can really hit,
/// show a sentence in the UI language; anything else is shown as received.
String friendlyError(AppLocalizations l10n, Object error) {
  final raw = error.toString();
  final text = raw.toLowerCase();
  if (text.contains('active sparring request already exists')) {
    return l10n.errSparringActive;
  }
  if (text.contains('cannot message this user') ||
      text.contains('cannot send a request to this user') ||
      text.contains('cannot follow this user')) {
    return l10n.errBlockedAction;
  }
  if (text.contains('cannot send a sparring request to yourself')) {
    return l10n.errSparringSelf;
  }
  return raw;
}
