import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../domain/entities/calendar_item.dart';
import '../domain/entities/event_entity.dart';
import 'controllers/calendar_controller.dart';
import 'widgets/calendar_empty_state.dart';
import 'widgets/calendar_item_card.dart';
import 'widgets/daily_calendar_view.dart';
import 'widgets/monthly_calendar_view.dart';
import 'widgets/weekly_calendar_strip.dart';

/// Main Smart Calendar screen supporting Monthly, Weekly, and Daily views,
/// Today button, and unified Event + Task Deadline display.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  static const _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  String _headerTitle(CalendarNavigationState nav) {
    switch (nav.viewMode) {
      case CalendarViewMode.monthly:
        return '${_months[nav.focusedMonth.month - 1]} ${nav.focusedMonth.year}';
      case CalendarViewMode.weekly:
        final monday = nav.selectedDate.subtract(
          Duration(days: nav.selectedDate.weekday - 1),
        );
        final sunday = monday.add(const Duration(days: 6));
        return '${monday.day} ${_months[monday.month - 1].substring(0, 3)} – '
            '${sunday.day} ${_months[sunday.month - 1].substring(0, 3)} ${sunday.year}';
      case CalendarViewMode.daily:
        return '${nav.selectedDate.day} ${_months[nav.selectedDate.month - 1]} ${nav.selectedDate.year}';
    }
  }

  String _selectedDayLabel(DateTime date) {
    return '${date.day} ${_months[date.month - 1]} ${date.year}';
  }

  void _openItem(BuildContext context, CalendarItem item) {
    if (item.isEvent) {
      context.push('/calendar/${item.id}');
    } else {
      context.push('/tasks/${item.id}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final padding = context.pagePadding;

    final nav = ref.watch(calendarNavigationProvider);
    final navNotifier = ref.read(calendarNavigationProvider.notifier);
    final itemsAsync = ref.watch(calendarItemsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Calendar'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          TextButton.icon(
            onPressed: navNotifier.goToToday,
            icon: const Icon(Icons.today_rounded, size: 18),
            label: const Text('Today'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RoutePaths.eventCreate),
        backgroundColor: AppColors.electricBlue,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Agenda'),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.35],
            colors: isDark
                ? [AppColors.darkNavy, AppColors.deepBlack]
                : [AppColors.surfaceLight, AppColors.white],
          ),
        ),
        child: SafeArea(
          child: itemsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => CalendarErrorState(
              message: error.toString(),
              onRetry: () => ref.invalidate(eventsStreamProvider),
            ),
            data: (items) {
              final dayItems = items
                  .where((i) => i.occursOn(nav.selectedDate))
                  .toList();

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  padding,
                  AppSpacing.md,
                  padding,
                  AppSpacing.xxxl + 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── View Mode Switcher ──
                    SegmentedButton<CalendarViewMode>(
                      segments: CalendarViewMode.values
                          .map(
                            (mode) => ButtonSegment<CalendarViewMode>(
                              value: mode,
                              label: Text(mode.label),
                            ),
                          )
                          .toList(),
                      selected: {nav.viewMode},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          navNotifier.setViewMode(selection.first);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── Period Navigation Bar ──
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: 'Sebelumnya',
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: navNotifier.previousPeriod,
                        ),
                        Expanded(
                          child: Text(
                            _headerTitle(nav),
                            textAlign: TextAlign.center,
                            style: context.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Berikutnya',
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: navNotifier.nextPeriod,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // ── Active Calendar View ──
                    if (nav.viewMode == CalendarViewMode.monthly) ...[
                      MonthlyCalendarView(
                        focusedMonth: nav.focusedMonth,
                        selectedDate: nav.selectedDate,
                        items: items,
                        onSelectDate: navNotifier.selectDate,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _AgendaSectionHeader(
                        dateLabel: _selectedDayLabel(nav.selectedDate),
                        count: dayItems.length,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (dayItems.isEmpty)
                        CalendarEmptyState(
                          onCreateEvent: () =>
                              context.push(RoutePaths.eventCreate),
                        )
                      else
                        ...dayItems.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: CalendarItemCard(
                              item: item,
                              onTap: () => _openItem(context, item),
                            ),
                          ),
                        ),
                    ] else if (nav.viewMode == CalendarViewMode.weekly) ...[
                      WeeklyCalendarStrip(
                        selectedDate: nav.selectedDate,
                        items: items,
                        onSelectDate: navNotifier.selectDate,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _AgendaSectionHeader(
                        dateLabel: _selectedDayLabel(nav.selectedDate),
                        count: dayItems.length,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DailyScheduleList(
                        selectedDate: nav.selectedDate,
                        dayItems: dayItems,
                        onTapItem: (item) => _openItem(context, item),
                        onCreateEvent: () =>
                            context.push(RoutePaths.eventCreate),
                      ),
                    ] else ...[
                      _AgendaSectionHeader(
                        dateLabel: _selectedDayLabel(nav.selectedDate),
                        count: dayItems.length,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DailyScheduleList(
                        selectedDate: nav.selectedDate,
                        dayItems: dayItems,
                        onTapItem: (item) => _openItem(context, item),
                        onCreateEvent: () =>
                            context.push(RoutePaths.eventCreate),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AgendaSectionHeader extends StatelessWidget {
  const _AgendaSectionHeader({required this.dateLabel, required this.count});

  final String dateLabel;
  final int count;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Agenda • $dateLabel',
          style: context.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          '$count item',
          style: context.textTheme.labelSmall?.copyWith(
            color: isDark ? AppColors.softGray : AppColors.gray600,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
