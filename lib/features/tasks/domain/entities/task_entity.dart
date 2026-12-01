import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';

/// Priority levels for a LifePilot task.
enum TaskPriority {
  low('low', 'Low', AppColors.softGray, 1),
  medium('medium', 'Medium', AppColors.info, 2),
  high('high', 'High', AppColors.warning, 3),
  urgent('urgent', 'Urgent', AppColors.error, 4);

  const TaskPriority(this.value, this.label, this.color, this.weight);

  final String value;
  final String label;
  final Color color;
  final int weight;

  static TaskPriority fromValue(String? value) {
    return TaskPriority.values.firstWhere(
      (p) => p.value == value,
      orElse: () => TaskPriority.medium,
    );
  }
}

/// Lifecycle status of a task.
enum TaskStatus {
  todo('todo', 'To Do'),
  inProgress('in_progress', 'In Progress'),
  completed('completed', 'Completed');

  const TaskStatus(this.value, this.label);

  final String value;
  final String label;

  static TaskStatus fromValue(String? value) {
    return TaskStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => TaskStatus.todo,
    );
  }
}

/// Supported sorting options for task lists.
enum TaskSortOption {
  dueDateAsc('Deadline Terdekat'),
  dueDateDesc('Deadline Terjauh'),
  priorityDesc('Prioritas Tertinggi'),
  createdAtDesc('Terbaru Dibuat'),
  titleAsc('Judul (A–Z)');

  const TaskSortOption(this.label);
  final String label;
}

/// Predefined task categories with display labels and icons.
abstract final class TaskCategories {
  static const List<String> all = [
    'Work',
    'Personal',
    'Health',
    'Finance',
    'Learning',
    'Other',
  ];

  static IconData iconFor(String category) {
    return switch (category) {
      'Work' => Icons.work_outline_rounded,
      'Personal' => Icons.person_outline_rounded,
      'Health' => Icons.favorite_border_rounded,
      'Finance' => Icons.account_balance_wallet_outlined,
      'Learning' => Icons.school_outlined,
      _ => Icons.label_outline_rounded,
    };
  }
}

/// Domain entity representing a user task in LifePilot AI.
class TaskEntity {
  const TaskEntity({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    this.category = 'Personal',
    this.priority = TaskPriority.medium,
    this.status = TaskStatus.todo,
    this.startDate,
    this.dueDate,
    this.dueTime,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.completedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String? description;
  final String category;
  final TaskPriority priority;
  final TaskStatus status;
  final DateTime? startDate;
  final DateTime? dueDate;
  final String? dueTime;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;

  bool get isCompleted => status == TaskStatus.completed;

  /// Returns true if the task has a due date in the past (before today) and is not completed.
  bool get isOverdue {
    if (isCompleted || dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return dueDay.isBefore(today);
  }

  /// Returns true if the task is due today or within the next 3 days (and not completed).
  bool get isUpcomingDeadline {
    if (isCompleted || dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    final limit = today.add(const Duration(days: 3));
    return !dueDay.isBefore(today) && !dueDay.isAfter(limit);
  }

  TaskEntity copyWith({
    String? id,
    String? userId,
    String? title,
    String? description,
    bool clearDescription = false,
    String? category,
    TaskPriority? priority,
    TaskStatus? status,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? dueTime,
    bool clearDueTime = false,
    String? notes,
    bool clearNotes = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return TaskEntity(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      category: category ?? this.category,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      dueTime: clearDueTime ? null : (dueTime ?? this.dueTime),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'description': description,
      'category': category,
      'priority': priority.value,
      'status': status.value,
      'startDate': startDate?.toIso8601String(),
      'dueDate': dueDate?.toIso8601String(),
      'dueTime': dueTime,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  factory TaskEntity.fromMap(Map<String, dynamic> map, {String? fallbackId}) {
    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
      return null;
    }

    final now = DateTime.now();
    return TaskEntity(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      userId: (map['userId'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      description: map['description'] as String?,
      category: (map['category'] as String?) ?? 'Personal',
      priority: TaskPriority.fromValue(map['priority'] as String?),
      status: TaskStatus.fromValue(map['status'] as String?),
      startDate: parseDate(map['startDate']),
      dueDate: parseDate(map['dueDate']),
      dueTime: map['dueTime'] as String?,
      notes: map['notes'] as String?,
      createdAt: parseDate(map['createdAt']) ?? now,
      updatedAt: parseDate(map['updatedAt']) ?? now,
      completedAt: parseDate(map['completedAt']),
    );
  }
}
