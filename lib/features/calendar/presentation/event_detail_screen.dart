import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../domain/entities/event_entity.dart';
import 'controllers/calendar_controller.dart';
import 'widgets/delete_event_dialog.dart';

/// Detail view for a single [EventEntity] with edit and delete actions.
class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({super.key, required this.eventId});

  final String eventId;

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

  Future<void> _handleDelete(
    BuildContext context,
    WidgetRef ref,
    EventEntity event,
  ) async {
    final confirmed = await showDeleteEventDialog(
      context,
      eventTitle: event.title,
    );
    if (!confirmed || !context.mounted) return;

    final success = await ref
        .read(calendarControllerProvider.notifier)
        .deleteEvent(event.id);
    if (success && context.mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('Agenda berhasil dihapus')),
        );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final padding = context.pagePadding;
    final event = ref.watch(eventByIdProvider(eventId));
    final actionState = ref.watch(calendarControllerProvider);

    if (event == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail Agenda'),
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
                Icons.event_busy_rounded,
                size: 48,
                color: AppColors.softGray,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Agenda tidak ditemukan',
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

    final accent = EventCategories.colorFor(event.category);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Agenda'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Agenda',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/calendar/${event.id}/edit'),
          ),
          IconButton(
            tooltip: 'Hapus Agenda',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.error,
            ),
            onPressed: actionState.isLoading
                ? null
                : () => _handleDelete(context, ref, event),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm + 2,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            EventCategories.iconFor(event.category),
                            size: 14,
                            color: accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            event.category,
                            style: context.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      event.title,
                      style: context.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (event.description != null &&
                        event.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        event.description!,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: isDark
                              ? AppColors.softGray
                              : AppColors.gray700,
                          height: 1.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),

                    _DetailCard(
                      title: 'Waktu & Lokasi',
                      child: Column(
                        children: [
                          _DetailRow(
                            icon: Icons.play_circle_outline_rounded,
                            label: 'Mulai',
                            value: _formatDateTime(event.startAt),
                          ),
                          const Divider(height: AppSpacing.md),
                          _DetailRow(
                            icon: Icons.stop_circle_outlined,
                            label: 'Selesai',
                            value: _formatDateTime(event.endAt),
                          ),
                          if (event.location != null &&
                              event.location!.trim().isNotEmpty) ...[
                            const Divider(height: AppSpacing.md),
                            _DetailRow(
                              icon: Icons.location_on_outlined,
                              label: 'Lokasi',
                              value: event.location!,
                            ),
                          ],
                          const Divider(height: AppSpacing.md),
                          _DetailRow(
                            icon: Icons.public_rounded,
                            label: 'Zona Waktu',
                            value: DateTime.now().timeZoneName,
                          ),
                        ],
                      ),
                    ),

                    if (event.notes != null &&
                        event.notes!.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _DetailCard(
                        title: 'Catatan Tambahan',
                        child: Text(
                          event.notes!,
                          style: context.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),

                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            context.push('/calendar/${event.id}/edit'),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Agenda'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final encodedTitle = Uri.encodeComponent(event.title);
                          context.push(
                            '/reminders/create?eventId=${event.id}&title=$encodedTitle',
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

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.title, required this.child});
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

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
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: context.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
