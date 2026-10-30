import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/coach_model.dart';

/// Talks to `app/api/v1/endpoints/ai_coach.py`.
class CoachService {
  // Gemini can take a while; the default Dio timeout is too tight for it.
  final Dio _dio = ApiClient.instance.dio;
  static const _chatTimeout = Duration(seconds: 60);

  /// [language] is the app's UI language (ar/fr/en): the coach answers in it.
  Future<CoachReply> chat(String message, {int? conversationId, String? language}) async {
    try {
      final response = await _dio.post(
        ApiConfig.coachChat,
        data: {
          'message': message,
          if (conversationId != null) 'conversation_id': conversationId,
          if (language != null) 'language': language,
        },
        options: Options(receiveTimeout: _chatTimeout, sendTimeout: _chatTimeout),
      );
      return CoachReply.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<CoachConversation>> conversations({int limit = 30}) async {
    try {
      final response = await _dio.get(ApiConfig.coachConversations, queryParameters: {'limit': limit});
      return (response.data as List)
          .map((e) => CoachConversation.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// GET /ai-coach/conversations/{id} → its messages, oldest first.
  Future<List<CoachMessage>> messages(int conversationId) async {
    try {
      final response = await _dio.get(ApiConfig.coachConversationById(conversationId));
      final raw = (response.data as Map<String, dynamic>)['messages'] as List? ?? const [];
      final list = raw.map((e) => CoachMessage.fromJson(e as Map<String, dynamic>)).toList();
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteConversation(int id) async {
    try {
      await _dio.delete(ApiConfig.coachConversationById(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
