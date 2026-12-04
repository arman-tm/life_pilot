import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';

/// Priority levels for a LifePilot reminder.
enum ReminderPriority {
  low('low', 'Low', AppColors.softGray, 1),
  medium('medium', 'Medium', AppColors.info, 2),
  high('high', 'High', AppColors.warning, 3),
  urgent('urgent', 'Urgent', AppColors.error, 4);

  const ReminderPriority(this.value, this.label, this.color, this.weight);

  final String value;
  final String label;
  final Color color;
  final int weight;

  static ReminderPriority fromValue(String? value) {
    return ReminderPriority.values.firstWhere(
      (p) => p.value == value,
      orElse: () => ReminderPriority.medium,
    );
  }
}

/// Repeat schedule types for Smart Reminder.
enum ReminderRepeatType {
  never('never', 'Never'),
  daily('daily', 'Daily'),
  weekly('weekly', 'Weekly'),
  monthly('monthly', 'Monthly'),
  custom('custom', 'Custom');

  const ReminderRepeatType(this.value, this.label);

  final String value;
  final String label;

  static ReminderRepeatType fromValue(String? value) {
    return ReminderRepeatType.values.firstWhere(
      (r) => r.value == value,
      orElse: () => ReminderRepeatType.never,
    );
  }
}

/// Dashboard filter categories on the Smart Reminder screen.
enum ReminderFilterCategory {
  today("Today's"),
  upcoming('Upcoming'),
  active('Active'),
  missed('Missed'),
  completed('Completed'),
  history('History');

  const ReminderFilterCategory(this.label);
  final String label;
}

/// Predefined reminder categories matching LifePilot AI standards.
abstract final class ReminderCategories {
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
      _ => Icons.notifications_none_rounded,
    };
  }

  static Color colorFor(String category) {
    return switch (category) {
      'Personal' => AppColors.success,
      'Work' => AppColors.electricBlue,
      'Education' => AppColors.info,
      'Health' => AppColors.error,
      _ => AppColors.softGray,
    };
  }
}

/// Domain entity representing a Smart Reminder in LifePilot AI.
///
/// Timestamps are serialized as UTC ISO-8601 and converted to local timezone
/// on deserialization.
class ReminderEntity {
  const ReminderEntity({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    required this.scheduledAt,
    this.category = 'Personal',
    this.priority = ReminderPriority.medium,
    this.repeatType = ReminderRepeatType.never,
    this.repeatConfig,
    this.isActive = true,
    this.isCompleted = false,
    required this.notificationId,
    this.relatedTaskId,
    this.relatedEventId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String? description;
  final DateTime scheduledAt;
  final String category;
  final ReminderPriority priority;
  final ReminderRepeatType repeatType;
  final Map<String, dynamic>? repeatConfig;
  final bool isActive;
  final bool isCompleted;
  final int notificationId;
  final String? relatedTaskId;
  final String? relatedEventId;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Generates a deterministic positive 31-bit notification ID from a reminder ID.
  static int deterministicNotificationId(String id) {
    return id.hashCode & 0x7FFFFFFF;
  }

  /// Custom repeat interval in days (defaults to 2 if not configured).
  int get customIntervalDays {
    final raw = repeatConfig?['intervalDays'];
    if (raw is int && raw > 0) return raw;
    return 2;
  }

  bool isToday([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final local = scheduledAt.toLocal();
    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }

  bool isMissed([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    return isActive &&
        !isCompleted &&
        repeatType == ReminderRepeatType.never &&
        scheduledAt.toLocal().isBefore(now);
  }

  bool isUpcoming([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    return isActive && !isCompleted && scheduledAt.toLocal().isAfter(now);
  }

  ReminderEntity copyWith({
    String? id,
    String? userId,
    String? title,
    String? description,
    bool clearDescription = false,
    DateTime? scheduledAt,
    String? category,
    ReminderPriority? priority,
    ReminderRepeatType? repeatType,
    Map<String, dynamic>? repeatConfig,
    bool clearRepeatConfig = false,
    bool? isActive,
    bool? isCompleted,
    int? notificationId,
    String? relatedTaskId,
    bool clearRelatedTaskId = false,
    String? relatedEventId,
    bool clearRelatedEventId = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ReminderEntity(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      scheduledAt: scheduledAt ?? this.scheduledAt,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      repeatType: repeatType ?? this.repeatType,
      repeatConfig: clearRepeatConfig
          ? null
          : (repeatConfig ?? this.repeatConfig),
      isActive: isActive ?? this.isActive,
      isCompleted: isCompleted ?? this.isCompleted,
      notificationId: notificationId ?? this.notificationId,
      relatedTaskId: clearRelatedTaskId
          ? null
          : (relatedTaskId ?? this.relatedTaskId),
      relatedEventId: clearRelatedEventId
          ? null
          : (relatedEventId ?? this.relatedEventId),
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
      'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      'category': category,
      'priority': priority.value,
      'repeatType': repeatType.value,
      'repeatConfig': repeatConfig,
      'isActive': isActive,
      'isCompleted': isCompleted,
      'notificationId': notificationId,
      'relatedTaskId': relatedTaskId,
      'relatedEventId': relatedEventId,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ReminderEntity.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
  }) {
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
    final id = (map['id'] as String?) ?? fallbackId ?? '';
    final rawRepeatConfig = map['repeatConfig'];

    return ReminderEntity(
      id: id,
      userId: (map['userId'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      description: map['description'] as String?,
      scheduledAt: parseDateTime(map['scheduledAt'], now),
      category: (map['category'] as String?) ?? 'Personal',
      priority: ReminderPriority.fromValue(map['priority'] as String?),
      repeatType: ReminderRepeatType.fromValue(map['repeatType'] as String?),
      repeatConfig: rawRepeatConfig is Map
          ? Map<String, dynamic>.from(rawRepeatConfig)
          : null,
      isActive: (map['isActive'] as bool?) ?? true,
      isCompleted: (map['isCompleted'] as bool?) ?? false,
      notificationId:
          (map['notificationId'] as int?) ?? deterministicNotificationId(id),
      relatedTaskId: map['relatedTaskId'] as String?,
      relatedEventId: map['relatedEventId'] as String?,
      createdAt: parseDateTime(map['createdAt'], now),
      updatedAt: parseDateTime(map['updatedAt'], now),
    );
  }
}
