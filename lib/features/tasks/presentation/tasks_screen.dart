import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../app/theme/app_design_tokens.dart';
import '../../../core/utils/extensions.dart';
import '../domain/entities/task_entity.dart';
import 'controllers/task_controller.dart';
import 'widgets/task_card.dart';
import 'widgets/task_empty_state.dart';
import 'widgets/task_summary_strip.dart';

/// Main "My Tasks" dashboard screen with summary metrics, search, filters, and sorting.
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(taskFilterProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSortSheet() {
    final currentSort = ref.read(taskFilterProvider).sortOption;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Urutkan Tugas',
                style: sheetContext.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ...TaskSortOption.values.map((option) {
                final selected = option == currentSort;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: selected
                        ? AppColors.electricBlue
                        : AppColors.softGray,
                  ),
                  title: Text(
                    option.label,
                    style: sheetContext.textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? AppColors.electricBlue : null,
                    ),
                  ),
                  onTap: () {
                    ref.read(taskFilterProvider.notifier).setSortOption(option);
                    Navigator.of(sheetContext).pop();
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final padding = context.pagePadding;

    final summary = ref.watch(taskSummaryProvider);
    final filter = ref.watch(taskFilterProvider);
    final filteredTasksAsync = ref.watch(filteredTasksProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tasks'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Urutkan',
            icon: const Icon(Icons.sort_rounded),
            onPressed: _showSortSheet,
          ),
          if (filter.hasActiveFilters)
            IconButton(
              tooltip: 'Reset Filter',
              icon: const Icon(Icons.filter_alt_off_outlined),
              onPressed: () {
                _searchController.clear();
                ref.read(taskFilterProvider.notifier).resetAll();
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RoutePaths.taskCreate),
        backgroundColor: AppColors.electricBlue,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Tugas'),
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
              // ── Summary Grid ──
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  padding,
                  AppSpacing.md,
                  padding,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: TaskSummaryGrid(
                    summary: summary,
                    onTapUpcoming: () => ref
                        .read(taskFilterProvider.notifier)
                        .toggleUpcomingOnly(),
                  ),
                ),
              ),

              // ── Search & Filters ──
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  padding,
                  AppSpacing.md,
                  padding,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Search field
                      TextField(
                        controller: _searchController,
                        onChanged: (value) => ref
                            .read(taskFilterProvider.notifier)
                            .setSearchQuery(value),
                        decoration: InputDecoration(
                          hintText: 'Cari judul, deskripsi, atau catatan...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon: filter.searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(taskFilterProvider.notifier)
                                        .setSearchQuery('');
                                  },
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Category chips
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _FilterPill(
                              label: 'Semua Kategori',
                              selected: filter.selectedCategory == null,
                              onTap: () => ref
                                  .read(taskFilterProvider.notifier)
                                  .setCategory(null),
                            ),
                            ...TaskCategories.all.map(
                              (cat) => Padding(
                                padding: const EdgeInsets.only(
                                  left: AppSpacing.xs,
                                ),
                                child: _FilterPill(
                                  label: cat,
                                  selected: filter.selectedCategory == cat,
                                  onTap: () => ref
                                      .read(taskFilterProvider.notifier)
                                      .setCategory(cat),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Priority & Status filters + Upcoming toggle
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _DropdownFilter<TaskStatus?>(
                              label: 'Status',
                              value: filter.selectedStatus,
                              items: [
                                const DropdownMenuItem<TaskStatus?>(
                                  value: null,
                                  child: Text('Semua Status'),
                                ),
                                ...TaskStatus.values.map(
                                  (s) => DropdownMenuItem<TaskStatus?>(
                                    value: s,
                                    child: Text(s.label),
                                  ),
                                ),
                              ],
                              onChanged: (val) => ref
                                  .read(taskFilterProvider.notifier)
                                  .setStatus(val),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            _DropdownFilter<TaskPriority?>(
                              label: 'Prioritas',
                              value: filter.selectedPriority,
                              items: [
                                const DropdownMenuItem<TaskPriority?>(
                                  value: null,
                                  child: Text('Semua Prioritas'),
                                ),
                                ...TaskPriority.values.map(
                                  (p) => DropdownMenuItem<TaskPriority?>(
                                    value: p,
                                    child: Text(p.label),
                                  ),
                                ),
                              ],
                              onChanged: (val) => ref
                                  .read(taskFilterProvider.notifier)
                                  .setPriority(val),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            FilterChip(
                              label: const Text('Mendekati Deadline'),
                              selected: filter.onlyUpcomingDeadlines,
                              onSelected: (_) => ref
                                  .read(taskFilterProvider.notifier)
                                  .toggleUpcomingOnly(),
                              selectedColor: AppColors.warning.withValues(
                                alpha: 0.2,
                              ),
                              checkmarkColor: AppColors.warning,
                              labelStyle: context.textTheme.labelSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: filter.onlyUpcomingDeadlines
                                        ? AppColors.warning
                                        : null,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Task List Content ──
              filteredTasksAsync.when(
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: TaskErrorState(
                    message: error.toString(),
                    onRetry: () => ref.invalidate(tasksStreamProvider),
                  ),
                ),
                data: (tasks) {
                  if (tasks.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: TaskEmptyState(
                        hasActiveFilters: filter.hasActiveFilters,
                        onCreateTask: () => context.push(RoutePaths.taskCreate),
                        onResetFilters: () {
                          _searchController.clear();
                          ref.read(taskFilterProvider.notifier).resetAll();
                        },
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      padding,
                      AppSpacing.md,
                      padding,
                      AppSpacing.xxxl + 24,
                    ),
                    sliver: SliverList.separated(
                      itemCount: tasks.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        return TaskCard(
                          task: task,
                          onTap: () => context.push('/tasks/${task.id}'),
                          onToggleComplete: () => ref
                              .read(taskControllerProvider.notifier)
                              .toggleComplete(task),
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.full),
          color: selected
              ? AppColors.electricBlue
              : (isDark ? AppColors.cardDark : AppColors.cardLight),
          border: Border.all(
            color: selected
                ? AppColors.electricBlue
                : (isDark
                      ? AppColors.cardDarkBorder
                      : AppColors.cardLightBorder),
            width: 0.6,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: context.textTheme.labelSmall?.copyWith(
              color: selected
                  ? AppColors.white
                  : (isDark ? AppColors.softGray : AppColors.gray700),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _DropdownFilter<T> extends StatelessWidget {
  const _DropdownFilter({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: isDark ? AppColors.cardDarkBorder : AppColors.cardLightBorder,
          width: 0.6,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isDense: true,
          hint: Text(label),
          dropdownColor: isDark ? AppColors.cardDark : AppColors.cardLight,
          style: context.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
