import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/app_design_tokens.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/extensions.dart';
import '../../tasks/presentation/controllers/task_controller.dart';

/// Data model for a single overview metric.
class OverviewMetric {
  const OverviewMetric({
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
}

/// 2×2 grid of today's overview metrics powered by real [taskSummaryProvider] data.
class OverviewGrid extends ConsumerWidget {
  const OverviewGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(taskSummaryProvider);

    final metrics = [
      OverviewMetric(
        label: AppStrings.totalTasks,
        value: '${summary.totalTasks}',
        icon: Icons.task_alt_rounded,
        color: AppColors.electricBlue,
      ),
      OverviewMetric(
        label: AppStrings.completed,
        value: '${summary.completedTasks}',
        icon: Icons.check_circle_rounded,
        color: AppColors.success,
      ),
      OverviewMetric(
        label: AppStrings.upcoming,
        value: '${summary.upcomingDeadlines}',
        icon: Icons.event_rounded,
        color: AppColors.warning,
      ),
      OverviewMetric(
        label: AppStrings.pending,
        value: '${summary.pendingTasks}',
        icon: Icons.notifications_active_rounded,
        color: AppColors.error,
      ),
    ];

    return GridView.count(
      crossAxisCount: context.isCompact ? 2 : 4,
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: context.isCompact ? 1.6 : 1.8,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: metrics
          .map(
            (m) => _MetricTile(
              metric: m,
              onTap: () => context.push(RoutePaths.tasks),
            ),
          )
          .toList(),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.metric, this.onTap});
  final OverviewMetric metric;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = metric.color ?? AppColors.electricBlue;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          color: isDark ? AppColors.cardDark : AppColors.cardLight,
          border: Border.all(
            color: isDark
                ? AppColors.cardDarkBorder
                : AppColors.cardLightBorder,
            width: 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(metric.icon, size: 20, color: accent),
            const Spacer(),
            Text(
              metric.value,
              style: context.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              metric.label,
              style: context.textTheme.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
