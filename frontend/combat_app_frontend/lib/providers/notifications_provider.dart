import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_exception.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import 'auth_provider.dart';

class NotificationsState {
  final List<NotificationModel> items;
  final int unreadCount;
  final bool loading;
  final String? error;

  const NotificationsState({
    this.items = const [],
    this.unreadCount = 0,
    this.loading = false,
    this.error,
  });

  NotificationsState copyWith({
    List<NotificationModel>? items,
    int? unreadCount,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class NotificationsNotifier extends StateNotifier<NotificationsState> {
  NotificationsNotifier({NotificationService? service})
      : _service = service ?? NotificationService(),
        super(const NotificationsState());

  final NotificationService _service;

  /// Cheap call used on app start / resume: only refreshes the badge number.
  Future<void> refreshCount() async {
    try {
      final count = await _service.unreadCount();
      state = state.copyWith(unreadCount: count);
    } catch (_) {
      // The badge is a convenience; stay silent when offline.
    }
  }

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final results = await Future.wait([_service.list(), _service.unreadCount()]);
      state = state.copyWith(
        items: results[0] as List<NotificationModel>,
        unreadCount: results[1] as int,
        loading: false,
      );
    } catch (e) {
      state = state.copyWith(loading: false, error: e is ApiException ? e.message : e.toString());
    }
  }

  Future<void> markRead(NotificationModel n) async {
    if (n.isRead) return;
    state = state.copyWith(
      items: [for (final i in state.items) i.id == n.id ? i.copyWith(isRead: true) : i],
      unreadCount: (state.unreadCount - 1).clamp(0, 1 << 30),
    );
    try {
      await _service.markRead(n.id);
    } catch (_) {
      await refreshCount();
    }
  }

  Future<void> markAllRead() async {
    final previous = state;
    state = state.copyWith(
      items: [for (final i in state.items) i.copyWith(isRead: true)],
      unreadCount: 0,
    );
    try {
      await _service.markAllRead();
    } catch (_) {
      state = previous;
    }
  }

  Future<void> delete(NotificationModel n) async {
    final previous = state;
    state = state.copyWith(
      items: state.items.where((i) => i.id != n.id).toList(),
      unreadCount: n.isRead ? state.unreadCount : (state.unreadCount - 1).clamp(0, 1 << 30),
    );
    try {
      await _service.delete(n.id);
    } catch (_) {
      state = previous;
    }
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, NotificationsState>((ref) {
  // Fresh (empty) state per account: rebuilt whenever the signed-in user changes.
  ref.watch(authProvider.select((s) => s.user?.id));
  return NotificationsNotifier();
});
