import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/entities/task_entity.dart';
import 'task_badges.dart';

/// Reusable card representing a single task in the My Tasks list.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    required this.onToggleComplete,
  });

  final TaskEntity task;
  final VoidCallback onTap;
  final VoidCallback onToggleComplete;

  String _formatDueDate(DateTime date, String? dueTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = target.difference(today).inDays;

    String dateLabel;
    if (diff == 0) {
      dateLabel = 'Hari ini';
    } else if (diff == 1) {
      dateLabel = 'Besok';
    } else if (diff == -1) {
      dateLabel = 'Kemarin';
    } else {
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des',
      ];
      dateLabel = '${date.day} ${months[date.month - 1]} ${date.year}';
    }

    if (dueTime != null && dueTime.isNotEmpty) {
      return '$dateLabel • $dueTime';
    }
    return dateLabel;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final isDone = task.isCompleted;
    final isOverdue = task.isOverdue;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isDark ? AppColors.cardDark : AppColors.cardLight,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: isOverdue
                  ? AppColors.error.withValues(alpha: 0.45)
                  : (isDark
                        ? AppColors.cardDarkBorder
                        : AppColors.cardLightBorder),
              width: isOverdue ? 1 : 0.6,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Completion Toggle Button ──
              InkWell(
                onTap: onToggleComplete,
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: Padding(
                  padding: const EdgeInsets.only(top: 2, right: AppSpacing.sm),
                  child: AnimatedContainer(
                    duration: AppDurations.fast,
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDone
                          ? AppColors.success
                          : Colors.transparent,
                      border: Border.all(
                        color: isDone
                            ? AppColors.success
                            : (isDark ? AppColors.softGray : AppColors.gray400),
                        width: 1.8,
                      ),
                    ),
                    child: isDone
                        ? const Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: AppColors.deepBlack,
                          )
                        : null,
                  ),
                ),
              ),

              // ── Task Content ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        color: isDone
                            ? (isDark ? AppColors.softGray : AppColors.gray500)
                            : null,
                      ),
                    ),
                    if (task.description != null &&
                        task.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        task.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: isDark
                              ? AppColors.softGray
                              : AppColors.gray600,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),

                    // ── Badges Row ──
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TaskPriorityBadge(priority: task.priority),
                        TaskStatusBadge(status: task.status),
                        TaskCategoryChip(category: task.category),
                      ],
                    ),

                    if (task.dueDate != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Icon(
                            isOverdue
                                ? Icons.warning_amber_rounded
                                : Icons.schedule_rounded,
                            size: 14,
                            color: isOverdue
                                ? AppColors.error
                                : (task.isUpcomingDeadline
                                      ? AppColors.warning
                                      : (isDark
                                            ? AppColors.softGray
                                            : AppColors.gray600)),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isOverdue
                                ? 'Terlambat • ${_formatDueDate(task.dueDate!, task.dueTime)}'
                                : _formatDueDate(task.dueDate!, task.dueTime),
                            style: context.textTheme.labelSmall?.copyWith(
                              color: isOverdue
                                  ? AppColors.error
                                  : (task.isUpcomingDeadline
                                        ? AppColors.warning
                                        : (isDark
                                              ? AppColors.softGray
                                              : AppColors.gray600)),
                              fontWeight: isOverdue || task.isUpcomingDeadline
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: isDark ? AppColors.softGray : AppColors.gray400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
