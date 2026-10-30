import 'sparring_request_model.dart';

/// Mirrors `app/schemas/training.py::TrainingSessionType` (backend v8).
enum TrainingSessionType {
  solo('solo'),
  classSession('class'),
  sparring('sparring'),
  conditioning('conditioning'),
  technique('technique'),
  other('other');

  final String value;
  const TrainingSessionType(this.value);

  static TrainingSessionType fromString(String raw) {
    return TrainingSessionType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => TrainingSessionType.other,
    );
  }
}

/// Mirrors `TrainingSessionSummary` / `TrainingSessionResponse` (backend v8).
/// Deliberately thin: the list views never need the nested exercise logs.
class TrainingSessionModel {
  final int id;
  final TrainingSessionType sessionType;
  final int durationMinutes;

  /// 1 (lightest) to 5 (hardest). The backend leaves this unset on older or
  /// quickly-logged sessions, hence nullable.
  final int? intensity;
  final DateTime sessionDate;
  final int? gymId;

  const TrainingSessionModel({
    required this.id,
    required this.sessionType,
    required this.durationMinutes,
    required this.intensity,
    required this.sessionDate,
    this.gymId,
  });

  /// A session dated in the future — the thing session reminders attach to.
  bool get isPlanned => sessionDate.isAfter(DateTime.now());

  factory TrainingSessionModel.fromJson(Map<String, dynamic> json) {
    return TrainingSessionModel(
      id: json['id'] as int,
      sessionType: TrainingSessionType.fromString(json['session_type'] as String),
      durationMinutes: (json['duration_minutes'] as num).toInt(),
      intensity: (json['intensity'] as num?)?.toInt(),
      sessionDate: SparringRequestModel.parseUtc(json['session_date'] as String?) ?? DateTime.now(),
      gymId: json['gym_id'] as int?,
    );
  }
}
