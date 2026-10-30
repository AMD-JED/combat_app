import 'package:flutter_test/flutter_test.dart';

import 'package:combat_app_frontend/models/coach_model.dart';
import 'package:combat_app_frontend/models/reminder_model.dart';
import 'package:combat_app_frontend/models/training_session_model.dart';
import 'package:combat_app_frontend/providers/training_provider.dart';

Map<String, dynamic> _session(int id, DateTime date, {String type = 'sparring'}) => {
      'id': id,
      'session_type': type,
      'duration_minutes': 60,
      'intensity': 4,
      'session_date': date.toUtc().toIso8601String(),
      'gym_id': 2,
    };

Map<String, dynamic> _reminder(int id, int sessionId, {String lead = '30m'}) => {
      'id': id,
      'session_id': sessionId,
      'lead_time': lead,
      'remind_at': '2026-11-01T10:00:00',
      'sent': false,
      'created_at': '2026-10-30T10:00:00',
    };

void main() {
  group('TrainingSessionModel', () {
    test('reads gym and detects planned sessions', () {
      final future = TrainingSessionModel.fromJson(_session(1, DateTime.now().add(const Duration(days: 2))));
      final past = TrainingSessionModel.fromJson(_session(2, DateTime.now().subtract(const Duration(days: 2))));
      expect(future.isPlanned, isTrue);
      expect(past.isPlanned, isFalse);
      expect(future.gymId, 2);
      expect(future.sessionType, TrainingSessionType.sparring);
    });

    test('naive timestamps are treated as UTC', () {
      final s = TrainingSessionModel.fromJson({
        ..._session(1, DateTime.now()),
        'session_date': '2026-10-20T18:00:00',
      });
      expect(s.sessionDate.toUtc(), DateTime.utc(2026, 10, 20, 18));
    });
  });

  group('TrainingState', () {
    final now = DateTime.now();
    final state = TrainingState(
      sessions: [
        TrainingSessionModel.fromJson(_session(1, now.add(const Duration(days: 5)))),
        TrainingSessionModel.fromJson(_session(2, now.add(const Duration(days: 1)))),
        TrainingSessionModel.fromJson(_session(3, now.subtract(const Duration(days: 1)))),
      ],
      reminders: [
        ReminderModel.fromJson(_reminder(10, 2)),
        ReminderModel.fromJson(_reminder(11, 2, lead: '1h')),
        ReminderModel.fromJson(_reminder(12, 1)),
      ],
    );

    test('upcoming is soonest first, history is the rest', () {
      expect(state.upcoming.map((s) => s.id), [2, 1]);
      expect(state.history.map((s) => s.id), [3]);
    });

    test('reminders are grouped per session', () {
      expect(state.remindersFor(2).map((r) => r.id), [10, 11]);
      expect(state.remindersFor(3), isEmpty);
      expect(state.sessionById(1)!.id, 1);
      expect(state.sessionById(99), isNull);
    });
  });

  test('ReminderModel lead times match the backend enum order', () {
    expect(ReminderModel.leadTimes, ['exact', '15m', '30m', '1h', '2h', '1d']);
    expect(ReminderModel.leadMinutes['1d'], 1440);
    expect(ReminderModel.fromJson(_reminder(1, 1, lead: '2h')).leadTime, '2h');
  });

  test('CoachReply parses both stored messages', () {
    final reply = CoachReply.fromJson({
      'conversation_id': 5,
      'conversation_title': 'Hi',
      'user_message': {'id': 1, 'role': 'user', 'content': 'Hello', 'created_at': '2026-10-30T10:00:00'},
      'assistant_message': {'id': 2, 'role': 'assistant', 'content': 'Hi!', 'created_at': '2026-10-30T10:00:05'},
    });
    expect(reply.conversationId, 5);
    expect(reply.userMessage.isUser, isTrue);
    expect(reply.assistantMessage.isUser, isFalse);
    expect(reply.assistantMessage.content, 'Hi!');
  });
}
