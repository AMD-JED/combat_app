import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:combat_app_frontend/l10n/app_localizations_en.dart';
import 'package:combat_app_frontend/models/athlete_result_model.dart';
import 'package:combat_app_frontend/models/group_session_model.dart';
import 'package:combat_app_frontend/models/gym_model.dart';
import 'package:combat_app_frontend/models/open_mat_model.dart';
import 'package:combat_app_frontend/providers/search_provider.dart';
import 'package:combat_app_frontend/screens/search/widgets/search_helpers.dart';

Map<String, dynamic> _user({int id = 5, String username = 'coach'}) => {
      'id': id,
      'username': username,
      'full_name': 'Coach Karim',
      'sport_type': null,
      'weight_class': null,
      'belt_rank': 'Black belt',
      'gym_affiliation': null,
      'coach_name': null,
      'bio': null,
      'avatar_url': null,
      'location': 'Paris',
      'wins': 3,
      'losses': 1,
      'draws': 0,
      'is_coach': true,
      'created_at': '2026-10-01T10:00:00',
    };

void main() {
  final l10n = AppLocalizationsEn();

  group('GymModel.fromJson', () {
    test('reads owner, sports, member count and membership', () {
      final gym = GymModel.fromJson({
        'id': 1,
        'name': 'Atlas',
        'description': 'Boxing',
        'location': 'Paris',
        'sports': ['combat', 'running'],
        'contact_phone': null,
        'contact_email': null,
        'owner': _user(),
        'member_count': 12,
        'is_member': true,
      });
      expect(gym.sports, ['combat', 'running']);
      expect(gym.owner?.username, 'coach');
      expect(gym.memberCount, 12);
      expect(gym.isMember, isTrue);
    });

    test('tolerates a missing owner and missing is_member', () {
      final gym = GymModel.fromJson({'id': 2, 'name': 'Solo', 'owner': null, 'sports': []});
      expect(gym.owner, isNull);
      expect(gym.isMember, isFalse);
      expect(gym.memberCount, 0);
    });
  });

  group('OpenMatModel', () {
    test('parses a recurring slot', () {
      final om = OpenMatModel.fromJson({
        'id': 1,
        'gym_id': 1,
        'gym_name': 'Atlas',
        'title': 'Rolls',
        'is_recurring': true,
        'recurrence_day': 'saturday',
        'start_time': '10:00:00',
        'end_time': '12:30:00',
        'event_datetime': null,
        'rsvp_count': 4,
        'is_rsvped_by_me': true,
      });
      expect(om.start, const TimeOfDay(hour: 10, minute: 0));
      expect(om.end, const TimeOfDay(hour: 12, minute: 30));
      expect(om.isRsvpedByMe, isTrue);
      expect(weekdayLabel(l10n, om.recurrenceDay), 'Saturday');
    });

    test('parseTime rejects malformed values', () {
      expect(OpenMatModel.parseTime(null), isNull);
      expect(OpenMatModel.parseTime('soon'), isNull);
      expect(OpenMatModel.parseTime('9:5'), const TimeOfDay(hour: 9, minute: 5));
    });
  });

  group('GroupSessionModel', () {
    Map<String, dynamic> json({int slots = 2, int? price = 1500}) => {
          'id': 9,
          'gym_id': 1,
          'gym_name': 'Atlas',
          'title': 'Sparring Hard',
          'category': 'Sparring',
          'sport': 'combat',
          'starts_at': '2026-10-20T17:00:00Z',
          'duration_minutes': 90,
          'intensity': 'intense',
          'capacity': 12,
          'enrolled_count': 12 - slots,
          'slots_left': slots,
          'price_cents': price,
          'currency': 'EUR',
          'coach_id': 5,
          'coach_name': 'Coach Karim',
          'location': 'Paris',
          'is_enrolled_by_me': false,
        };

    test('parses and reports fullness', () {
      expect(GroupSessionModel.fromJson(json()).isFull, isFalse);
      expect(GroupSessionModel.fromJson(json(slots: 0)).isFull, isTrue);
    });

    test('formats prices', () {
      expect(formatPrice(l10n, 1500, 'EUR'), '15 €');
      expect(formatPrice(l10n, 1250, 'EUR'), '12.50 €');
      expect(formatPrice(l10n, 0, 'EUR'), 'Free');
      expect(formatPrice(l10n, null, 'EUR'), isNull);
      expect(formatPrice(l10n, 900, 'CHF'), '9 CHF');
    });

    test('labels intensities, unknown values fall back to moderate', () {
      expect(intensityLabel(l10n, 'elite'), 'Elite');
      expect(intensityLabel(l10n, 'whatever'), 'Moderate');
    });
  });

  group('AthleteResult', () {
    test('reads a sparring suggestion with its match score', () {
      final r = AthleteResult.fromSuggestionJson({
        'user': _user(id: 8, username: 'rival'),
        'shared_sport': 'combat',
        'match_score': 3,
      });
      expect(r.user.username, 'rival');
      expect(r.matchScore, 3);
    });
  });

  group('SearchState', () {
    test('shows suggestions until the query has 2+ characters', () {
      expect(SearchState().showsSuggestions, isTrue);
      expect(SearchState(query: 'a').showsSuggestions, isTrue);
      expect(SearchState(query: 'ab').showsSuggestions, isFalse);
    });

    test('copyWith keeps and clears the sport filter', () {
      final withSport = SearchState().copyWith(sportSlug: 'combat');
      expect(withSport.sportSlug, 'combat');
      expect(withSport.copyWith(query: 'x').sportSlug, 'combat');
      expect(withSport.copyWith(clearSport: true).sportSlug, isNull);
    });

    test('sections start empty and independent', () {
      final s = SearchState();
      expect(s.gyms.items, isEmpty);
      expect(identical(s.gyms.items, s.sessions.items), isFalse);
    });
  });
}
