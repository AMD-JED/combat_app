/// Mirrors `GroupSessionResponse` (backend `schemas/group_session.py`).
class GroupSessionModel {
  final int id;
  final int gymId;
  final String gymName;
  final String title;
  final String? category;
  final String? description;
  final String? sport; // Sport.slug
  final DateTime startsAt; // local time
  final int durationMinutes;
  final String intensity; // low | moderate | intense | elite
  final int capacity;
  final int enrolledCount;
  final int slotsLeft;
  final int? priceCents; // null = not specified
  final String currency;
  final int? coachId;
  final String? coachName;
  final String? coachUsername;
  final String? coachAvatarUrl;
  final String? location;
  final bool isEnrolledByMe;

  const GroupSessionModel({
    required this.id,
    required this.gymId,
    required this.gymName,
    required this.title,
    this.category,
    this.description,
    this.sport,
    required this.startsAt,
    required this.durationMinutes,
    required this.intensity,
    required this.capacity,
    required this.enrolledCount,
    required this.slotsLeft,
    this.priceCents,
    this.currency = 'EUR',
    this.coachId,
    this.coachName,
    this.coachUsername,
    this.coachAvatarUrl,
    this.location,
    this.isEnrolledByMe = false,
  });

  bool get isFull => slotsLeft <= 0;

  factory GroupSessionModel.fromJson(Map<String, dynamic> json) {
    return GroupSessionModel(
      id: json['id'] as int,
      gymId: json['gym_id'] as int,
      gymName: json['gym_name'] as String? ?? '',
      title: json['title'] as String,
      category: json['category'] as String?,
      description: json['description'] as String?,
      sport: json['sport'] as String?,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 60,
      intensity: json['intensity'] as String? ?? 'moderate',
      capacity: (json['capacity'] as num).toInt(),
      enrolledCount: (json['enrolled_count'] as num?)?.toInt() ?? 0,
      slotsLeft: (json['slots_left'] as num?)?.toInt() ?? 0,
      priceCents: (json['price_cents'] as num?)?.toInt(),
      currency: json['currency'] as String? ?? 'EUR',
      coachId: json['coach_id'] as int?,
      coachName: json['coach_name'] as String?,
      coachUsername: json['coach_username'] as String?,
      coachAvatarUrl: json['coach_avatar_url'] as String?,
      location: json['location'] as String?,
      isEnrolledByMe: json['is_enrolled_by_me'] as bool? ?? false,
    );
  }
}
