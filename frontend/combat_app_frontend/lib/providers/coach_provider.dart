import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_exception.dart';
import '../models/coach_model.dart';
import '../services/coach_service.dart';
import 'auth_provider.dart';

class CoachState {
  final int? conversationId;
  final List<CoachMessage> messages; // oldest first
  final bool sending;
  final bool loadingConversation;
  final List<CoachConversation> history;
  final String? error;

  const CoachState({
    this.conversationId,
    this.messages = const [],
    this.sending = false,
    this.loadingConversation = false,
    this.history = const [],
    this.error,
  });

  CoachState copyWith({
    int? conversationId,
    bool clearConversation = false,
    List<CoachMessage>? messages,
    bool? sending,
    bool? loadingConversation,
    List<CoachConversation>? history,
    String? error,
    bool clearError = false,
  }) {
    return CoachState(
      conversationId: clearConversation ? null : (conversationId ?? this.conversationId),
      messages: messages ?? this.messages,
      sending: sending ?? this.sending,
      loadingConversation: loadingConversation ?? this.loadingConversation,
      history: history ?? this.history,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class CoachNotifier extends StateNotifier<CoachState> {
  CoachNotifier({CoachService? service})
      : _service = service ?? CoachService(),
        super(const CoachState());

  final CoachService _service;

  static String _message(Object e) => e is ApiException ? e.message : e.toString();

  /// Sends [text]; returns an error message (so the screen can put the text
  /// back in the input box) or null on success.
  Future<String?> send(String text, {String? language}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.sending) return null;

    // Optimistic bubble with a negative id, replaced by the stored messages.
    final temp = CoachMessage(id: -DateTime.now().millisecondsSinceEpoch, role: 'user', content: trimmed, createdAt: DateTime.now());
    state = state.copyWith(messages: [...state.messages, temp], sending: true, clearError: true);
    try {
      final reply = await _service.chat(trimmed, conversationId: state.conversationId, language: language);
      state = state.copyWith(
        conversationId: reply.conversationId,
        messages: [
          ...state.messages.where((m) => m.id != temp.id),
          reply.userMessage,
          reply.assistantMessage,
        ],
        sending: false,
      );
      return null;
    } catch (e) {
      final message = _message(e);
      state = state.copyWith(
        messages: state.messages.where((m) => m.id != temp.id).toList(),
        sending: false,
        error: message,
      );
      return message;
    }
  }

  void newChat() {
    state = state.copyWith(clearConversation: true, messages: const [], sending: false, clearError: true);
  }

  Future<void> loadHistory() async {
    try {
      state = state.copyWith(history: await _service.conversations());
    } catch (e) {
      state = state.copyWith(error: _message(e));
    }
  }

  Future<void> openConversation(int id) async {
    state = state.copyWith(loadingConversation: true, clearError: true);
    try {
      final messages = await _service.messages(id);
      state = state.copyWith(conversationId: id, messages: messages, loadingConversation: false);
    } catch (e) {
      state = state.copyWith(loadingConversation: false, error: _message(e));
    }
  }

  Future<void> deleteConversation(int id) async {
    try {
      await _service.deleteConversation(id);
      final wasOpen = state.conversationId == id;
      state = state.copyWith(
        history: state.history.where((c) => c.id != id).toList(),
        clearConversation: wasOpen,
        messages: wasOpen ? const [] : state.messages,
      );
    } catch (e) {
      state = state.copyWith(error: _message(e));
    }
  }
}

final coachProvider = StateNotifierProvider<CoachNotifier, CoachState>((ref) {
  // Fresh (empty) state per account: rebuilt whenever the signed-in user changes.
  ref.watch(authProvider.select((s) => s.user?.id));
  return CoachNotifier();
});
