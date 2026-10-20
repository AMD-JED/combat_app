import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../models/athlete_result_model.dart';

/// Talks to `app/api/v1/endpoints/sparring.py`. Only the automatic
/// suggestions for now; sending real sparring requests arrives with the
/// Sparring screen redesign.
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
}
