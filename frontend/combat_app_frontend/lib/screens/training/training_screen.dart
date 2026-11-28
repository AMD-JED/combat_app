import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../models/reminder_model.dart';
import '../../models/training_session_model.dart';
import '../../providers/training_provider.dart';
import '../profile/widgets/profile_labels.dart';
import '../search/widgets/search_helpers.dart';

String reminderLeadLabel(AppLocalizations l10n, String lead) {
  switch (lead) {
    case '15m':
      return l10n.reminderLead15m;
    case '30m':
      return l10n.reminderLead30m;
    case '1h':
      return l10n.reminderLead1h;
    case '2h':
      return l10n.reminderLead2h;
    case '1d':
      return l10n.reminderLead1d;
    default:
      return l10n.reminderLeadExact;
  }
}

/// Own training log: planned + past sessions, and the reminders set on them.
class TrainingScreen extends ConsumerStatefulWidget {
  const TrainingScreen({super.key});

  @override
  ConsumerState<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends ConsumerState<TrainingScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(trainingProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final state = ref.watch(trainingProvider);
    final activeReminders = state.reminders.where((r) => !r.sent).length;

    Widget body;
    if (state.loading && state.sessions.isEmpty) {
      body = Center(child: CircularProgressIndicator(color: accent));
    } else if (state.error != null && state.sessions.isEmpty) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(state.error!, textAlign: TextAlign.center),
            ),
            TextButton(onPressed: () => ref.read(trainingProvider.notifier).load(), child: Text(l10n.retryButton)),
          ],
        ),
      );
    } else {
      body = TabBarView(
        children: [
          _SessionsTab(state: state),
          _RemindersTab(state: state),
        ],
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.trainingTitle),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.trainingSessionsTab),
              Tab(
                child: Badge(
                  isLabelVisible: activeReminders > 0,
                  label: Text('$activeReminders'),
                  offset: const Offset(10, -6),
                  child: Text(l10n.trainingRemindersTab),
                ),
              ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push('/training/log'),
          icon: const Icon(Icons.add),
          label: Text(l10n.trainingLogAction),
        ),
        body: body,
      ),
    );
  }
}

class _SessionsTab extends ConsumerStatefulWidget {
  final TrainingState state;
  const _SessionsTab({required this.state});

  @override
  ConsumerState<_SessionsTab> createState() => _SessionsTabState();
}

class _SessionsTabState extends ConsumerState<_SessionsTab> {
  /// Monday of the week shown by the strip.
  late DateTime _weekStart = _mondayOf(DateTime.now());
  DateTime? _selectedDay;

  static DateTime _mondayOf(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final state = widget.state;
    final selected = _selectedDay;

    List<TrainingSessionModel> pick(List<TrainingSessionModel> all) =>
        selected == null ? all : all.where((s) => _sameDay(s.sessionDate.toLocal(), selected)).toList();
    final upcoming = pick(state.upcoming);
    final history = pick(state.history);

    final rows = <Widget>[
      if (upcoming.isNotEmpty) _Header(l10n.trainingUpcoming),
      for (final s in upcoming) _SessionCard(session: s),
      if (history.isNotEmpty) _Header(l10n.trainingHistory),
      for (final s in history) _SessionCard(session: s),
    ];

    final strip = _WeekStrip(
      weekStart: _weekStart,
      sessions: state.sessions,
      selected: selected,
      onPrev: () => setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7))),
      onNext: () => setState(() => _weekStart = _weekStart.add(const Duration(days: 7))),
      onSelect: (d) => setState(() => _selectedDay = (selected != null && _sameDay(selected, d)) ? null : d),
    );

    final emptyText = selected != null && state.sessions.isNotEmpty ? l10n.weekNoSessionsDay : l10n.trainingEmpty;

    return RefreshIndicator(
      onRefresh: () => ref.read(trainingProvider.notifier).load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          strip,
          if (selected != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _selectedDay = null),
                child: Text(l10n.weekStripClear),
              ),
            ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 48, 16, 0),
              child: Text(emptyText, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            )
          else
            ...rows,
        ],
      ),
    );
  }
}

String _dayLabel(String locale, DateTime d) {
  try {
    return DateFormat.E(locale).format(d);
  } catch (_) {
    // Date symbols not loaded for this locale: fall back to English names.
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[d.weekday - 1];
  }
}

/// Seven days (Mon-Sun) with a dot per day that has sessions; tap a day to
/// filter the list, tap again to clear.
class _WeekStrip extends StatelessWidget {
  final DateTime weekStart;
  final List<TrainingSessionModel> sessions;
  final DateTime? selected;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<DateTime> onSelect;

  const _WeekStrip({
    required this.weekStart,
    required this.sessions,
    required this.selected,
    required this.onPrev,
    required this.onNext,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final locale = Localizations.localeOf(context).toString();
    final today = DateTime.now();

    int countOn(DateTime d) => sessions.where((s) {
          final l = s.sessionDate.toLocal();
          return l.year == d.year && l.month == d.month && l.day == d.day;
        }).length;

    return Row(
      children: [
        IconButton(onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(builder: (context) {
              final d = weekStart.add(Duration(days: i));
              final isSelected = selected != null && selected!.year == d.year && selected!.month == d.month && selected!.day == d.day;
              final isToday = today.year == d.year && today.month == d.month && today.day == d.day;
              final n = countOn(d);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelect(d),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? accent.withValues(alpha: 0.18) : null,
                    borderRadius: BorderRadius.circular(12),
                    border: isToday ? Border.all(color: accent.withValues(alpha: 0.6)) : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_dayLabel(locale, d), style: TextStyle(fontSize: 11, color: muted)),
                      const SizedBox(height: 4),
                      Text('${d.day}',
                          style: TextStyle(fontWeight: FontWeight.w800, color: isSelected ? accent : null)),
                      const SizedBox(height: 4),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: n > 0 ? accent : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right)),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(text.toUpperCase(),
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );
  }
}

class _SessionCard extends ConsumerWidget {
  final TrainingSessionModel session;
  const _SessionCard({required this.session});

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.trainingDeleteTitle),
        content: Text(l10n.trainingDeleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelButton)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.deleteButton)),
        ],
      ),
    );
    if (ok != true) return;
    final error = await ref.read(trainingProvider.notifier).deleteSession(session.id);
    if (error != null && context.mounted) showMessage(context, error);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final reminders = ref.watch(trainingProvider.select((s) => s.remindersFor(session.id)));
    final planned = session.isPlanned;

    final details = <String>[
      l10n.trainingMinutes(session.durationMinutes),
      if (session.intensity != null) l10n.trainingIntensityValue(session.intensity!),
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Icon(planned ? Icons.event_available : Icons.fitness_center, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trainingSessionTypeLabel(l10n, session.sessionType),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(details.join(' · '), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  Text(formatDateTime(context, session.sessionDate),
                      style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                ],
              ),
            ),
            if (planned)
              IconButton(
                tooltip: l10n.reminderSetTooltip,
                icon: Badge(
                  isLabelVisible: reminders.isNotEmpty,
                  label: Text('${reminders.length}'),
                  child: Icon(reminders.isEmpty ? Icons.notifications_none : Icons.notifications_active, color: accent),
                ),
                onPressed: () => showReminderSheet(context, session),
              ),
            IconButton(
              tooltip: l10n.deleteButton,
              icon: Icon(Icons.delete_outline, color: muted),
              onPressed: () => _confirmDelete(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemindersTab extends ConsumerWidget {
  final TrainingState state;
  const _RemindersTab({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final reminders = [...state.reminders]..sort((a, b) => a.remindAt.compareTo(b.remindAt));

    return RefreshIndicator(
      onRefresh: () => ref.read(trainingProvider.notifier).load(),
      child: reminders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(l10n.remindersEmpty, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: reminders.length,
              itemBuilder: (context, i) {
                final r = reminders[i];
                final session = state.sessionById(r.sessionId);
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Icon(r.sent ? Icons.notifications_off_outlined : Icons.alarm, color: r.sent ? muted : accent),
                    title: Text(session == null ? l10n.reminderSessionUnknown : trainingSessionTypeLabel(l10n, session.sessionType),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text([
                      reminderLeadLabel(l10n, r.leadTime),
                      if (session != null) formatDateTime(context, session.sessionDate),
                      if (r.sent) l10n.reminderSent,
                    ].join(' · ')),
                    trailing: IconButton(
                      tooltip: l10n.deleteButton,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final error = await ref.read(trainingProvider.notifier).deleteReminder(r.id);
                        if (error != null && context.mounted) showMessage(context, error);
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Bottom sheet to pick how long before a planned session to be reminded.
Future<void> showReminderSheet(BuildContext context, TrainingSessionModel session) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ReminderSheet(session: session),
  );
}

class _ReminderSheet extends ConsumerWidget {
  final TrainingSessionModel session;
  const _ReminderSheet({required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final existing = ref.watch(trainingProvider.select((s) => s.remindersFor(session.id)));
    final taken = existing.map((r) => r.leadTime).toSet();
    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.reminderSheetTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            '${trainingSessionTypeLabel(l10n, session.sessionType)} · ${formatDateTime(context, session.sessionDate)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final lead in ReminderModel.leadTimes)
                Builder(builder: (context) {
                  final remindAt = session.sessionDate.subtract(Duration(minutes: ReminderModel.leadMinutes[lead]!));
                  final alreadyPassed = !remindAt.isAfter(now);
                  final has = taken.contains(lead);
                  return FilterChip(
                    label: Text(reminderLeadLabel(l10n, lead)),
                    selected: has,
                    // A lead time already in the past, or already set, can't be added.
                    onSelected: (alreadyPassed || has)
                        ? null
                        : (_) async {
                            final navigator = Navigator.of(context);
                            final error = await ref.read(trainingProvider.notifier).addReminder(session.id, lead);
                            if (!context.mounted) return;
                            if (error != null) {
                              showMessage(context, error);
                            } else {
                              navigator.pop();
                              showMessage(context, l10n.reminderSaved);
                            }
                          },
                  );
                }),
            ],
          ),
          if (existing.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(l10n.reminderManageHint, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
