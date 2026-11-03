import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/open_mat_model.dart';

/// Talks to `app/api/v1/endpoints/open_mats.py`.
class OpenMatService {
  final Dio _dio = ApiClient.instance.dio;

  /// GET /open-mats/?q=&sport=&skip=&limit= — upcoming, soonest first.
  Future<List<OpenMatModel>> list({String? query, String? sport, int skip = 0, int limit = 20}) async {
    try {
      final response = await _dio.get(
        ApiConfig.openMats,
        queryParameters: {
          if (query != null && query.isNotEmpty) 'q': query,
          if (sport != null) 'sport': sport,
          'skip': skip,
          'limit': limit,
        },
      );
      return (response.data as List)
          .map((e) => OpenMatModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<OpenMatModel> getById(int id) async {
    try {
      final response = await _dio.get(ApiConfig.openMatById(id));
      return OpenMatModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Toggles the caller's RSVP and returns the refreshed open mat
  /// (count + `isRsvpedByMe` straight from the server).
  Future<OpenMatModel> setRsvp(OpenMatModel openMat, {required bool going}) async {
    try {
      if (going) {
        await _dio.post(ApiConfig.openMatRsvp(openMat.id));
      } else {
        await _dio.delete(ApiConfig.openMatRsvp(openMat.id));
      }
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
    return getById(openMat.id);
  }

  /// DELETE — gym owner only.
  Future<void> delete(int id) async {
    try {
      await _dio.delete(ApiConfig.openMatById(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
