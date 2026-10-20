import 'user_model.dart';

/// One row of the Search screen's Athletes tab: either a plain name search
/// hit ([matchScore] null) or a sparring suggestion from
/// `GET /sparring/suggestions` (`SparringMatchSuggestion`, score 1..3).
class AthleteResult {
  final UserModel user;
  final int? matchScore;

  const AthleteResult({required this.user, this.matchScore});

  factory AthleteResult.fromSuggestionJson(Map<String, dynamic> json) {
    return AthleteResult(
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
      matchScore: (json['match_score'] as num?)?.toInt(),
    );
  }
}
