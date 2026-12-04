import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';
import '../../../tasks/presentation/widgets/task_badges.dart';
import '../../domain/entities/calendar_item.dart';
import '../../domain/entities/event_entity.dart';

/// Card displaying either a Calendar Event or a linked Task Deadline,
/// with clear visual distinction between the two types.
class CalendarItemCard extends StatelessWidget {
  const CalendarItemCard({super.key, required this.item, required this.onTap});

  final CalendarItem item;
  final VoidCallback onTap;

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    if (item.isEvent) {
      final event = item.event!;
      final accent = EventCategories.colorFor(event.category);
      final timeRange =
          '${_formatTime(event.startAt)} – ${_formatTime(event.endAt)}';

      return _CardShell(
        isDark: isDark,
        accent: accent,
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                EventCategories.iconFor(event.category),
                color: accent,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _TypePill(label: 'EVENT', color: accent),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        timeRange,
                        style: context.textTheme.labelSmall?.copyWith(
                          color: isDark
                              ? AppColors.softGray
                              : AppColors.gray600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (event.location != null &&
                      event.location!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: isDark
                              ? AppColors.softGray
                              : AppColors.gray600,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            event.location!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelSmall?.copyWith(
                              color: isDark
                                  ? AppColors.softGray
                                  : AppColors.gray600,
                            ),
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
      );
    }

    // Linked Task Deadline
    final task = item.task!;
    final accent = task.isCompleted
        ? AppColors.success
        : (task.isOverdue ? AppColors.error : AppColors.warning);

    return _CardShell(
      isDark: isDark,
      accent: accent,
      isDashedStyle: true,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(
              task.isCompleted
                  ? Icons.task_alt_rounded
                  : Icons.assignment_late_outlined,
              color: accent,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _TypePill(label: 'TASK DEADLINE', color: accent),
                    if (task.dueTime != null && task.dueTime!.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        task.dueTime!,
                        style: context.textTheme.labelSmall?.copyWith(
                          color: isDark
                              ? AppColors.softGray
                              : AppColors.gray600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    decoration: task.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    TaskPriorityBadge(priority: task.priority),
                    TaskStatusBadge(status: task.status),
                  ],
                ),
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
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.isDark,
    required this.accent,
    required this.onTap,
    required this.child,
    this.isDashedStyle = false,
  });

  final bool isDark;
  final Color accent;
  final VoidCallback onTap;
  final Widget child;
  final bool isDashedStyle;

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark
        ? AppColors.cardDarkBorder
        : AppColors.cardLightBorder;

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
              color: isDashedStyle
                  ? accent.withValues(alpha: 0.45)
                  : borderColor,
              width: isDashedStyle ? 1.0 : 0.6,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        label,
        style: context.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 9,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
