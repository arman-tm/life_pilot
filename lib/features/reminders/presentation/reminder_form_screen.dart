import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../../auth/presentation/widgets/custom_text_field.dart';
import '../domain/entities/reminder_entity.dart';
import 'controllers/reminder_controller.dart';

/// Screen for creating or editing a Smart Reminder, optionally linked
/// to a Task (`relatedTaskId`) or Calendar Event (`relatedEventId`).
class ReminderFormScreen extends ConsumerStatefulWidget {
  const ReminderFormScreen({
    super.key,
    this.reminderId,
    this.relatedTaskId,
    this.relatedEventId,
    this.initialTitle,
  });

  final String? reminderId;
  final String? relatedTaskId;
  final String? relatedEventId;
  final String? initialTitle;

  bool get isEditing => reminderId != null;

  @override
  ConsumerState<ReminderFormScreen> createState() => _ReminderFormScreenState();
}

class _ReminderFormScreenState extends ConsumerState<ReminderFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _customDaysController;

  String _category = ReminderCategories.all.first;
  ReminderPriority _priority = ReminderPriority.medium;
  ReminderRepeatType _repeatType = ReminderRepeatType.never;
  bool _isActive = true;
  late DateTime _date;
  late TimeOfDay _time;
  bool _initialized = false;
  ReminderEntity? _editingReminder;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle ?? '');
    _descriptionController = TextEditingController();
    _customDaysController = TextEditingController(text: '2');

    final defaultTime = DateTime.now().add(const Duration(hours: 1));
    _date = DateTime(defaultTime.year, defaultTime.month, defaultTime.day);
    _time = TimeOfDay(hour: defaultTime.hour, minute: defaultTime.minute);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _customDaysController.dispose();
    super.dispose();
  }

  void _initFromExisting(ReminderEntity? reminder) {
    if (_initialized || reminder == null) return;
    _editingReminder = reminder;
    _titleController.text = reminder.title;
    _descriptionController.text = reminder.description ?? '';
    _category = ReminderCategories.all.contains(reminder.category)
        ? reminder.category
        : ReminderCategories.all.last;
    _priority = reminder.priority;
    _repeatType = reminder.repeatType;
    _isActive = reminder.isActive;
    _customDaysController.text = '${reminder.customIntervalDays}';

    final local = reminder.scheduledAt.toLocal();
    _date = DateTime(local.year, local.month, local.day);
    _time = TimeOfDay(hour: local.hour, minute: local.minute);
    _initialized = true;
  }

  String _formatDate(DateTime date) {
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

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) {
      setState(() => _time = picked);
    }
  }

  Future<void> _submit() async {
    ref.read(reminderControllerProvider.notifier).clearError();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final scheduledAt = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );

    Map<String, dynamic>? repeatConfig;
    if (_repeatType == ReminderRepeatType.custom) {
      final days = int.tryParse(_customDaysController.text.trim()) ?? 2;
      repeatConfig = {'intervalDays': days < 1 ? 1 : days};
    }

    final controller = ref.read(reminderControllerProvider.notifier);

    if (widget.isEditing && _editingReminder != null) {
      final updated = _editingReminder!.copyWith(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        clearDescription: _descriptionController.text.trim().isEmpty,
        scheduledAt: scheduledAt,
        category: _category,
        priority: _priority,
        repeatType: _repeatType,
        repeatConfig: repeatConfig,
        clearRepeatConfig: repeatConfig == null,
        isActive: _isActive,
        updatedAt: DateTime.now(),
      );

      final ok = await controller.updateReminder(updated);
      if (ok && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Pengingat berhasil diperbarui')),
          );
        context.pop();
      }
    } else {
      final created = await controller.createReminder(
        title: _titleController.text,
        description: _descriptionController.text,
        scheduledAt: scheduledAt,
        category: _category,
        priority: _priority,
        repeatType: _repeatType,
        repeatConfig: repeatConfig,
        isActive: _isActive,
        relatedTaskId: widget.relatedTaskId,
        relatedEventId: widget.relatedEventId,
      );

      if (created != null && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Pengingat & notifikasi berhasil dijadwalkan'),
            ),
          );
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final padding = context.pagePadding;
    final actionState = ref.watch(reminderControllerProvider);

    if (widget.isEditing) {
      final existing = ref.watch(reminderByIdProvider(widget.reminderId!));
      _initFromExisting(existing);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Pengingat' : 'Tambah Pengingat'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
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
                constraints: const BoxConstraints(maxWidth: 600),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.relatedTaskId != null ||
                          widget.relatedEventId != null)
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.sm + 4),
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.electricBlue.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: AppColors.electricBlue.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.link_rounded,
                                color: AppColors.electricBlue,
                                size: 18,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  widget.relatedTaskId != null
                                      ? 'Terhubung dengan Tugas'
                                      : 'Terhubung dengan Agenda Kalender',
                                  style: context.textTheme.labelMedium
                                      ?.copyWith(
                                        color: AppColors.electricBlue,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      CustomTextField(
                        label: 'Judul Pengingat *',
                        hint: 'Contoh: Minum Vitamin / Kirim Laporan',
                        controller: _titleController,
                        prefixIcon: Icons.alarm_add_rounded,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Judul pengingat wajib diisi';
                          }
                          if (trimmed.length < 3) {
                            return 'Judul minimal 3 karakter';
                          }
                          if (trimmed.length > 150) {
                            return 'Judul maksimal 150 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      CustomTextField(
                        label: 'Deskripsi (Opsional)',
                        hint: 'Catatan singkat untuk notifikasi...',
                        controller: _descriptionController,
                        prefixIcon: Icons.notes_rounded,
                        validator: (value) {
                          if ((value?.length ?? 0) > 2000) {
                            return 'Deskripsi maksimal 2000 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Date & Time
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _PickerTile(
                              label: 'Tanggal',
                              value: _formatDate(_date),
                              icon: Icons.calendar_today_outlined,
                              onTap: _pickDate,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: _PickerTile(
                              label: 'Waktu',
                              value: _formatTime(_time),
                              icon: Icons.schedule_rounded,
                              onTap: _pickTime,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Category
                      Text(
                        'Kategori',
                        style: context.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: ReminderCategories.all.map((cat) {
                          final selected = _category == cat;
                          return ChoiceChip(
                            avatar: Icon(
                              ReminderCategories.iconFor(cat),
                              size: 16,
                              color: selected
                                  ? AppColors.white
                                  : AppColors.softGray,
                            ),
                            label: Text(cat),
                            selected: selected,
                            selectedColor: AppColors.electricBlue,
                            labelStyle: TextStyle(
                              color: selected ? AppColors.white : null,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                            onSelected: (_) => setState(() => _category = cat),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Priority
                      Text(
                        'Prioritas',
                        style: context.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: ReminderPriority.values.map((p) {
                          final selected = _priority == p;
                          return ChoiceChip(
                            label: Text(p.label),
                            selected: selected,
                            selectedColor: p.color.withValues(alpha: 0.22),
                            labelStyle: TextStyle(
                              color: selected ? p.color : null,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                            onSelected: (_) => setState(() => _priority = p),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Repeat Type
                      Text(
                        'Pengulangan',
                        style: context.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: ReminderRepeatType.values.map((r) {
                          final selected = _repeatType == r;
                          return ChoiceChip(
                            label: Text(r.label),
                            selected: selected,
                            selectedColor: AppColors.electricBlue.withValues(
                              alpha: 0.2,
                            ),
                            onSelected: (_) => setState(() => _repeatType = r),
                          );
                        }).toList(),
                      ),

                      if (_repeatType == ReminderRepeatType.custom) ...[
                        const SizedBox(height: AppSpacing.md),
                        CustomTextField(
                          label: 'Interval Pengulangan (Hari)',
                          hint: 'Contoh: 2',
                          controller: _customDaysController,
                          keyboardType: TextInputType.number,
                          prefixIcon: Icons.repeat_rounded,
                          validator: (value) {
                            final parsed = int.tryParse(value?.trim() ?? '');
                            if (parsed == null || parsed < 1 || parsed > 365) {
                              return 'Masukkan angka antara 1 sampai 365 hari';
                            }
                            return null;
                          },
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),

                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Aktifkan Notifikasi'),
                        subtitle: const Text(
                          'Jadwalkan notifikasi lokal pada perangkat ini',
                        ),
                        value: _isActive,
                        activeTrackColor: AppColors.electricBlue,
                        onChanged: (val) => setState(() => _isActive = val),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      ElevatedButton(
                        onPressed: actionState.isLoading ? null : _submit,
                        child: actionState.isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : Text(
                                widget.isEditing
                                    ? 'Simpan Perubahan'
                                    : 'Buat Pengingat',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 13,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark : AppColors.cardLight,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: isDark
                    ? AppColors.cardDarkBorder
                    : AppColors.cardLightBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 17, color: AppColors.electricBlue),
                const SizedBox(width: AppSpacing.xs + 2),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
