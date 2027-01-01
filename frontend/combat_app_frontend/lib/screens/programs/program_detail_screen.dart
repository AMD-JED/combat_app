import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../models/program_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/program_service.dart';

/// One program: the coach manages it here, a follower enrols and ticks days.
class ProgramDetailScreen extends ConsumerStatefulWidget {
  final int programId;
  const ProgramDetailScreen({super.key, required this.programId});

  @override
  ConsumerState<ProgramDetailScreen> createState() => _ProgramDetailScreenState();
}

class _ProgramDetailScreenState extends ConsumerState<ProgramDetailScreen> {
  final _service = ProgramService();
  Program? _program;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await _service.get(widget.programId);
      if (mounted) {
        setState(() {
          _program = p;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _run(Future<Program> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final p = await action();
      if (mounted) setState(() => _program = p);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) _load();
  }

  Future<bool> _confirm(String title) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancelButton)),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.deleteButton)),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _deleteProgram() async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirm(l10n.programDeleteTitle)) return;
    try {
      await _service.delete(widget.programId);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final p = _program;
    final mine = p != null && p.coachId == ref.watch(authProvider).user?.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(p?.title ?? l10n.programsTitle),
        actions: [
          if (p != null && mine) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.programEdit,
              onPressed: () => _open('/programs/${p.id}/edit'),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.deleteButton,
              onPressed: _deleteProgram,
            ),
          ],
        ],
      ),
      body: p == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Text(_error!, textAlign: TextAlign.center))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('${p.coachName} · ${l10n.programSize(p.weeks, p.daysCount)}'),
                  Text(l10n.programSubscribers(p.enrolledCount),
                      style: theme.textTheme.bodySmall),
                  if ((p.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(p.description!),
                  ],
                  const SizedBox(height: 16),
                  if (mine) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.programPublishLabel),
                      subtitle: Text(l10n.programPublishHint),
                      value: p.isPublished,
                      onChanged: _busy
                          ? null
                          : (v) => _run(() => _service.update(p.id, isPublished: v)),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(l10n.programAddDay),
                      onPressed: () => _open('/programs/${p.id}/days/new'),
                    ),
                  ] else if (p.isEnrolled) ...[
                    LinearProgressIndicator(value: p.progress),
                    const SizedBox(height: 4),
                    Text(l10n.programProgress(p.completedCount, p.daysCount)),
                    TextButton(
                      onPressed:
                          _busy ? null : () => _run(() => _service.setEnrolled(p.id, false)),
                      child: Text(l10n.programLeave),
                    ),
                  ] else
                    ElevatedButton(
                      onPressed:
                          _busy ? null : () => _run(() => _service.setEnrolled(p.id, true)),
                      child: Text(l10n.programSubscribe),
                    ),
                  const SizedBox(height: 8),
                  for (final d in p.days) _dayCard(l10n, p, d, mine),
                ],
              ),
            ),
    );
  }

  Widget _dayCard(AppLocalizations l10n, Program p, ProgramDay d, bool mine) {
    final name = (d.title ?? '').isEmpty ? '' : ' · ${d.title}';
    return Card(
      key: ValueKey(d.id),
      child: ExpansionTile(
        leading: !mine && p.isEnrolled
            ? Checkbox(
                value: d.completed,
                onChanged: _busy
                    ? null
                    : (v) => _run(() => _service.setDayCompleted(p.id, d.id, v ?? false)),
              )
            : null,
        title: Text('${l10n.programWeekDay(d.week, d.day)}$name'),
        children: [
          for (final e in d.exercises)
            ListTile(
              title: Text(e.name),
              subtitle: Text([
                if (e.sets != null) '${l10n.programSetsLabel}: ${e.sets}',
                if (e.reps != null) '${l10n.programRepsLabel}: ${e.reps}',
                if (e.restSeconds != null) '${l10n.programRestLabel}: ${e.restSeconds}',
                if (e.notes != null) e.notes!,
              ].join(' · ')),
              trailing: e.videoUrl == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.play_circle_outline),
                      tooltip: l10n.programVideoLabel,
                      onPressed: () {
                        final uri = Uri.tryParse(e.videoUrl!);
                        if (uri != null) {
                          launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                    ),
            ),
          if (mine)
            OverflowBar(
              children: [
                TextButton(
                  onPressed: () => _open('/programs/${p.id}/days/${d.week}/${d.day}'),
                  child: Text(l10n.programEditDay),
                ),
                TextButton(
                  onPressed: () async {
                    if (await _confirm(l10n.programDeleteDayTitle)) {
                      _run(() => _service.deleteDay(p.id, d.week, d.day));
                    }
                  },
                  child: Text(l10n.deleteButton),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
