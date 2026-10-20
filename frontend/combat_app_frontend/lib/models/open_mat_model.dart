import 'package:flutter/material.dart';

/// Mirrors `OpenMatResponse` (backend `schemas/open_mat.py`).
///
/// A one-time open mat has [eventDatetime]; a weekly one has
/// [recurrenceDay] (`monday`..`sunday`) + [startTime] (`HH:MM[:SS]`).
class OpenMatModel {
  final int id;
  final int gymId;
  final String gymName;
  final String title;
  final String? description;
  final bool isRecurring;
  final DateTime? eventDatetime; // local time
  final String? recurrenceDay;
  final String? startTime;
  final String? endTime;
  final String? location;
  final int rsvpCount;
  final bool isRsvpedByMe;

  const OpenMatModel({
    required this.id,
    required this.gymId,
    required this.gymName,
    required this.title,
    this.description,
    required this.isRecurring,
    this.eventDatetime,
    this.recurrenceDay,
    this.startTime,
    this.endTime,
    this.location,
    this.rsvpCount = 0,
    this.isRsvpedByMe = false,
  });

  factory OpenMatModel.fromJson(Map<String, dynamic> json) {
    final raw = json['event_datetime'] as String?;
    return OpenMatModel(
      id: json['id'] as int,
      gymId: json['gym_id'] as int,
      gymName: json['gym_name'] as String? ?? '',
      title: json['title'] as String,
      description: json['description'] as String?,
      isRecurring: json['is_recurring'] as bool? ?? false,
      eventDatetime: raw != null ? DateTime.tryParse(raw)?.toLocal() : null,
      recurrenceDay: json['recurrence_day'] as String?,
      startTime: json['start_time'] as String?,
      endTime: json['end_time'] as String?,
      location: json['location'] as String?,
      rsvpCount: (json['rsvp_count'] as num?)?.toInt() ?? 0,
      isRsvpedByMe: json['is_rsvped_by_me'] as bool? ?? false,
    );
  }

  /// `HH:MM[:SS]` -> [TimeOfDay], or null when absent/malformed.
  static TimeOfDay? parseTime(String? raw) {
    if (raw == null) return null;
    final parts = raw.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  TimeOfDay? get start => parseTime(startTime);
  TimeOfDay? get end => parseTime(endTime);
}
