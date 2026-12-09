import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../domain/entities/reminder_entity.dart';
import 'controllers/reminder_controller.dart';
import 'widgets/reminder_card.dart';
import 'widgets/reminder_empty_state.dart';

/// Main Smart Reminder dashboard displaying 6 categorized reminder views
/// with live counts, toggle controls, and quick creation.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final padding = context.pagePadding;

    final selectedCategory = ref.watch(reminderFilterCategoryProvider);
    final summary = ref.watch(reminderSummaryProvider);
    final filteredAsync = ref.watch(filteredRemindersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Reminders'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RoutePaths.reminderCreate),
        backgroundColor: AppColors.electricBlue,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text('Tambah Pengingat'),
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
          child: CustomScrollView(
            slivers: [
              // ── Category Summary Chips ──
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  padding,
                  AppSpacing.md,
                  padding,
                  AppSpacing.sm,
                ),
                sliver: SliverToBoxAdapter(
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: ReminderFilterCategory.values.map((cat) {
                      final selected = cat == selectedCategory;
                      final count = summary.countFor(cat);
                      final badgeColor =
                          cat == ReminderFilterCategory.missed && count > 0
                          ? AppColors.error
                          : (selected
                                ? AppColors.white
                                : AppColors.electricBlue);

                      return InkWell(
                        onTap: () =>
                            ref
                                    .read(
                                      reminderFilterCategoryProvider.notifier,
                                    )
                                    .state =
                                cat,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: AnimatedContainer(
                          duration: AppDurations.fast,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.electricBlue
                                : (isDark
                                      ? AppColors.cardDark
                                      : AppColors.cardLight),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: selected
                                  ? AppColors.electricBlue
                                  : (isDark
                                        ? AppColors.cardDarkBorder
                                        : AppColors.cardLightBorder),
                              width: 0.7,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                cat.label,
                                style: context.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: selected ? AppColors.white : null,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.white.withValues(alpha: 0.22)
                                      : badgeColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.full,
                                  ),
                                ),
                                child: Text(
                                  '$count',
                                  style: context.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? AppColors.white
                                        : badgeColor,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // ── Reminder List ──
              filteredAsync.when(
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: ReminderErrorState(
                    message: error.toString(),
                    onRetry: () => ref.invalidate(remindersStreamProvider),
                  ),
                ),
                data: (reminders) {
                  if (reminders.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: ReminderEmptyState(
                        categoryLabel: selectedCategory.label,
                        onCreateReminder: () =>
                            context.push(RoutePaths.reminderCreate),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      padding,
                      AppSpacing.sm,
                      padding,
                      AppSpacing.xxxl + 24,
                    ),
                    sliver: SliverList.separated(
                      itemCount: reminders.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final reminder = reminders[index];
                        return ReminderCard(
                          reminder: reminder,
                          onTap: () =>
                              context.push('/reminders/${reminder.id}'),
                          onToggleActive: (_) => ref
                              .read(reminderControllerProvider.notifier)
                              .toggleActive(reminder),
                          onToggleComplete: () => ref
                              .read(reminderControllerProvider.notifier)
                              .toggleCompleted(reminder),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
