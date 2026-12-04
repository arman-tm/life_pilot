import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/entities/calendar_item.dart';
import 'calendar_empty_state.dart';
import 'calendar_item_card.dart';

/// Chronological daily schedule view showing time-ordered events and task deadlines.
class DailyScheduleList extends StatelessWidget {
  const DailyScheduleList({
    super.key,
    required this.selectedDate,
    required this.dayItems,
    required this.onTapItem,
    required this.onCreateEvent,
  });

  final DateTime selectedDate;
  final List<CalendarItem> dayItems;
  final ValueChanged<CalendarItem> onTapItem;
  final VoidCallback onCreateEvent;

  String _formatHour(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    if (dayItems.isEmpty) {
      return CalendarEmptyState(onCreateEvent: onCreateEvent);
    }

    return Column(
      children: dayItems.map((item) {
        final timeLabel = item.isEvent
            ? _formatHour(item.event!.startAt)
            : (item.task!.dueTime ?? '23:59');

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 48,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Text(
                    timeLabel,
                    style: context.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.softGray : AppColors.gray600,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: CalendarItemCard(
                  item: item,
                  onTap: () => onTapItem(item),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
