import 'package:flutter_test/flutter_test.dart';

import 'package:combat_app_frontend/models/sparring_request_model.dart';
import 'package:combat_app_frontend/providers/sparring_provider.dart';

Map<String, dynamic> _user(int id, String username) => {
      'id': id,
      'username': username,
      'full_name': 'Fighter $id',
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

Map<String, dynamic> _request({int id = 1, String status = 'pending', String? scheduledAt}) => {
      'id': id,
      'requester': _user(1, 'amdjed'),
      'recipient': _user(2, 'rival'),
      'status': status,
      'message': 'Let us spar',
      'scheduled_at': scheduledAt,
      'location': 'Atlas Gym',
      'gym_id': 4,
      'open_mat_id': null,
      'created_at': '2026-10-17T09:00:00',
      'updated_at': null,
    };

void main() {
  group('SparringRequestModel.fromJson', () {
    test('reads people, status and place', () {
      final r = SparringRequestModel.fromJson(_request());
      expect(r.requester.username, 'amdjed');
      expect(r.recipient.username, 'rival');
      expect(r.isPending, isTrue);
      expect(r.isAccepted, isFalse);
      expect(r.location, 'Atlas Gym');
      expect(r.gymId, 4);
      expect(r.scheduledAt, isNull);
    });

    test('naive timestamps are treated as UTC', () {
      final r = SparringRequestModel.fromJson(_request(scheduledAt: '2026-10-20T18:00:00'));
      expect(r.scheduledAt!.toUtc(), DateTime.utc(2026, 10, 20, 18));
    });

    test('timestamps with a zone keep their instant', () {
      final r = SparringRequestModel.fromJson(_request(scheduledAt: '2026-10-20T18:00:00+02:00'));
      expect(r.scheduledAt!.toUtc(), DateTime.utc(2026, 10, 20, 16));
    });
  });

  group('SparringInboxState', () {
    test('counts only pending incoming requests', () {
      final state = SparringInboxState(
        incoming: [
          SparringRequestModel.fromJson(_request(id: 1)),
          SparringRequestModel.fromJson(_request(id: 2, status: 'accepted')),
          SparringRequestModel.fromJson(_request(id: 3, status: 'declined')),
        ],
        outgoing: [SparringRequestModel.fromJson(_request(id: 4))],
      );
      expect(state.pendingIncoming, 1);
    });
  });
}
