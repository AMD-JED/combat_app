import '../../../core/error_text.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/open_mat_model.dart';
import '../../../models/user_model.dart';
import '../../../services/message_service.dart';

/// Localized weekday name for the backend's lowercase `monday`..`sunday`.
String weekdayLabel(AppLocalizations l10n, String? day) {
  switch (day) {
    case 'monday':
      return l10n.weekdayMonday;
    case 'tuesday':
      return l10n.weekdayTuesday;
    case 'wednesday':
      return l10n.weekdayWednesday;
    case 'thursday':
      return l10n.weekdayThursday;
    case 'friday':
      return l10n.weekdayFriday;
    case 'saturday':
      return l10n.weekdaySaturday;
    case 'sunday':
      return l10n.weekdaySunday;
    default:
      return '';
  }
}

/// "15 €", "12.50 €", "Free" — or null when the gym left the price blank.
String? formatPrice(AppLocalizations l10n, int? cents, String currency) {
  if (cents == null) return null;
  if (cents == 0) return l10n.sessionFree;
  const symbols = {'EUR': '€', 'USD': r'$', 'GBP': '£'};
  final value = cents % 100 == 0 ? '${cents ~/ 100}' : (cents / 100).toStringAsFixed(2);
  return '$value ${symbols[currency.toUpperCase()] ?? currency.toUpperCase()}';
}

String formatTime(BuildContext context, TimeOfDay time) {
  return MaterialLocalizations.of(context).formatTimeOfDay(
    time,
    alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
  );
}

/// "Sat, Oct 18 · 7:00 PM" in the active locale (no intl date data needed).
String formatDateTime(BuildContext context, DateTime dt) {
  final material = MaterialLocalizations.of(context);
  final time = formatTime(context, TimeOfDay.fromDateTime(dt));
  return '${material.formatMediumDate(dt)} · $time';
}

/// When an open mat happens: "Every Saturday · 10:00 AM" or a dated slot.
String openMatWhen(BuildContext context, AppLocalizations l10n, OpenMatModel om) {
  if (om.isRecurring) {
    final day = l10n.openMatEvery(weekdayLabel(l10n, om.recurrenceDay));
    final start = om.start;
    return start == null ? day : '$day · ${formatTime(context, start)}';
  }
  final dt = om.eventDatetime;
  return dt == null ? '' : formatDateTime(context, dt);
}

Color intensityColor(String intensity) {
  switch (intensity) {
    case 'elite':
      return const Color(0xFFEF4444);
    case 'intense':
      return const Color(0xFFF59E0B);
    case 'low':
      return const Color(0xFF3B82F6);
    default:
      return const Color(0xFF10B981);
  }
}

String intensityLabel(AppLocalizations l10n, String intensity) {
  switch (intensity) {
    case 'elite':
      return l10n.intensityElite;
    case 'intense':
      return l10n.intensityIntense;
    case 'low':
      return l10n.intensityLow;
    default:
      return l10n.intensityModerate;
  }
}

/// Localized sport name for a backend slug; unknown slugs show as-is.
String sportNameFor(AppLocalizations l10n, String slug) {
  switch (slug) {
    case 'combat':
      return l10n.sportNameCombat;
    case 'football':
      return l10n.sportNameFootball;
    case 'running':
      return l10n.sportNameRunning;
    default:
      return slug;
  }
}

/// Accent of a sport slug (`combat` / `football` / `running`).
SportAccent accentForSport(String? slug) => SportAccent.fromKey(slug);

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
}

/// Opens (or creates) the DM with [user] and navigates into it. With
/// [challenge] the chat opens with the sparring invitation pre-filled in the
/// text box — the person still presses send.
Future<void> openChatWith(BuildContext context, UserModel user, {bool challenge = false}) async {
  try {
    final conversationId = await MessageService().openConversation(user.id);
    if (!context.mounted) return;
    context.push('/messages/$conversationId${challenge ? '?challenge=1' : ''}', extra: user);
  } catch (e) {
    if (context.mounted) showMessage(context, friendlyError(AppLocalizations.of(context)!, e));
  }
}
