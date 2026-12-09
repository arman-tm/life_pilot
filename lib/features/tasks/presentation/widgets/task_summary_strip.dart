import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';
import '../controllers/task_controller.dart';

/// 2x2 / 4-column summary metrics grid for the My Tasks dashboard.
class TaskSummaryGrid extends StatelessWidget {
  const TaskSummaryGrid({super.key, required this.summary, this.onTapUpcoming});

  final TaskSummary summary;
  final VoidCallback? onTapUpcoming;

  @override
  Widget build(BuildContext context) {
    final items = [
      _SummaryItem(
        label: 'Total Tugas',
        value: '${summary.totalTasks}',
        icon: Icons.task_alt_rounded,
        color: AppColors.electricBlue,
      ),
      _SummaryItem(
        label: 'Selesai',
        value: '${summary.completedTasks}',
        icon: Icons.check_circle_outline_rounded,
        color: AppColors.success,
      ),
      _SummaryItem(
        label: 'Tertunda',
        value: '${summary.pendingTasks}',
        icon: Icons.pending_actions_rounded,
        color: AppColors.info,
      ),
      _SummaryItem(
        label: 'Mendekati Deadline',
        value: '${summary.upcomingDeadlines}',
        icon: Icons.timer_outlined,
        color: AppColors.warning,
        onTap: onTapUpcoming,
      ),
    ];

    return GridView.count(
      crossAxisCount: context.isCompact ? 2 : 4,
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: context.isCompact ? 2.15 : 2.3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: items.map((item) => _SummaryTile(item: item)).toList(),
    );
  }
}

class _SummaryItem {
  const _SummaryItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.item});

  final _SummaryItem item;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return InkWell(
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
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
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: item.color.withValues(alpha: isDark ? 0.16 : 0.1),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(item.icon, size: 18, color: item.color),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.value,
                    style: context.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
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
          ],
        ),
      ),
    );
  }
}
