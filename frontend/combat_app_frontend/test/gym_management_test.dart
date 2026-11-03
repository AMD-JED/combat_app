import 'package:flutter_test/flutter_test.dart';

import 'package:combat_app_frontend/screens/gyms/group_session_form_screen.dart';

void main() {
  group('parsePriceCents', () {
    test('blank means no price', () {
      expect(parsePriceCents(''), isNull);
      expect(parsePriceCents('   '), isNull);
    });

    test('whole and decimal euros become cents', () {
      expect(parsePriceCents('15'), 1500);
      expect(parsePriceCents('12.50'), 1250);
      expect(parsePriceCents('12,5'), 1250);
      expect(parsePriceCents('0'), 0);
    });

    test('invalid or negative prices are rejected with -1', () {
      expect(parsePriceCents('abc'), -1);
      expect(parsePriceCents('-3'), -1);
    });
  });
}

