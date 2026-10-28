import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/athlete_result_model.dart';
import '../models/sparring_request_model.dart';

/// Talks to `app/api/v1/endpoints/sparring.py`: automatic suggestions plus
/// the direct request flow (send, inbox, outbox, accept/decline/cancel/complete).
class SparringService {
  final Dio _dio = ApiClient.instance.dio;

  /// GET /sparring/suggestions — needs a 'combat' sport profile; otherwise
  /// the backend answers 400, which callers treat as "no suggestions".
  Future<List<AthleteResult>> suggestions({int limit = 20}) async {
    try {
      final response = await _dio.get(
        ApiConfig.sparringSuggestions,
        queryParameters: {'limit': limit},
      );
      return (response.data as List)
          .map((e) => AthleteResult.fromSuggestionJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// POST /sparring/requests — a direct request to one athlete.
  Future<SparringRequestModel> createRequest({
    required int recipientId,
    String? message,
    DateTime? scheduledAt,
    String? location,
    int? gymId,
  }) async {
    try {
      final response = await _dio.post(
        ApiConfig.sparringRequests,
        data: {
          'recipient_id': recipientId,
          if (message != null && message.isNotEmpty) 'message': message,
          if (scheduledAt != null) 'scheduled_at': scheduledAt.toUtc().toIso8601String(),
          if (location != null && location.isNotEmpty) 'location': location,
          if (gymId != null) 'gym_id': gymId,
        },
      );
      return SparringRequestModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<SparringRequestModel>> incoming() => _list(ApiConfig.sparringIncoming);

  Future<List<SparringRequestModel>> outgoing() => _list(ApiConfig.sparringOutgoing);

  Future<List<SparringRequestModel>> _list(String path) async {
    try {
      final response = await _dio.get(path);
      return (response.data as List)
          .map((e) => SparringRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// POST /sparring/requests/{id}/respond with accept|decline|cancel|complete.
  Future<SparringRequestModel> respond(int id, String action) async {
    try {
      final response = await _dio.post(ApiConfig.sparringRespond(id), data: {'action': action});
      return SparringRequestModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
