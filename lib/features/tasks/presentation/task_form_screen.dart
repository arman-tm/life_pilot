import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../../auth/presentation/widgets/custom_text_field.dart';
import '../domain/entities/task_entity.dart';
import 'controllers/task_controller.dart';

/// Screen for creating a new task or editing an existing task.
class TaskFormScreen extends ConsumerStatefulWidget {
  const TaskFormScreen({super.key, this.taskId});

  /// Null when creating a new task; non-null when editing an existing task.
  final String? taskId;

  bool get isEditing => taskId != null;

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _notesController;

  String _category = TaskCategories.all.first;
  TaskPriority _priority = TaskPriority.medium;
  TaskStatus _status = TaskStatus.todo;
  DateTime? _startDate;
  DateTime? _dueDate;
  TimeOfDay? _dueTime;
  bool _initialized = false;
  TaskEntity? _editingTask;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _initFromExisting(TaskEntity? task) {
    if (_initialized || task == null) return;
    _editingTask = task;
    _titleController.text = task.title;
    _descriptionController.text = task.description ?? '';
    _notesController.text = task.notes ?? '';
    _category = TaskCategories.all.contains(task.category)
        ? task.category
        : TaskCategories.all.last;
    _priority = task.priority;
    _status = task.status;
    _startDate = task.startDate;
    _dueDate = task.dueDate;
    if (task.dueTime != null && task.dueTime!.contains(':')) {
      final parts = task.dueTime!.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) {
        _dueTime = TimeOfDay(hour: h, minute: m);
      }
    }
    _initialized = true;
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Pilih tanggal';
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

  String? _formatTime(TimeOfDay? time) {
    if (time == null) return null;
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial = isStart
        ? (_startDate ?? now)
        : (_dueDate ?? _startDate ?? now);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
    );
    if (picked == null) return;

    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _dueDate = picked;
      }
    });
  }

  Future<void> _pickDueTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? const TimeOfDay(hour: 17, minute: 0),
    );
    if (picked == null) return;
    setState(() {
      _dueTime = picked;
    });
  }

  Future<void> _submit() async {
    ref.read(taskControllerProvider.notifier).clearError();

    if (!(_formKey.currentState?.validate() ?? false)) return;

    // Cross-field date validation
    if (_startDate != null && _dueDate != null) {
      final startDay = DateTime(
        _startDate!.year,
        _startDate!.month,
        _startDate!.day,
      );
      final dueDay = DateTime(_dueDate!.year, _dueDate!.month, _dueDate!.day);
      if (dueDay.isBefore(startDay)) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Tanggal deadline tidak boleh lebih awal dari tanggal mulai.',
              ),
            ),
          );
        return;
      }
    }

    final controller = ref.read(taskControllerProvider.notifier);
    final dueTimeFormatted = _formatTime(_dueTime);

    if (widget.isEditing && _editingTask != null) {
      final now = DateTime.now();
      final updated = _editingTask!.copyWith(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        clearDescription: _descriptionController.text.trim().isEmpty,
        category: _category,
        priority: _priority,
        status: _status,
        startDate: _startDate,
        clearStartDate: _startDate == null,
        dueDate: _dueDate,
        clearDueDate: _dueDate == null,
        dueTime: dueTimeFormatted,
        clearDueTime: dueTimeFormatted == null,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        clearNotes: _notesController.text.trim().isEmpty,
        updatedAt: now,
        completedAt: _status == TaskStatus.completed
            ? (_editingTask!.completedAt ?? now)
            : null,
        clearCompletedAt: _status != TaskStatus.completed,
      );

      final success = await controller.updateTask(updated);
      if (success && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Tugas berhasil diperbarui')),
          );
        context.pop();
      }
    } else {
      final created = await controller.createTask(
        title: _titleController.text,
        description: _descriptionController.text,
        category: _category,
        priority: _priority,
        status: _status,
        startDate: _startDate,
        dueDate: _dueDate,
        dueTime: dueTimeFormatted,
        notes: _notesController.text,
      );

      if (created != null && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Tugas berhasil ditambahkan')),
          );
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final padding = context.pagePadding;
    final actionState = ref.watch(taskControllerProvider);

    if (widget.isEditing) {
      final existing = ref.watch(taskByIdProvider(widget.taskId!));
      _initFromExisting(existing);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Tugas' : 'Tambah Tugas'),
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
                      if (actionState.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          margin: const EdgeInsets.only(bottom: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: AppColors.error,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  actionState.errorMessage!,
                                  style: context.textTheme.bodySmall?.copyWith(
                                    color: AppColors.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // ── Title ──
                      CustomTextField(
                        label: 'Judul Tugas *',
                        hint: 'Contoh: Selesaikan laporan Q4',
                        controller: _titleController,
                        prefixIcon: Icons.title_rounded,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Judul tugas wajib diisi';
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

                      // ── Description ──
                      CustomTextField(
                        label: 'Deskripsi',
                        hint: 'Jelaskan detail tugas Anda...',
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

                      // ── Category ──
                      _FieldLabel('Kategori'),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: TaskCategories.all.map((cat) {
                          final selected = _category == cat;
                          return ChoiceChip(
                            avatar: Icon(
                              TaskCategories.iconFor(cat),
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

                      // ── Priority ──
                      _FieldLabel('Prioritas'),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: TaskPriority.values.map((p) {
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

                      // ── Status ──
                      _FieldLabel('Status'),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: TaskStatus.values.map((s) {
                          final selected = _status == s;
                          return ChoiceChip(
                            label: Text(s.label),
                            selected: selected,
                            selectedColor: AppColors.electricBlue.withValues(
                              alpha: 0.2,
                            ),
                            onSelected: (_) => setState(() => _status = s),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Start Date & Due Date ──
                      Row(
                        children: [
                          Expanded(
                            child: _PickerTile(
                              label: 'Tanggal Mulai',
                              value: _formatDate(_startDate),
                              icon: Icons.play_arrow_outlined,
                              hasValue: _startDate != null,
                              onTap: () => _pickDate(isStart: true),
                              onClear: _startDate == null
                                  ? null
                                  : () => setState(() => _startDate = null),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _PickerTile(
                              label: 'Deadline',
                              value: _formatDate(_dueDate),
                              icon: Icons.event_outlined,
                              hasValue: _dueDate != null,
                              onTap: () => _pickDate(isStart: false),
                              onClear: _dueDate == null
                                  ? null
                                  : () => setState(() => _dueDate = null),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // ── Due Time ──
                      _PickerTile(
                        label: 'Waktu Deadline (Opsional)',
                        value: _formatTime(_dueTime) ?? 'Pilih waktu',
                        icon: Icons.schedule_rounded,
                        hasValue: _dueTime != null,
                        onTap: _pickDueTime,
                        onClear: _dueTime == null
                            ? null
                            : () => setState(() => _dueTime = null),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Optional Notes ──
                      CustomTextField(
                        label: 'Catatan Tambahan (Opsional)',
                        hint: 'Tautan, referensi, atau pengingat pribadi...',
                        controller: _notesController,
                        prefixIcon: Icons.sticky_note_2_outlined,
                        validator: (value) {
                          if ((value?.length ?? 0) > 2000) {
                            return 'Catatan maksimal 2000 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // ── Submit Button ──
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
                                    : 'Buat Tugas',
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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Text(
      text,
      style: context.textTheme.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: isDark ? AppColors.white : AppColors.darkNavy,
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.hasValue,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool hasValue;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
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
                Icon(icon, size: 18, color: AppColors.electricBlue),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: hasValue
                          ? (isDark ? AppColors.white : AppColors.darkNavy)
                          : AppColors.softGray,
                      fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (onClear != null)
                  GestureDetector(
                    onTap: onClear,
                    child: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: AppColors.softGray,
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
