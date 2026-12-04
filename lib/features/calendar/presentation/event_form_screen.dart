import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../../auth/presentation/widgets/custom_text_field.dart';
import '../domain/entities/event_entity.dart';
import 'controllers/calendar_controller.dart';

/// Screen for creating a new calendar event or editing an existing one.
class EventFormScreen extends ConsumerStatefulWidget {
  const EventFormScreen({super.key, this.eventId});

  final String? eventId;
  bool get isEditing => eventId != null;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;

  String _category = EventCategories.all.first;
  late DateTime _startDate;
  late TimeOfDay _startTime;
  late DateTime _endDate;
  late TimeOfDay _endTime;
  bool _initialized = false;
  EventEntity? _editingEvent;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _locationController = TextEditingController();
    _notesController = TextEditingController();

    final selected = ref.read(calendarNavigationProvider).selectedDate;
    _startDate = selected;
    _endDate = selected;
    _startTime = const TimeOfDay(hour: 9, minute: 0);
    _endTime = const TimeOfDay(hour: 10, minute: 0);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _initFromExisting(EventEntity? event) {
    if (_initialized || event == null) return;
    _editingEvent = event;
    _titleController.text = event.title;
    _descriptionController.text = event.description ?? '';
    _locationController.text = event.location ?? '';
    _notesController.text = event.notes ?? '';
    _category = EventCategories.all.contains(event.category)
        ? event.category
        : EventCategories.all.last;

    final localStart = event.startAt.toLocal();
    final localEnd = event.endAt.toLocal();
    _startDate = DateTime(localStart.year, localStart.month, localStart.day);
    _startTime = TimeOfDay(hour: localStart.hour, minute: localStart.minute);
    _endDate = DateTime(localEnd.year, localEnd.month, localEnd.day);
    _endTime = TimeOfDay(hour: localEnd.hour, minute: localEnd.minute);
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

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(initial.year - 2),
      lastDate: DateTime(initial.year + 10),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _startTime : _endTime;
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  DateTime _combine(DateTime date, TimeOfDay time) {
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _submit() async {
    ref.read(calendarControllerProvider.notifier).clearError();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final startAt = _combine(_startDate, _startTime);
    final endAt = _combine(_endDate, _endTime);

    if (endAt.isBefore(startAt)) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Waktu selesai tidak boleh lebih awal dari waktu mulai.',
            ),
          ),
        );
      return;
    }

    final controller = ref.read(calendarControllerProvider.notifier);

    if (widget.isEditing && _editingEvent != null) {
      final updated = _editingEvent!.copyWith(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        clearDescription: _descriptionController.text.trim().isEmpty,
        category: _category,
        startAt: startAt,
        endAt: endAt,
        location: _locationController.text.trim().isEmpty
            ? null
            : _locationController.text.trim(),
        clearLocation: _locationController.text.trim().isEmpty,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        clearNotes: _notesController.text.trim().isEmpty,
        updatedAt: DateTime.now(),
      );

      final success = await controller.updateEvent(updated);
      if (success && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Agenda berhasil diperbarui')),
          );
        context.pop();
      }
    } else {
      final created = await controller.createEvent(
        title: _titleController.text,
        description: _descriptionController.text,
        category: _category,
        startAt: startAt,
        endAt: endAt,
        location: _locationController.text,
        notes: _notesController.text,
      );

      if (created != null && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Agenda berhasil ditambahkan')),
          );
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final padding = context.pagePadding;
    final actionState = ref.watch(calendarControllerProvider);

    if (widget.isEditing) {
      final existing = ref.watch(eventByIdProvider(widget.eventId!));
      _initFromExisting(existing);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Agenda' : 'Tambah Agenda'),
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
                          child: Text(
                            actionState.errorMessage!,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                        ),
                      ],

                      CustomTextField(
                        label: 'Judul Agenda *',
                        hint: 'Contoh: Weekly Sync Product Team',
                        controller: _titleController,
                        prefixIcon: Icons.event_note_rounded,
                        textInputAction: TextInputAction.next,
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Judul agenda wajib diisi';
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
                        label: 'Deskripsi',
                        hint: 'Detail agenda atau topik pembahasan...',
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
                        children: EventCategories.all.map((cat) {
                          final selected = _category == cat;
                          return ChoiceChip(
                            avatar: Icon(
                              EventCategories.iconFor(cat),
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

                      // Start Date & Time
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _PickerButton(
                              label: 'Tanggal Mulai',
                              value: _formatDate(_startDate),
                              icon: Icons.calendar_today_outlined,
                              onTap: () => _pickDate(isStart: true),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: _PickerButton(
                              label: 'Jam Mulai',
                              value: _formatTime(_startTime),
                              icon: Icons.schedule_rounded,
                              onTap: () => _pickTime(isStart: true),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // End Date & Time
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _PickerButton(
                              label: 'Tanggal Selesai',
                              value: _formatDate(_endDate),
                              icon: Icons.event_outlined,
                              onTap: () => _pickDate(isStart: false),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: _PickerButton(
                              label: 'Jam Selesai',
                              value: _formatTime(_endTime),
                              icon: Icons.schedule_rounded,
                              onTap: () => _pickTime(isStart: false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      CustomTextField(
                        label: 'Lokasi (Opsional)',
                        hint: 'Ruang Meeting / Google Meet / Alamat',
                        controller: _locationController,
                        prefixIcon: Icons.location_on_outlined,
                        validator: (value) {
                          if ((value?.length ?? 0) > 300) {
                            return 'Lokasi maksimal 300 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      CustomTextField(
                        label: 'Catatan Tambahan (Opsional)',
                        hint: 'Persiapan atau tautan dokumen...',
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
                                    : 'Buat Agenda',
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

class _PickerButton extends StatelessWidget {
  const _PickerButton({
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
