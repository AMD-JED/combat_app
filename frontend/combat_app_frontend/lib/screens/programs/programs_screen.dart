import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../models/program_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/program_service.dart';

/// Without [coachId]: my programs (coaches), my subscriptions, and everything
/// from followed coaches. With it: that coach's published programs.
class ProgramsScreen extends ConsumerStatefulWidget {
  final int? coachId;
  const ProgramsScreen({super.key, this.coachId});

  @override
  ConsumerState<ProgramsScreen> createState() => _ProgramsScreenState();
}

class _ProgramsScreenState extends ConsumerState<ProgramsScreen> {
  int _version = 0; // bumped to rebuild the lists after a program is created

  Future<void> _create() async {
    final id = await context.push<int>('/programs/new');
    if (id != null && mounted) await context.push('/programs/$id');
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final coachId = widget.coachId;
    final l10n = AppLocalizations.of(context)!;
    final isCoach = ref.watch(authProvider).user?.isCoach ?? false;

    if (coachId != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.programsTitle)),
        body: _ProgramList(
            scope: 'following', coachId: coachId, empty: l10n.programsEmptyCoach),
      );
    }

    final tabs = <(String, String, String)>[
      if (isCoach) ('mine', l10n.programsTabMine, l10n.programsEmptyMine),
      ('enrolled', l10n.programsTabEnrolled, l10n.programsEmptyEnrolled),
      ('following', l10n.programsTabDiscover, l10n.programsEmptyDiscover),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text(l10n.programsTitle),
            bottom: TabBar(tabs: [for (final t in tabs) Tab(text: t.$2)]),
          ),
          floatingActionButton: isCoach
              ? FloatingActionButton.extended(
                  icon: const Icon(Icons.add),
                  label: Text(l10n.programNew),
                  onPressed: _create,
                )
              : null,
          body: TabBarView(
            children: [
              for (final t in tabs)
                _ProgramList(
                    key: ValueKey('${t.$1}-$_version'), scope: t.$1, empty: t.$3),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgramList extends StatefulWidget {
  final String scope;
  final int? coachId;
  final String empty;
  const _ProgramList({super.key, required this.scope, required this.empty, this.coachId});

  @override
  State<_ProgramList> createState() => _ProgramListState();
}

class _ProgramListState extends State<_ProgramList> {
  late Future<List<Program>> _future = _fetch();

  Future<List<Program>> _fetch() =>
      ProgramService().list(widget.scope, coachId: widget.coachId);

  Future<void> _reload() async {
    final next = _fetch();
    setState(() {
      _future = next;
    });
    await next.then((_) {}, onError: (_) {}); // the builder shows the error
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return RefreshIndicator(
      onRefresh: _reload,
      child: FutureBuilder<List<Program>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data ?? const <Program>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              if (snap.hasError) ...[
                Center(child: Text(snap.error.toString())),
                Center(child: TextButton(onPressed: _reload, child: Text(l10n.retryButton))),
              ] else if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Text(widget.empty, textAlign: TextAlign.center),
                ),
              for (final p in items)
                Card(
                  child: ListTile(
                    title: Text(p.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p.coachName} · ${l10n.programSize(p.weeks, p.daysCount)}'),
                        if (p.isEnrolled) ...[
                          const SizedBox(height: 6),
                          LinearProgressIndicator(value: p.progress),
                        ],
                      ],
                    ),
                    trailing: p.isPublished
                        ? const Icon(Icons.chevron_right)
                        : Chip(label: Text(l10n.programDraft)),
                    onTap: () async {
                      await context.push('/programs/${p.id}');
                      if (mounted) _reload();
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
