import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/program_model.dart';

/// Talks to `app/api/v1/endpoints/programs.py`.
class ProgramService {
  final Dio _dio = ApiClient.instance.dio;
  static const _base = '/programs/';

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Program> _program(Future<Response<dynamic>> Function() call) => _guard(
      () async => Program.fromJson((await call()).data as Map<String, dynamic>));

  /// [scope] is `following`, `enrolled` or `mine`.
  Future<List<Program>> list(String scope, {int? coachId}) => _guard(() async {
        final r = await _dio.get(_base, queryParameters: {
          'scope': scope,
          if (coachId != null) 'coach_id': coachId,
        });
        return (r.data as List)
            .map((e) => Program.fromJson(e as Map<String, dynamic>))
            .toList();
      });

  Future<Program> get(int id) => _program(() => _dio.get('$_base$id'));

  Future<Program> create(String title, String description) => _program(() =>
      _dio.post(_base, data: {'title': title, 'description': description}));

  Future<Program> update(int id, {String? title, String? description, bool? isPublished}) =>
      _program(() => _dio.patch('$_base$id', data: {
            if (title != null) 'title': title,
            if (description != null) 'description': description,
            if (isPublished != null) 'is_published': isPublished,
          }));

  Future<void> delete(int id) => _guard(() => _dio.delete('$_base$id'));

  Future<Program> saveDay(int id, int week, int day, String title,
          List<ProgramExercise> exercises) =>
      _program(() => _dio.put('$_base$id/days/$week/$day', data: {
            'title': title.isEmpty ? null : title,
            'exercises': exercises.map((e) => e.toJson()).toList(),
          }));

  Future<Program> deleteDay(int id, int week, int day) =>
      _program(() => _dio.delete('$_base$id/days/$week/$day'));

  Future<Program> setEnrolled(int id, bool enrolled) => _program(() => enrolled
      ? _dio.post('$_base$id/enroll')
      : _dio.delete('$_base$id/enroll'));

  Future<Program> setDayCompleted(int id, int dayId, bool done) =>
      _program(() => done
          ? _dio.post('$_base$id/days/$dayId/complete')
          : _dio.delete('$_base$id/days/$dayId/complete'));
}
