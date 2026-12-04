import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/entities/calendar_item.dart';

/// 7-day weekly strip with activity markers for events and task deadlines.
class WeeklyCalendarStrip extends StatelessWidget {
  const WeeklyCalendarStrip({
    super.key,
    required this.selectedDate,
    required this.items,
    required this.onSelectDate,
  });

  final DateTime selectedDate;
  final List<CalendarItem> items;
  final ValueChanged<DateTime> onSelectDate;

  static const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final today = DateTime.now();

    // Start of week (Monday)
    final monday = selectedDate.subtract(
      Duration(days: selectedDate.weekday - 1),
    );
    final days = List.generate(7, (i) => monday.add(Duration(days: i)));

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDark ? AppColors.cardDarkBorder : AppColors.cardLightBorder,
          width: 0.6,
        ),
      ),
      child: Row(
        children: List.generate(7, (index) {
          final day = days[index];
          final isSelected = _isSameDay(day, selectedDate);
          final isToday = _isSameDay(day, today);
          final dayItems = items.where((i) => i.occursOn(day));
          final hasEvent = dayItems.any((i) => i.isEvent);
          final hasTask = dayItems.any((i) => i.isTask);

          return Expanded(
            child: InkWell(
              onTap: () => onSelectDate(day),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: AnimatedContainer(
                duration: AppDurations.fast,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  color: isSelected
                      ? AppColors.electricBlue
                      : (isToday
                            ? AppColors.electricBlue.withValues(alpha: 0.14)
                            : Colors.transparent),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _weekdays[index],
                      style: context.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: isSelected
                            ? AppColors.white.withValues(alpha: 0.85)
                            : (isDark ? AppColors.softGray : AppColors.gray600),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${day.day}',
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? AppColors.white
                            : (isToday ? AppColors.electricBlue : null),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (hasEvent)
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? AppColors.white
                                  : AppColors.electricBlue,
                            ),
                          ),
                        if (hasEvent && hasTask) const SizedBox(width: 3),
                        if (hasTask)
                          Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.warning,
                            ),
                          ),
                        if (!hasEvent && !hasTask) const SizedBox(height: 5),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
