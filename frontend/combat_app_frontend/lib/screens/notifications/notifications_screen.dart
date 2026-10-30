import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';
import '../../models/notification_model.dart';
import '../../providers/notifications_provider.dart';
import '../feed/widgets/feed_helpers.dart';
import '../search/widgets/search_helpers.dart';

/// Localized one-line text of a notification. The backend stores English
/// `title`/`body`, so known types are rebuilt from the actor's name and fall
/// back to the stored body for anything else (e.g. session reminders).
String notificationText(AppLocalizations l10n, NotificationModel n) {
  final name = n.actor?.fullName;
  if (name == null || name.isEmpty) return n.body.isNotEmpty ? n.body : n.title;
  switch (n.type) {
    case 'reaction':
      return l10n.notifReaction(name);
    case 'comment':
      return l10n.notifComment(name);
    case 'sparring_request':
      return l10n.notifSparringRequest(name);
    case 'sparring_response':
      switch (n.data['status']) {
        case 'accepted':
          return l10n.notifSparringAccepted(name);
        case 'declined':
          return l10n.notifSparringDeclined(name);
        default:
          return l10n.notifSparringUpdated(name);
      }
    case 'message':
      return l10n.notifMessage(name);
    default:
      return n.body.isNotEmpty ? n.body : n.title;
  }
}

IconData notificationIcon(String type) {
  switch (type) {
    case 'reaction':
      return Icons.local_fire_department_outlined;
    case 'comment':
      return Icons.chat_bubble_outline;
    case 'sparring_request':
    case 'sparring_response':
      return Icons.sports_mma_outlined;
    case 'message':
      return Icons.mail_outline;
    case 'session_reminder':
      return Icons.alarm;
    default:
      return Icons.notifications_none;
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(notificationsProvider.notifier).load());
  }

  Future<void> _open(NotificationModel n) async {
    ref.read(notificationsProvider.notifier).markRead(n);
    final actor = n.actor;
    switch (n.type) {
      case 'sparring_request':
      case 'sparring_response':
        context.push('/sparring');
      case 'message':
        if (actor != null) await openChatWith(context, actor);
      case 'reaction':
      case 'comment':
        if (actor != null) context.push('/u/${actor.username}');
      case 'session_reminder':
        context.push('/training');
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final state = ref.watch(notificationsProvider);

    Widget body;
    if (state.loading && state.items.isEmpty) {
      body = Center(child: CircularProgressIndicator(color: accent));
    } else if (state.error != null && state.items.isEmpty) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(state.error!, textAlign: TextAlign.center),
            ),
            TextButton(
              onPressed: () => ref.read(notificationsProvider.notifier).load(),
              child: Text(l10n.retryButton),
            ),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: () => ref.read(notificationsProvider.notifier).load(),
        child: state.items.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                  Icon(Icons.notifications_none, size: 48, color: muted),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(l10n.notificationsEmpty, textAlign: TextAlign.center),
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: state.items.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: theme.dividerColor),
                itemBuilder: (context, i) {
                  final n = state.items[i];
                  return Dismissible(
                    key: ValueKey('notif-${n.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: const Color(0xFFEF4444),
                      alignment: AlignmentDirectional.centerEnd,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    onDismissed: (_) => ref.read(notificationsProvider.notifier).delete(n),
                    child: InkWell(
                      onTap: () => _open(n),
                      child: Container(
                        color: n.isRead ? null : accent.withValues(alpha: 0.07),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                RoundedAvatar(url: n.actor?.avatarUrl, accent: accent, size: 44),
                                PositionedDirectional(
                                  end: -4,
                                  bottom: -4,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                                    child: Icon(notificationIcon(n.type), size: 12, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    notificationText(l10n, n),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatRelativeTime(l10n, n.createdAt),
                                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                                  ),
                                ],
                              ),
                            ),
                            if (!n.isRead)
                              Container(
                                width: 9,
                                height: 9,
                                margin: const EdgeInsetsDirectional.only(start: 8, top: 6),
                                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notificationsTitle),
        actions: [
          TextButton(
            onPressed: state.unreadCount > 0
                ? () => ref.read(notificationsProvider.notifier).markAllRead()
                : null,
            child: Text(l10n.notificationsMarkAllRead),
          ),
        ],
      ),
      body: body,
    );
  }
}
