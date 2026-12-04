import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../../../shared/widgets/section_header.dart';
import '../../reminders/domain/entities/reminder_entity.dart';
import '../../reminders/presentation/controllers/reminder_controller.dart';

/// Dashboard section showing real counts for Today's Reminders,
/// Upcoming Reminders, and Missed Reminders, each clickable to RemindersScreen.
class ReminderSummarySection extends ConsumerWidget {
  const ReminderSummarySection({super.key});

  void _openCategory(
    BuildContext context,
    WidgetRef ref,
    ReminderFilterCategory category,
  ) {
    ref.read(reminderFilterCategoryProvider.notifier).state = category;
    context.push(RoutePaths.reminders);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(reminderSummaryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(child: SectionHeader(title: 'Smart Reminders')),
            TextButton(
              onPressed: () => context.push(RoutePaths.reminders),
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _ReminderStatCard(
                label: "Today's",
                value: '${summary.todayCount}',
                icon: Icons.today_rounded,
                color: AppColors.electricBlue,
                onTap: () =>
                    _openCategory(context, ref, ReminderFilterCategory.today),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _ReminderStatCard(
                label: 'Upcoming',
                value: '${summary.upcomingCount}',
                icon: Icons.upcoming_rounded,
                color: AppColors.info,
                onTap: () => _openCategory(
                  context,
                  ref,
                  ReminderFilterCategory.upcoming,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _ReminderStatCard(
                label: 'Missed',
                value: '${summary.missedCount}',
                icon: Icons.notification_important_outlined,
                color: summary.missedCount > 0
                    ? AppColors.error
                    : AppColors.softGray,
                onTap: () =>
                    _openCategory(context, ref, ReminderFilterCategory.missed),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReminderStatCard extends StatelessWidget {
  const _ReminderStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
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
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 6),
            Text(
              value,
              style: context.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: isDark ? AppColors.softGray : AppColors.gray600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
