import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../../calendar/presentation/controllers/calendar_controller.dart';
import '../../tasks/presentation/controllers/task_controller.dart';
import '../domain/entities/reminder_entity.dart';
import 'controllers/reminder_controller.dart';
import 'widgets/delete_reminder_dialog.dart';

/// Detail view for a single [ReminderEntity] with status/active controls,
/// reschedule action, linked Task/Event cards, edit, and delete.
class ReminderDetailScreen extends ConsumerWidget {
  const ReminderDetailScreen({super.key, required this.reminderId});

  final String reminderId;

  String _formatDateTime(DateTime dt) {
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

  Future<void> _reschedule(
    BuildContext context,
    WidgetRef ref,
    ReminderEntity reminder,
  ) async {
    final current = reminder.scheduledAt.toLocal();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (pickedDate == null || !context.mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (pickedTime == null || !context.mounted) return;

    final nextDateTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    final ok = await ref
        .read(reminderControllerProvider.notifier)
        .rescheduleReminder(reminder, nextDateTime);
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Jadwal pengingat diperbarui')),
        );
    }
  }

  Future<void> _handleDelete(
    BuildContext context,
    WidgetRef ref,
    ReminderEntity reminder,
  ) async {
    final confirmed = await showDeleteReminderDialog(
      context,
      reminderTitle: reminder.title,
    );
    if (!confirmed || !context.mounted) return;

    final ok = await ref
        .read(reminderControllerProvider.notifier)
        .deleteReminder(reminder);
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Pengingat berhasil dihapus')),
        );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final padding = context.pagePadding;
    final reminder = ref.watch(reminderByIdProvider(reminderId));
    final actionState = ref.watch(reminderControllerProvider);

    if (reminder == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail Pengingat'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => context.pop(),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.notifications_off_outlined,
                size: 48,
                color: AppColors.softGray,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Pengingat tidak ditemukan',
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
      );
    }

    final linkedTask = reminder.relatedTaskId != null
        ? ref.watch(taskByIdProvider(reminder.relatedTaskId!))
        : null;
    final linkedEvent = reminder.relatedEventId != null
        ? ref.watch(eventByIdProvider(reminder.relatedEventId!))
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pengingat'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Pengingat',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/reminders/${reminder.id}/edit'),
          ),
          IconButton(
            tooltip: 'Hapus Pengingat',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.error,
            ),
            onPressed: actionState.isLoading
                ? null
                : () => _handleDelete(context, ref, reminder),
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
                    Text(
                      reminder.title,
                      style: context.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: reminder.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (reminder.description != null &&
                        reminder.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        reminder.description!,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: isDark
                              ? AppColors.softGray
                              : AppColors.gray700,
                          height: 1.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),

                    // ── Schedule & Status Card ──
                    _SectionCard(
                      title: 'Jadwal & Konfigurasi',
                      child: Column(
                        children: [
                          _InfoRow(
                            icon: Icons.alarm_rounded,
                            label: 'Waktu Pengingat',
                            value: _formatDateTime(reminder.scheduledAt),
                            valueColor: reminder.isMissed()
                                ? AppColors.error
                                : null,
                          ),
                          const Divider(height: AppSpacing.md),
                          _InfoRow(
                            icon: Icons.repeat_rounded,
                            label: 'Pengulangan',
                            value:
                                reminder.repeatType == ReminderRepeatType.custom
                                ? 'Setiap ${reminder.customIntervalDays} hari'
                                : reminder.repeatType.label,
                          ),
                          const Divider(height: AppSpacing.md),
                          _InfoRow(
                            icon: ReminderCategories.iconFor(reminder.category),
                            label: 'Kategori',
                            value: reminder.category,
                          ),
                          const Divider(height: AppSpacing.md),
                          _InfoRow(
                            icon: Icons.flag_outlined,
                            label: 'Prioritas',
                            value: reminder.priority.label,
                            valueColor: reminder.priority.color,
                          ),
                          const Divider(height: AppSpacing.md),
                          Row(
                            children: [
                              const Icon(
                                Icons.notifications_active_outlined,
                                size: 18,
                                color: AppColors.electricBlue,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              const Expanded(child: Text('Notifikasi Aktif')),
                              Switch.adaptive(
                                value: reminder.isActive,
                                activeTrackColor: AppColors.electricBlue,
                                onChanged: reminder.isCompleted
                                    ? null
                                    : (_) => ref
                                          .read(
                                            reminderControllerProvider.notifier,
                                          )
                                          .toggleActive(reminder),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // ── Linked Task Card ──
                    if (reminder.relatedTaskId != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _SectionCard(
                        title: 'Tugas Terkait',
                        child: linkedTask != null
                            ? ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.task_alt_rounded,
                                  color: AppColors.warning,
                                ),
                                title: Text(
                                  linkedTask.title,
                                  style: context.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(linkedTask.status.label),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () =>
                                    context.push('/tasks/${linkedTask.id}'),
                              )
                            : Text(
                                'Tugas terkait sudah tidak tersedia atau telah dihapus.',
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: AppColors.softGray,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                      ),
                    ],

                    // ── Linked Event Card ──
                    if (reminder.relatedEventId != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _SectionCard(
                        title: 'Agenda Terkait',
                        child: linkedEvent != null
                            ? ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.event_rounded,
                                  color: AppColors.electricBlue,
                                ),
                                title: Text(
                                  linkedEvent.title,
                                  style: context.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  _formatDateTime(linkedEvent.startAt),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () =>
                                    context.push('/calendar/${linkedEvent.id}'),
                              )
                            : Text(
                                'Agenda terkait sudah tidak tersedia atau telah dihapus.',
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: AppColors.softGray,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.xl),

                    // ── Primary Actions ──
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: actionState.isLoading
                            ? null
                            : () => ref
                                  .read(reminderControllerProvider.notifier)
                                  .toggleCompleted(reminder),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: reminder.isCompleted
                              ? AppColors.softGray
                              : AppColors.success,
                          foregroundColor: reminder.isCompleted
                              ? AppColors.white
                              : AppColors.deepBlack,
                        ),
                        icon: Icon(
                          reminder.isCompleted
                              ? Icons.replay_rounded
                              : Icons.check_rounded,
                        ),
                        label: Text(
                          reminder.isCompleted
                              ? 'Aktifkan Kembali'
                              : 'Tandai Selesai',
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _reschedule(context, ref, reminder),
                        icon: const Icon(Icons.schedule_rounded),
                        label: const Text('Ubah Jadwal Cepat'),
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
