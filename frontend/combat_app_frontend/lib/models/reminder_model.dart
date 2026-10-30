import 'sparring_request_model.dart';

/// Mirrors `SessionReminderResponse` (backend `schemas/notification.py`).
class ReminderModel {
  /// Same order as the prototype's lead-time buttons and the backend enum.
  static const List<String> leadTimes = ['exact', '15m', '30m', '1h', '2h', '1d'];

  static const Map<String, int> leadMinutes = {
    'exact': 0,
    '15m': 15,
    '30m': 30,
    '1h': 60,
    '2h': 120,
    '1d': 1440,
  };

  final int id;
  final int sessionId;
  final String leadTime;
  final DateTime remindAt;
  final bool sent;

  const ReminderModel({
    required this.id,
    required this.sessionId,
    required this.leadTime,
    required this.remindAt,
    required this.sent,
  });

  factory ReminderModel.fromJson(Map<String, dynamic> json) {
    return ReminderModel(
      id: json['id'] as int,
      sessionId: json['session_id'] as int,
      leadTime: json['lead_time'] as String? ?? 'exact',
      remindAt: SparringRequestModel.parseUtc(json['remind_at'] as String?) ?? DateTime.now(),
      sent: json['sent'] as bool? ?? false,
    );
  }
}
