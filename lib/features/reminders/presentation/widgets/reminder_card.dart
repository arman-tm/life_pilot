import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/entities/reminder_entity.dart';

/// Reusable card representing a single Smart Reminder item.
class ReminderCard extends StatelessWidget {
  const ReminderCard({
    super.key,
    required this.reminder,
    required this.onTap,
    required this.onToggleActive,
    required this.onToggleComplete,
  });

  final ReminderEntity reminder;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onToggleComplete;

  String _formatSchedule(DateTime dt) {
    final local = dt.toLocal();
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
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${months[local.month - 1]} ${local.year} • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final isMissed = reminder.isMissed();
    final isDone = reminder.isCompleted;
    final accent = isDone
        ? AppColors.success
        : (isMissed ? AppColors.error : reminder.priority.color);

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
              color: isMissed
                  ? AppColors.error.withValues(alpha: 0.45)
                  : (isDark
                        ? AppColors.cardDarkBorder
                        : AppColors.cardLightBorder),
              width: isMissed ? 1 : 0.6,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Complete Toggle ──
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
                      color: isDone ? AppColors.success : Colors.transparent,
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

              // ── Content ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reminder.title,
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
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          isMissed
                              ? Icons.notification_important_outlined
                              : Icons.alarm_rounded,
                          size: 14,
                          color: accent,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            isMissed
                                ? 'Terlewat • ${_formatSchedule(reminder.scheduledAt)}'
                                : _formatSchedule(reminder.scheduledAt),
                            style: context.textTheme.labelSmall?.copyWith(
                              color: isMissed
                                  ? AppColors.error
                                  : (isDark
                                        ? AppColors.softGray
                                        : AppColors.gray600),
                              fontWeight: isMissed
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        _MiniBadge(
                          label: reminder.priority.label,
                          color: reminder.priority.color,
                        ),
                        _MiniBadge(
                          label: reminder.category,
                          color: ReminderCategories.colorFor(reminder.category),
                        ),
                        if (reminder.repeatType != ReminderRepeatType.never)
                          _MiniBadge(
                            label:
                                reminder.repeatType == ReminderRepeatType.custom
                                ? 'Setiap ${reminder.customIntervalDays} hari'
                                : reminder.repeatType.label,
                            color: AppColors.electricBlue,
                          ),
                        if (reminder.relatedTaskId != null)
                          const _MiniBadge(
                            label: 'Linked Task',
                            color: AppColors.warning,
                          ),
                        if (reminder.relatedEventId != null)
                          const _MiniBadge(
                            label: 'Linked Event',
                            color: AppColors.info,
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // ── Active Switch ──
              if (!isDone)
                Switch.adaptive(
                  value: reminder.isActive,
                  activeTrackColor: AppColors.electricBlue,
                  onChanged: onToggleActive,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        label,
        style: context.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 10,
        ),
      ),
    );
  }
}
