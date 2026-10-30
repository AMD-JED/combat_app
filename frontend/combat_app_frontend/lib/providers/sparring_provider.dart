import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_exception.dart';
import '../models/sparring_request_model.dart';
import '../services/sparring_service.dart';
import 'auth_provider.dart';

class SparringInboxState {
  final List<SparringRequestModel> incoming;
  final List<SparringRequestModel> outgoing;
  final bool loading;
  final String? error;

  const SparringInboxState({
    this.incoming = const [],
    this.outgoing = const [],
    this.loading = false,
    this.error,
  });

  /// Requests waiting for MY answer — drives the badge in the feed header.
  int get pendingIncoming => incoming.where((r) => r.isPending).length;

  SparringInboxState copyWith({
    List<SparringRequestModel>? incoming,
    List<SparringRequestModel>? outgoing,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return SparringInboxState(
      incoming: incoming ?? this.incoming,
      outgoing: outgoing ?? this.outgoing,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SparringInboxNotifier extends StateNotifier<SparringInboxState> {
  SparringInboxNotifier({SparringService? service})
      : _service = service ?? SparringService(),
        super(const SparringInboxState());

  final SparringService _service;

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final results = await Future.wait([_service.incoming(), _service.outgoing()]);
      state = state.copyWith(incoming: results[0], outgoing: results[1], loading: false);
    } catch (e) {
      state = state.copyWith(loading: false, error: _message(e));
    }
  }

  /// Runs [action] on a request and swaps the updated row into both lists.
  /// Returns an error message, or null on success.
  Future<String?> respond(int id, String action) async {
    try {
      final updated = await _service.respond(id, action);
      List<SparringRequestModel> swap(List<SparringRequestModel> list) =>
          [for (final r in list) r.id == id ? updated : r];
      state = state.copyWith(incoming: swap(state.incoming), outgoing: swap(state.outgoing));
      return null;
    } catch (e) {
      return _message(e);
    }
  }

  static String _message(Object e) => e is ApiException ? e.message : e.toString();
}

final sparringInboxProvider =
    StateNotifierProvider<SparringInboxNotifier, SparringInboxState>((ref) {
  // Fresh (empty) state per account: rebuilt whenever the signed-in user changes.
  ref.watch(authProvider.select((s) => s.user?.id));
  return SparringInboxNotifier();
});
