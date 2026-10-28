import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../models/sparring_request_model.dart';
import '../../models/user_model.dart';
import '../../providers/sparring_provider.dart';
import '../feed/widgets/feed_helpers.dart';
import '../search/widgets/search_helpers.dart';

/// Sparring inbox: requests sent to me / sent by me, with accept, decline,
/// cancel and "mark as done" actions (rules enforced by the backend).
class SparringRequestsScreen extends ConsumerStatefulWidget {
  const SparringRequestsScreen({super.key});

  @override
  ConsumerState<SparringRequestsScreen> createState() => _SparringRequestsScreenState();
}

class _SparringRequestsScreenState extends ConsumerState<SparringRequestsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sparringInboxProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final state = ref.watch(sparringInboxProvider);
    final pending = state.pendingIncoming;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.sparringTitle),
          bottom: TabBar(
            tabs: [
              Tab(
                child: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  offset: const Offset(10, -6),
                  child: Text(l10n.sparringIncomingTab),
                ),
              ),
              Tab(text: l10n.sparringOutgoingTab),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push('/sparring/post'),
          icon: const Icon(Icons.campaign_outlined),
          label: Text(l10n.sparringPostAction),
        ),
        body: state.loading && state.incoming.isEmpty && state.outgoing.isEmpty
            ? Center(child: CircularProgressIndicator(color: theme.colorScheme.primary))
            : state.error != null && state.incoming.isEmpty && state.outgoing.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(state.error!, textAlign: TextAlign.center),
                        ),
                        TextButton(
                          onPressed: () => ref.read(sparringInboxProvider.notifier).load(),
                          child: Text(l10n.retryButton),
                        ),
                      ],
                    ),
                  )
                : TabBarView(
                    children: [
                      _RequestList(requests: state.incoming, incoming: true, emptyText: l10n.sparringEmptyIncoming),
                      _RequestList(requests: state.outgoing, incoming: false, emptyText: l10n.sparringEmptyOutgoing),
                    ],
                  ),
      ),
    );
  }
}

class _RequestList extends ConsumerWidget {
  final List<SparringRequestModel> requests;
  final bool incoming;
  final String emptyText;

  const _RequestList({required this.requests, required this.incoming, required this.emptyText});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => ref.read(sparringInboxProvider.notifier).load(),
      child: requests.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(emptyText, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: requests.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _RequestCard(request: requests[i], incoming: incoming),
            ),
    );
  }
}

class _RequestCard extends ConsumerWidget {
  final SparringRequestModel request;
  final bool incoming;

  const _RequestCard({required this.request, required this.incoming});

  String _statusLabel(AppLocalizations l10n) {
    switch (request.status) {
      case 'accepted':
        return l10n.sparringStatusAccepted;
      case 'declined':
        return l10n.sparringStatusDeclined;
      case 'cancelled':
        return l10n.sparringStatusCancelled;
      case 'completed':
        return l10n.sparringStatusCompleted;
      default:
        return l10n.sparringStatusPending;
    }
  }

  Color _statusColor() {
    switch (request.status) {
      case 'accepted':
        return const Color(0xFF10B981);
      case 'declined':
      case 'cancelled':
        return const Color(0xFFEF4444);
      case 'completed':
        return const Color(0xFF3B82F6);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  Future<void> _run(BuildContext context, WidgetRef ref, String action) async {
    final error = await ref.read(sparringInboxProvider.notifier).respond(request.id, action);
    if (error != null && context.mounted) showMessage(context, error);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final UserModel other = incoming ? request.requester : request.recipient;
    final statusColor = _statusColor();
    final when = request.scheduledAt;
    final place = request.location;

    final actions = <Widget>[];
    if (incoming && request.isPending) {
      actions.addAll([
        FilledButton(onPressed: () => _run(context, ref, 'accept'), child: Text(l10n.sparringActionAccept)),
        OutlinedButton(onPressed: () => _run(context, ref, 'decline'), child: Text(l10n.sparringActionDecline)),
      ]);
    }
    if (!incoming && (request.isPending || request.isAccepted)) {
      actions.add(OutlinedButton(onPressed: () => _run(context, ref, 'cancel'), child: Text(l10n.sparringActionCancel)));
    }
    if (request.isAccepted) {
      actions.add(FilledButton.tonal(onPressed: () => _run(context, ref, 'complete'), child: Text(l10n.sparringActionComplete)));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => context.push('/u/${other.username}'),
              child: Row(
                children: [
                  RoundedAvatar(url: other.avatarUrl, accent: accent, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(other.fullName, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                        Text('@${other.username}', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusLabel(l10n),
                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            if (when != null || (place != null && place.isNotEmpty)) ...[
              const SizedBox(height: 10),
              if (when != null)
                Row(children: [
                  Icon(Icons.event, size: 16, color: muted),
                  const SizedBox(width: 6),
                  Text(formatDateTime(context, when), style: theme.textTheme.bodySmall),
                ]),
              if (place != null && place.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Icon(Icons.place_outlined, size: 16, color: muted),
                    const SizedBox(width: 6),
                    Expanded(child: Text(place, style: theme.textTheme.bodySmall)),
                  ]),
                ),
            ],
            if (request.message != null && request.message!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(request.message!, style: theme.textTheme.bodyMedium),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}
