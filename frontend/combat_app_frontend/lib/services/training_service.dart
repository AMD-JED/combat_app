import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/training_session_model.dart';

/// Talks to `app/api/v1/endpoints/training.py` (own sessions only — the
/// backend keeps training history private).
class TrainingService {
  final Dio _dio = ApiClient.instance.dio;

  /// GET /training/sessions?limit=... → List<TrainingSessionSummary>
  /// Always the CURRENT user's own sessions — the backend has no way to
  /// fetch another user's training history (by design: it's private).
  Future<List<TrainingSessionModel>> getMySessions({int limit = 3, int skip = 0}) async {
    try {
      final response = await _dio.get(
        ApiConfig.trainingSessions,
        queryParameters: {'limit': limit, 'skip': skip},
      );
      return (response.data as List)
          .map((e) => TrainingSessionModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// POST /training/sessions — `sessionDate` may be in the future (a planned
  /// session, which is what reminders attach to).
  Future<TrainingSessionModel> createSession({
    required TrainingSessionType type,
    required int durationMinutes,
    int? intensity,
    String? notes,
    DateTime? sessionDate,
    int? gymId,
  }) async {
    try {
      final response = await _dio.post(
        ApiConfig.trainingSessions,
        data: {
          'session_type': type.value,
          'duration_minutes': durationMinutes,
          if (intensity != null) 'intensity': intensity,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
          if (sessionDate != null) 'session_date': sessionDate.toUtc().toIso8601String(),
          if (gymId != null) 'gym_id': gymId,
        },
      );
      return TrainingSessionModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteSession(int id) async {
    try {
      await _dio.delete(ApiConfig.trainingSessionById(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
