import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../../../shared/widgets/section_header.dart';
import '../../calendar/presentation/controllers/calendar_controller.dart';
import '../../calendar/presentation/widgets/calendar_item_card.dart';

/// Dashboard section displaying Today's Schedule count, Next Event,
/// and Upcoming Events from real Firestore/Calendar data.
class CalendarSummarySection extends ConsumerWidget {
  const CalendarSummarySection({super.key});

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final summary = ref.watch(calendarDashboardSummaryProvider);
    final nextEvent = summary.nextEvent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(child: SectionHeader(title: "Today's Schedule")),
            TextButton(
              onPressed: () => context.push(RoutePaths.calendar),
              child: const Text('Buka Kalender'),
            ),
          ],
        ),

        // ── Today's Agenda Count + Next Event ──
        Row(
          children: [
            Expanded(
              child: _SummaryInfoCard(
                icon: Icons.today_rounded,
                accent: AppColors.electricBlue,
                label: 'Agenda Hari Ini',
                value: '${summary.todaysEventCount}',
                subtitle: '${summary.todaysSchedule.length} total jadwal',
                onTap: () => context.push(RoutePaths.calendar),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _SummaryInfoCard(
                icon: Icons.upcoming_rounded,
                accent: AppColors.success,
                label: 'Upcoming Events',
                value: '${summary.upcomingEvents.length}',
                subtitle: nextEvent != null
                    ? 'Berikutnya: ${_formatTime(nextEvent.startAt)}'
                    : 'Belum ada agenda',
                onTap: () => nextEvent != null
                    ? context.push('/calendar/${nextEvent.id}')
                    : context.push(RoutePaths.calendar),
              ),
            ),
          ],
        ),

        if (nextEvent != null) ...[
          const SizedBox(height: AppSpacing.sm),
          InkWell(
            onTap: () => context.push('/calendar/${nextEvent.id}'),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.electricBlue.withValues(
                  alpha: isDark ? 0.14 : 0.08,
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.electricBlue.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_available_rounded,
                    color: AppColors.electricBlue,
                    size: 22,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Next Event • ${_formatTime(nextEvent.startAt)}',
                          style: context.textTheme.labelSmall?.copyWith(
                            color: AppColors.electricBlue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          nextEvent.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.electricBlue,
                  ),
                ],
              ),
            ),
          ),
        ],

        if (summary.todaysSchedule.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          ...summary.todaysSchedule
              .take(3)
              .map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: CalendarItemCard(
                    item: item,
                    onTap: () => item.isEvent
                        ? context.push('/calendar/${item.id}')
                        : context.push('/tasks/${item.id}'),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _SummaryInfoCard extends StatelessWidget {
  const _SummaryInfoCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.cardLight,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isDark
                ? AppColors.cardDarkBorder
                : AppColors.cardLightBorder,
            width: 0.6,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: isDark ? AppColors.softGray : AppColors.gray600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: context.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w600,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
