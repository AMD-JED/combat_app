import 'user_model.dart';

/// Mirrors `SparringRequestResponse` (backend `schemas/sparring.py`).
class SparringRequestModel {
  final int id;
  final UserModel requester;
  final UserModel recipient;
  final String status; // pending | accepted | declined | cancelled | completed
  final String? message;
  final DateTime? scheduledAt;
  final String? location;
  final int? gymId;
  final int? openMatId;
  final DateTime createdAt;

  const SparringRequestModel({
    required this.id,
    required this.requester,
    required this.recipient,
    required this.status,
    this.message,
    this.scheduledAt,
    this.location,
    this.gymId,
    this.openMatId,
    required this.createdAt,
  });

  /// The backend sometimes returns naive timestamps (SQLite); treat those as UTC.
  static DateTime? parseUtc(String? raw) {
    if (raw == null) return null;
    final hasZone = raw.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(raw);
    return DateTime.tryParse(hasZone ? raw : '${raw}Z')?.toLocal();
  }

  factory SparringRequestModel.fromJson(Map<String, dynamic> json) {
    return SparringRequestModel(
      id: json['id'] as int,
      requester: UserModel.fromJson(json['requester'] as Map<String, dynamic>),
      recipient: UserModel.fromJson(json['recipient'] as Map<String, dynamic>),
      status: json['status'] as String? ?? 'pending',
      message: json['message'] as String?,
      scheduledAt: parseUtc(json['scheduled_at'] as String?),
      location: json['location'] as String?,
      gymId: json['gym_id'] as int?,
      openMatId: json['open_mat_id'] as int?,
      createdAt: parseUtc(json['created_at'] as String?) ?? DateTime.now(),
    );
  }

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
}
