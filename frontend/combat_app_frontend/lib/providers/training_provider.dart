import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_exception.dart';
import '../models/reminder_model.dart';
import '../models/training_session_model.dart';
import '../services/reminder_service.dart';
import '../services/training_service.dart';
import 'auth_provider.dart';

class TrainingState {
  final List<TrainingSessionModel> sessions; // newest first
  final List<ReminderModel> reminders;
  final bool loading;
  final String? error;

  const TrainingState({
    this.sessions = const [],
    this.reminders = const [],
    this.loading = false,
    this.error,
  });

  /// Planned sessions, soonest first.
  List<TrainingSessionModel> get upcoming {
    final list = sessions.where((s) => s.isPlanned).toList();
    list.sort((a, b) => a.sessionDate.compareTo(b.sessionDate));
    return list;
  }

  List<TrainingSessionModel> get history => sessions.where((s) => !s.isPlanned).toList();

  List<ReminderModel> remindersFor(int sessionId) =>
      reminders.where((r) => r.sessionId == sessionId).toList();

  TrainingSessionModel? sessionById(int id) {
    for (final s in sessions) {
      if (s.id == id) return s;
    }
    return null;
  }

  TrainingState copyWith({
    List<TrainingSessionModel>? sessions,
    List<ReminderModel>? reminders,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return TrainingState(
      sessions: sessions ?? this.sessions,
      reminders: reminders ?? this.reminders,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class TrainingNotifier extends StateNotifier<TrainingState> {
  TrainingNotifier({TrainingService? training, ReminderService? reminders})
      : _training = training ?? TrainingService(),
        _reminders = reminders ?? ReminderService(),
        super(const TrainingState());

  final TrainingService _training;
  final ReminderService _reminders;

  static String _message(Object e) => e is ApiException ? e.message : e.toString();

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final results = await Future.wait([_training.getMySessions(limit: 100), _reminders.list()]);
      state = state.copyWith(
        sessions: results[0] as List<TrainingSessionModel>,
        reminders: results[1] as List<ReminderModel>,
        loading: false,
      );
    } catch (e) {
      state = state.copyWith(loading: false, error: _message(e));
    }
  }

  /// Returns the created session, or throws an [ApiException] the caller shows.
  Future<TrainingSessionModel> create({
    required TrainingSessionType type,
    required int durationMinutes,
    int? intensity,
    String? notes,
    DateTime? sessionDate,
    int? gymId,
  }) async {
    final created = await _training.createSession(
      type: type,
      durationMinutes: durationMinutes,
      intensity: intensity,
      notes: notes,
      sessionDate: sessionDate,
      gymId: gymId,
    );
    final sessions = [created, ...state.sessions]..sort((a, b) => b.sessionDate.compareTo(a.sessionDate));
    state = state.copyWith(sessions: sessions);
    return created;
  }

  /// Returns an error message, or null on success.
  Future<String?> deleteSession(int id) async {
    try {
      await _training.deleteSession(id);
      state = state.copyWith(
        sessions: state.sessions.where((s) => s.id != id).toList(),
        // Reminders of a deleted session are cascaded away by the backend.
        reminders: state.reminders.where((r) => r.sessionId != id).toList(),
      );
      return null;
    } catch (e) {
      return _message(e);
    }
  }

  Future<String?> addReminder(int sessionId, String leadTime) async {
    try {
      final reminder = await _reminders.create(sessionId, leadTime);
      state = state.copyWith(reminders: [...state.reminders, reminder]);
      return null;
    } catch (e) {
      return _message(e);
    }
  }

  Future<String?> deleteReminder(int id) async {
    try {
      await _reminders.delete(id);
      state = state.copyWith(reminders: state.reminders.where((r) => r.id != id).toList());
      return null;
    } catch (e) {
      return _message(e);
    }
  }
}

final trainingProvider =
    StateNotifierProvider<TrainingNotifier, TrainingState>((ref) {
  // Fresh (empty) state per account: rebuilt whenever the signed-in user changes.
  ref.watch(authProvider.select((s) => s.user?.id));
  return TrainingNotifier();
});
