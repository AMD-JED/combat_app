import 'package:combat_app_frontend/models/program_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a program detail and computes progress', () {
    final p = Program.fromJson({
      'id': 1, 'coach_id': 2, 'coach_name': 'Coach', 'title': 'Boxing 101',
      'description': null, 'is_published': true, 'weeks': 1, 'days_count': 2,
      'completed_count': 1, 'is_enrolled': true, 'enrolled_count': 3,
      'days': [
        {
          'id': 5, 'week_number': 1, 'day_number': 1, 'title': null, 'completed': true,
          'exercises': [
            {'name': 'Jab', 'sets': 3, 'reps': '3 min', 'rest_seconds': 60}
          ],
        }
      ],
    });
    expect(p.progress, 0.5);
    expect(p.days.single.exercises.single.toJson()['rest_seconds'], 60);
  });
}
