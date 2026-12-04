import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../domain/entities/task_entity.dart';
import 'controllers/task_controller.dart';
import 'widgets/delete_task_dialog.dart';
import 'widgets/task_badges.dart';

/// Detail view for a single task with quick status/priority controls, edit, and delete.
class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  String _formatDate(DateTime? date) {
    if (date == null) return 'Belum diatur';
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '-';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${_formatDate(dt)} • $hh:$mm';
  }

  Future<void> _handleDelete(
    BuildContext context,
    WidgetRef ref,
    TaskEntity task,
  ) async {
    final confirmed = await showDeleteTaskDialog(
      context,
      taskTitle: task.title,
    );
    if (!confirmed || !context.mounted) return;

    final success = await ref
        .read(taskControllerProvider.notifier)
        .deleteTask(task.id);
    if (success && context.mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Tugas berhasil dihapus')));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final padding = context.pagePadding;
    final task = ref.watch(taskByIdProvider(taskId));
    final actionState = ref.watch(taskControllerProvider);

    if (task == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail Tugas'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.search_off_rounded,
                  size: 48,
                  color: AppColors.softGray,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Tugas tidak ditemukan',
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: () => context.pop(),
                  child: const Text('Kembali'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Tugas'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Tugas',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/tasks/${task.id}/edit'),
          ),
          IconButton(
            tooltip: 'Hapus Tugas',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.error,
            ),
            onPressed: actionState.isLoading
                ? null
                : () => _handleDelete(context, ref, task),
          ),
        ],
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
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: padding,
              vertical: AppSpacing.md,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Title & Badges ──
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        TaskPriorityBadge(priority: task.priority),
                        TaskStatusBadge(status: task.status),
                        TaskCategoryChip(category: task.category),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      task.title,
                      style: context.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (task.description != null &&
                        task.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        task.description!,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: isDark
                              ? AppColors.softGray
                              : AppColors.gray700,
                          height: 1.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),

                    // ── Quick Status Selector ──
                    _SectionCard(
                      title: 'Ubah Status',
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: TaskStatus.values.map((status) {
                          final selected = task.status == status;
                          return ChoiceChip(
                            label: Text(status.label),
                            selected: selected,
                            onSelected: actionState.isLoading
                                ? null
                                : (_) => ref
                                      .read(taskControllerProvider.notifier)
                                      .changeStatus(task, status),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── Quick Priority Selector ──
                    _SectionCard(
                      title: 'Ubah Prioritas',
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: TaskPriority.values.map((priority) {
                          final selected = task.priority == priority;
                          return ChoiceChip(
                            label: Text(priority.label),
                            selected: selected,
                            selectedColor: priority.color.withValues(
                              alpha: 0.22,
                            ),
                            onSelected: actionState.isLoading
                                ? null
                                : (_) => ref
                                      .read(taskControllerProvider.notifier)
                                      .changePriority(task, priority),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── Schedule & Metadata ──
                    _SectionCard(
                      title: 'Jadwal & Informasi',
                      child: Column(
                        children: [
                          _InfoRow(
                            icon: Icons.play_arrow_outlined,
                            label: 'Tanggal Mulai',
                            value: _formatDate(task.startDate),
                          ),
                          const Divider(height: AppSpacing.md),
                          _InfoRow(
                            icon: Icons.event_outlined,
                            label: 'Deadline',
                            value: task.dueDate == null
                                ? 'Belum diatur'
                                : '${_formatDate(task.dueDate)}${task.dueTime != null ? ' • ${task.dueTime}' : ''}',
                            valueColor: task.isOverdue
                                ? AppColors.error
                                : (task.isUpcomingDeadline
                                      ? AppColors.warning
                                      : null),
                          ),
                          const Divider(height: AppSpacing.md),
                          _InfoRow(
                            icon: Icons.add_circle_outline_rounded,
                            label: 'Dibuat',
                            value: _formatDateTime(task.createdAt),
                          ),
                          const Divider(height: AppSpacing.md),
                          _InfoRow(
                            icon: Icons.update_rounded,
                            label: 'Diperbarui',
                            value: _formatDateTime(task.updatedAt),
                          ),
                          if (task.completedAt != null) ...[
                            const Divider(height: AppSpacing.md),
                            _InfoRow(
                              icon: Icons.check_circle_outline_rounded,
                              label: 'Diselesaikan',
                              value: _formatDateTime(task.completedAt),
                              valueColor: AppColors.success,
                            ),
                          ],
                        ],
                      ),
                    ),

                    if (task.notes != null &&
                        task.notes!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _SectionCard(
                        title: 'Catatan Tambahan',
                        child: Text(
                          task.notes!,
                          style: context.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),

                    // ── Primary Action Buttons ──
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: actionState.isLoading
                            ? null
                            : () => ref
                                  .read(taskControllerProvider.notifier)
                                  .toggleComplete(task),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: task.isCompleted
                              ? AppColors.softGray
                              : AppColors.success,
                          foregroundColor: task.isCompleted
                              ? AppColors.white
                              : AppColors.deepBlack,
                        ),
                        icon: Icon(
                          task.isCompleted
                              ? Icons.replay_rounded
                              : Icons.check_rounded,
                        ),
                        label: Text(
                          task.isCompleted
                              ? 'Buka Kembali Tugas'
                              : 'Tandai Selesai',
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/tasks/${task.id}/edit'),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Tugas'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final encodedTitle = Uri.encodeComponent(task.title);
                          context.push(
                            '/reminders/create?taskId=${task.id}&title=$encodedTitle',
                          );
                        },
                        icon: const Icon(Icons.add_alarm_rounded),
                        label: const Text('Buat Pengingat'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isDark ? AppColors.cardDarkBorder : AppColors.cardLightBorder,
          width: 0.6,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.textTheme.labelSmall?.copyWith(
              color: AppColors.electricBlue,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: isDark ? AppColors.softGray : AppColors.gray600,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            label,
            style: context.textTheme.bodySmall?.copyWith(
              color: isDark ? AppColors.softGray : AppColors.gray600,
            ),
          ),
        ),
        Text(
          value,
          style: context.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
