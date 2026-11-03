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

  /// POST /gyms/ — the creator becomes the owner.
  Future<GymModel> create({
    required String name,
    String? description,
    String? location,
    List<String> sports = const [],
    String? phone,
    String? email,
  }) async {
    try {
      final response = await _dio.post(ApiConfig.gyms, data: _body(name, description, location, sports, phone, email));
      return GymModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// PATCH /gyms/{id} — owner only. Blank optional fields are sent as null
  /// so they can be cleared.
  Future<GymModel> update(
    int id, {
    required String name,
    String? description,
    String? location,
    List<String> sports = const [],
    String? phone,
    String? email,
  }) async {
    try {
      final response =
          await _dio.patch(ApiConfig.gymById(id), data: _body(name, description, location, sports, phone, email));
      return GymModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  static Map<String, dynamic> _body(
    String name,
    String? description,
    String? location,
    List<String> sports,
    String? phone,
    String? email,
  ) {
    String? blankToNull(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    return {
      'name': name.trim(),
      'description': blankToNull(description),
      'location': blankToNull(location),
      'sports': sports,
      'contact_phone': blankToNull(phone),
      'contact_email': blankToNull(email),
    };
  }

  /// POST /gyms/{id}/open-mats — owner only. Exactly one schedule shape:
  /// one-time ([eventDatetime]) or weekly ([recurrenceDay] + [startTime]).
  Future<OpenMatModel> createOpenMat(
    int gymId, {
    required String title,
    String? description,
    required bool recurring,
    DateTime? eventDatetime,
    String? recurrenceDay,
    String? startTime, // HH:MM:SS
    String? endTime,
    String? locationOverride,
  }) async {
    try {
      final response = await _dio.post(
        ApiConfig.gymOpenMats(gymId),
        data: {
          'title': title.trim(),
          if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
          'is_recurring': recurring,
          if (!recurring && eventDatetime != null) 'event_datetime': eventDatetime.toUtc().toIso8601String(),
          if (recurring && recurrenceDay != null) 'recurrence_day': recurrenceDay,
          if (recurring && startTime != null) 'start_time': startTime,
          if (recurring && endTime != null) 'end_time': endTime,
          if (locationOverride != null && locationOverride.trim().isNotEmpty)
            'location_override': locationOverride.trim(),
        },
      );
      return OpenMatModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// POST /gyms/{id}/sessions — owner only; `startsAt` must be in the future.
  Future<GroupSessionModel> createSession(
    int gymId, {
    required String title,
    String? category,
    String? description,
    String? sport,
    required DateTime startsAt,
    required int durationMinutes,
    required String intensity,
    required int capacity,
    int? priceCents,
    String? locationOverride,
  }) async {
    try {
      final response = await _dio.post(
        ApiConfig.gymSessions(gymId),
        data: {
          'title': title.trim(),
          if (category != null && category.trim().isNotEmpty) 'category': category.trim(),
          if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
          if (sport != null) 'sport': sport,
          'starts_at': startsAt.toUtc().toIso8601String(),
          'duration_minutes': durationMinutes,
          'intensity': intensity,
          'capacity': capacity,
          if (priceCents != null) 'price_cents': priceCents,
          if (locationOverride != null && locationOverride.trim().isNotEmpty)
            'location_override': locationOverride.trim(),
        },
      );
      return GroupSessionModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
