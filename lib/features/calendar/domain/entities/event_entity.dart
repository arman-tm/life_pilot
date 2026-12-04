import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';

/// Supported display modes for Smart Calendar.
enum CalendarViewMode {
  monthly('Monthly'),
  weekly('Weekly'),
  daily('Daily');

  const CalendarViewMode(this.label);
  final String label;
}

/// Predefined event categories with icons and accent colors.
abstract final class EventCategories {
  static const List<String> all = [
    'Personal',
    'Work',
    'Education',
    'Health',
    'Other',
  ];

  static IconData iconFor(String category) {
    return switch (category) {
      'Personal' => Icons.person_outline_rounded,
      'Work' => Icons.work_outline_rounded,
      'Education' => Icons.school_outlined,
      'Health' => Icons.favorite_border_rounded,
      'Meeting' => Icons.groups_outlined,
      'Travel' => Icons.flight_takeoff_rounded,
      _ => Icons.event_note_outlined,
    };
  }

  static Color colorFor(String category) {
    return switch (category) {
      'Personal' => AppColors.success,
      'Work' => AppColors.electricBlue,
      'Education' => AppColors.info,
      'Health' => AppColors.error,
      'Meeting' => AppColors.info,
      'Travel' => AppColors.warning,
      _ => AppColors.softGray,
    };
  }
}

/// Domain entity representing a calendar event in LifePilot AI.
///
/// Timestamps are serialized in UTC ISO-8601 format and converted to the
/// user's local timezone on deserialization.
class EventEntity {
  const EventEntity({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    this.category = 'Work',
    required this.startAt,
    required this.endAt,
    this.location,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String? description;
  final String category;
  final DateTime startAt;
  final DateTime endAt;
  final String? location;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Returns true if this event overlaps with the given local calendar [day].
  bool occursOn(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final localStart = startAt.toLocal();
    final localEnd = endAt.toLocal();
    return localStart.isBefore(dayEnd) && !localEnd.isBefore(dayStart);
  }

  Duration get duration => endAt.difference(startAt);

  EventEntity copyWith({
    String? id,
    String? userId,
    String? title,
    String? description,
    bool clearDescription = false,
    String? category,
    DateTime? startAt,
    DateTime? endAt,
    String? location,
    bool clearLocation = false,
    String? notes,
    bool clearNotes = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EventEntity(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      category: category ?? this.category,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      location: clearLocation ? null : (location ?? this.location),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'description': description,
      'category': category,
      'startAt': startAt.toUtc().toIso8601String(),
      'endAt': endAt.toUtc().toIso8601String(),
      'location': location,
      'notes': notes,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory EventEntity.fromMap(Map<String, dynamic> map, {String? fallbackId}) {
    DateTime parseDateTime(dynamic value, DateTime fallback) {
      if (value is Timestamp) return value.toDate().toLocal();
      if (value is DateTime) return value.toLocal();
      if (value is String && value.isNotEmpty) {
        final parsed = DateTime.tryParse(value);
        if (parsed != null) return parsed.toLocal();
      }
      return fallback;
    }

    final now = DateTime.now();
    final start = parseDateTime(map['startAt'], now);
    final end = parseDateTime(
      map['endAt'],
      start.add(const Duration(hours: 1)),
    );

    return EventEntity(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      userId: (map['userId'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      description: map['description'] as String?,
      category: (map['category'] as String?) ?? 'Work',
      startAt: start,
      endAt: end,
      location: map['location'] as String?,
      notes: map['notes'] as String?,
      createdAt: parseDateTime(map['createdAt'], now),
      updatedAt: parseDateTime(map['updatedAt'], now),
    );
  }
}
