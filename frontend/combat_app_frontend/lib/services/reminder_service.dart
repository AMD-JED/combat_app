import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/reminder_model.dart';

/// Talks to `app/api/v1/endpoints/reminders.py`.
class ReminderService {
  final Dio _dio = ApiClient.instance.dio;

  Future<List<ReminderModel>> list() async {
    try {
      final response = await _dio.get(ApiConfig.reminders);
      return (response.data as List)
          .map((e) => ReminderModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<ReminderModel> create(int sessionId, String leadTime) async {
    try {
      final response = await _dio.post(
        ApiConfig.reminders,
        data: {'session_id': sessionId, 'lead_time': leadTime},
      );
      return ReminderModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> delete(int id) async {
    try {
      await _dio.delete(ApiConfig.reminderById(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
