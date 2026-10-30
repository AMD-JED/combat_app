import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/notification_model.dart';

/// Talks to `app/api/v1/endpoints/notifications.py`.
class NotificationService {
  final Dio _dio = ApiClient.instance.dio;

  Future<List<NotificationModel>> list({int skip = 0, int limit = 50}) async {
    try {
      final response = await _dio.get(
        ApiConfig.notifications,
        queryParameters: {'skip': skip, 'limit': limit},
      );
      return (response.data as List)
          .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<int> unreadCount() async {
    try {
      final response = await _dio.get(ApiConfig.notificationsUnreadCount);
      return ((response.data as Map<String, dynamic>)['unread_count'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> markRead(int id) async {
    try {
      await _dio.post(ApiConfig.notificationRead(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> markAllRead() async {
    try {
      await _dio.post(ApiConfig.notificationsReadAll);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> delete(int id) async {
    try {
      await _dio.delete(ApiConfig.notificationById(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
