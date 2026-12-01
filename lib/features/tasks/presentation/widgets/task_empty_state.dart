import 'package:flutter/material.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';

/// Reusable empty state widget for My Tasks (no tasks or no matching filters).
class TaskEmptyState extends StatelessWidget {
  const TaskEmptyState({
    super.key,
    required this.hasActiveFilters,
    required this.onCreateTask,
    required this.onResetFilters,
  });

  final bool hasActiveFilters;
  final VoidCallback onCreateTask;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.electricBlue.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                hasActiveFilters
                    ? Icons.filter_list_off_rounded
                    : Icons.task_alt_rounded,
                size: 34,
                color: AppColors.electricBlue,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              hasActiveFilters
                  ? 'Tidak ada tugas yang cocok'
                  : 'Belum ada tugas',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              hasActiveFilters
                  ? 'Coba ubah kata kunci pencarian atau reset filter yang aktif.'
                  : 'Mulai atur produktivitas Anda dengan menambahkan tugas pertama.',
              style: context.textTheme.bodySmall?.copyWith(
                color: isDark ? AppColors.softGray : AppColors.gray600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (hasActiveFilters)
              OutlinedButton.icon(
                onPressed: onResetFilters,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reset Filter'),
              )
            else
              ElevatedButton.icon(
                onPressed: onCreateTask,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah Tugas'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Reusable error state widget for My Tasks.
class TaskErrorState extends StatelessWidget {
  const TaskErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: AppColors.error,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Gagal Memuat Tugas',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.textTheme.bodySmall?.copyWith(
                color: isDark ? AppColors.softGray : AppColors.gray600,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
