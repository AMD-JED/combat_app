import 'sparring_request_model.dart';
import 'user_model.dart';

/// Mirrors `NotificationResponse` (backend `schemas/notification.py`).
class NotificationModel {
  final int id;
  final UserModel? actor;
  final String type; // reaction | comment | sparring_request | sparring_response | message | session_reminder
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    this.actor,
    required this.type,
    required this.title,
    required this.body,
    this.data = const {},
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'];
    final data = json['data'];
    return NotificationModel(
      id: json['id'] as int,
      actor: actor is Map<String, dynamic> ? UserModel.fromJson(actor) : null,
      type: json['type'] as String? ?? '',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      data: data is Map<String, dynamic> ? data : const {},
      isRead: json['is_read'] as bool? ?? false,
      createdAt: SparringRequestModel.parseUtc(json['created_at'] as String?) ?? DateTime.now(),
    );
  }

  NotificationModel copyWith({bool? isRead}) => NotificationModel(
        id: id,
        actor: actor,
        type: type,
        title: title,
        body: body,
        data: data,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );
}
