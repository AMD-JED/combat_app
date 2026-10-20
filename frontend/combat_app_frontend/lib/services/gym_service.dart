import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/group_session_model.dart';
import '../models/gym_model.dart';
import '../models/open_mat_model.dart';

/// Talks to `app/api/v1/endpoints/gyms.py`.
class GymService {
  final Dio _dio = ApiClient.instance.dio;

  /// GET /gyms/?q=&sport=&skip=&limit= — active gyms, newest first.
  Future<List<GymModel>> list({String? query, String? sport, int skip = 0, int limit = 20}) async {
    try {
      final response = await _dio.get(
        ApiConfig.gyms,
        queryParameters: {
          if (query != null && query.isNotEmpty) 'q': query,
          if (sport != null) 'sport': sport,
          'skip': skip,
          'limit': limit,
        },
      );
      return (response.data as List)
          .map((e) => GymModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<GymModel> getById(int id) async {
    try {
      final response = await _dio.get(ApiConfig.gymById(id));
      return GymModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// POST /gyms/{id}/join (400 "Already a member" is surfaced as ApiException).
  Future<void> join(int id) async {
    try {
      await _dio.post(ApiConfig.gymJoin(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// DELETE /gyms/{id}/leave (the owner cannot leave).
  Future<void> leave(int id) async {
    try {
      await _dio.delete(ApiConfig.gymLeave(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<OpenMatModel>> openMats(int gymId) async {
    try {
      final response = await _dio.get(ApiConfig.gymOpenMats(gymId));
      return (response.data as List)
          .map((e) => OpenMatModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Upcoming group sessions of one gym, soonest first.
  Future<List<GroupSessionModel>> sessions(int gymId) async {
    try {
      final response = await _dio.get(ApiConfig.gymSessions(gymId));
      return (response.data as List)
          .map((e) => GroupSessionModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
