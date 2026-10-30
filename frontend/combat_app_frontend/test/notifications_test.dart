import 'package:flutter_test/flutter_test.dart';

import 'package:combat_app_frontend/l10n/app_localizations_en.dart';
import 'package:combat_app_frontend/models/notification_model.dart';
import 'package:combat_app_frontend/screens/notifications/notifications_screen.dart';

Map<String, dynamic> _actor() => {
      'id': 7,
      'username': 'rival',
      'full_name': 'Karim Rival',
      'sport_type': null,
      'weight_class': null,
      'belt_rank': null,
      'gym_affiliation': null,
      'coach_name': null,
      'bio': null,
      'avatar_url': null,
      'location': null,
      'wins': 0,
      'losses': 0,
      'draws': 0,
      'is_coach': false,
      'created_at': '2026-10-01T10:00:00',
    };

Map<String, dynamic> _notif({
  int id = 1,
  String type = 'reaction',
  Map<String, dynamic>? actor,
  Map<String, dynamic> data = const {},
  bool isRead = false,
}) =>
    {
      'id': id,
      'actor': actor,
      'type': type,
      'title': 'Server title',
      'body': 'Server body',
      'data': data,
      'is_read': isRead,
      'created_at': '2026-10-28T10:00:00',
    };

void main() {
  final l10n = AppLocalizationsEn();

  test('fromJson reads actor, data and read flag', () {
    final n = NotificationModel.fromJson(_notif(actor: _actor(), data: {'post_id': 3}));
    expect(n.actor!.username, 'rival');
    expect(n.data['post_id'], 3);
    expect(n.isRead, isFalse);
    expect(n.createdAt.toUtc(), DateTime.utc(2026, 10, 28, 10));
  });

  test('copyWith(isRead) keeps everything else', () {
    final n = NotificationModel.fromJson(_notif(actor: _actor()));
    final read = n.copyWith(isRead: true);
    expect(read.isRead, isTrue);
    expect(read.id, n.id);
    expect(read.actor!.username, 'rival');
  });

  group('notificationText', () {
    test('localizes known types with the actor name', () {
      expect(
        notificationText(l10n, NotificationModel.fromJson(_notif(type: 'comment', actor: _actor()))),
        'Karim Rival commented on your content',
      );
      expect(
        notificationText(l10n, NotificationModel.fromJson(_notif(type: 'sparring_request', actor: _actor()))),
        'Karim Rival wants to spar with you',
      );
    });

    test('sparring responses depend on the status', () {
      String text(String status) => notificationText(
            l10n,
            NotificationModel.fromJson(
              _notif(type: 'sparring_response', actor: _actor(), data: {'status': status}),
            ),
          );
      expect(text('accepted'), 'Karim Rival accepted your sparring request');
      expect(text('declined'), 'Karim Rival declined your sparring request');
    });

    test('falls back to the stored body without an actor or for reminders', () {
      expect(notificationText(l10n, NotificationModel.fromJson(_notif(type: 'reaction'))), 'Server body');
      expect(
        notificationText(l10n, NotificationModel.fromJson(_notif(type: 'session_reminder', actor: _actor()))),
        'Server body',
      );
    });
  });
}
