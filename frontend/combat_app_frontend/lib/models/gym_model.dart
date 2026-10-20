import 'user_model.dart';

/// Mirrors `GymResponse` (backend `schemas/gym.py`). `isMember` is filled by
/// the backend from the caller's token (owner included).
class GymModel {
  final int id;
  final String name;
  final String? description;
  final String? location;
  final List<String> sports; // Sport.slug values
  final String? contactPhone;
  final String? contactEmail;
  final UserModel? owner;
  final int memberCount;
  final bool isMember;

  const GymModel({
    required this.id,
    required this.name,
    this.description,
    this.location,
    this.sports = const [],
    this.contactPhone,
    this.contactEmail,
    this.owner,
    this.memberCount = 0,
    this.isMember = false,
  });

  factory GymModel.fromJson(Map<String, dynamic> json) {
    final owner = json['owner'];
    return GymModel(
      id: json['id'] as int,
      name: json['name'] as String,
      description: json['description'] as String?,
      location: json['location'] as String?,
      sports: (json['sports'] as List? ?? const []).map((e) => e.toString()).toList(),
      contactPhone: json['contact_phone'] as String?,
      contactEmail: json['contact_email'] as String?,
      owner: owner is Map<String, dynamic> ? UserModel.fromJson(owner) : null,
      memberCount: (json['member_count'] as num?)?.toInt() ?? 0,
      isMember: json['is_member'] as bool? ?? false,
    );
  }
}
