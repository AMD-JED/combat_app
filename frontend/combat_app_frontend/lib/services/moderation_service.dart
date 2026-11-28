import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/user_model.dart';

/// Block / report / in-app feedback (`app/api/v1/endpoints/moderation.py`).
class ModerationService {
  final Dio _dio = ApiClient.instance.dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> block(int userId) => _run(() => _dio.post(ApiConfig.blockUser(userId)));

  Future<void> unblock(int userId) => _run(() => _dio.delete(ApiConfig.blockUser(userId)));

  Future<List<UserModel>> blockedUsers() => _run(() async {
        final response = await _dio.get(ApiConfig.blocks);
        return (response.data as List)
            .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
            .toList();
      });

  Future<void> report({
    required String targetType,
    required int targetId,
    required String reason,
    String? details,
  }) =>
      _run(() => _dio.post(ApiConfig.reports, data: {
            'target_type': targetType,
            'target_id': targetId,
            'reason': reason,
            if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
          }));

  Future<void> sendFeedback({
    required String category,
    required String message,
    int? rating,
    required String appVersion,
    required String platform,
  }) =>
      _run(() => _dio.post(ApiConfig.feedback, data: {
            'category': category,
            'message': message.trim(),
            if (rating != null) 'rating': rating,
            'app_version': appVersion,
            'platform': platform,
          }));
}
