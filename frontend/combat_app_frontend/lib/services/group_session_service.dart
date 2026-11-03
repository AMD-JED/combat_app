import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/group_session_model.dart';

/// Talks to `app/api/v1/endpoints/group_sessions.py`.
class GroupSessionService {
  final Dio _dio = ApiClient.instance.dio;

  /// GET /group-sessions/?q=&sport=&skip=&limit= — upcoming, soonest first.
  Future<List<GroupSessionModel>> list({String? query, String? sport, int skip = 0, int limit = 20}) async {
    try {
      final response = await _dio.get(
        ApiConfig.groupSessions,
        queryParameters: {
          if (query != null && query.isNotEmpty) 'q': query,
          if (sport != null) 'sport': sport,
          'skip': skip,
          'limit': limit,
        },
      );
      return (response.data as List)
          .map((e) => GroupSessionModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<GroupSessionModel> getById(int id) async {
    try {
      final response = await _dio.get(ApiConfig.groupSessionById(id));
      return GroupSessionModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Enrols / cancels and returns the refreshed session. A full session
  /// answers 409 ("This session is full") — surfaced as an [ApiException]
  /// with `statusCode == 409` so the UI can show a friendlier message.
  Future<GroupSessionModel> setEnrolled(GroupSessionModel session, {required bool enrolled}) async {
    try {
      if (enrolled) {
        await _dio.post(ApiConfig.groupSessionJoin(session.id));
      } else {
        await _dio.delete(ApiConfig.groupSessionJoin(session.id));
      }
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
    return getById(session.id);
  }

  /// DELETE — gym owner only.
  Future<void> delete(int id) async {
    try {
      await _dio.delete(ApiConfig.groupSessionById(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
