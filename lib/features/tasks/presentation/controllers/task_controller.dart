import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/repositories/firestore_task_repository.dart';
import '../../domain/entities/task_entity.dart';
import '../../domain/repositories/task_repository.dart';

/// Global provider for [TaskRepository]. Overridable in tests.
final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return FirestoreTaskRepository();
});

/// Real-time stream of all tasks belonging to the currently authenticated user.
final tasksStreamProvider = StreamProvider<List<TaskEntity>>((ref) {
  final userId = ref.watch(authControllerProvider).user?.id;
  if (userId == null || userId.isEmpty) {
    return Stream.value(const []);
  }
  final repository = ref.watch(taskRepositoryProvider);
  return repository.watchTasks(userId);
});

/// Aggregated task statistics used on My Tasks and the main Dashboard.
class TaskSummary {
  const TaskSummary({
    this.totalTasks = 0,
    this.completedTasks = 0,
    this.pendingTasks = 0,
    this.upcomingDeadlines = 0,
    this.overdueTasks = 0,
  });

  final int totalTasks;
  final int completedTasks;
  final int pendingTasks;
  final int upcomingDeadlines;
  final int overdueTasks;

  factory TaskSummary.fromTasks(List<TaskEntity> tasks) {
    int completed = 0;
    int pending = 0;
    int upcoming = 0;
    int overdue = 0;

    for (final task in tasks) {
      if (task.isCompleted) {
        completed++;
      } else {
        pending++;
        if (task.isOverdue) {
          overdue++;
        } else if (task.isUpcomingDeadline) {
          upcoming++;
        }
      }
    }

    return TaskSummary(
      totalTasks: tasks.length,
      completedTasks: completed,
      pendingTasks: pending,
      upcomingDeadlines: upcoming,
      overdueTasks: overdue,
    );
  }
}

/// Real-time summary computed from [tasksStreamProvider].
final taskSummaryProvider = Provider<TaskSummary>((ref) {
  final tasksAsync = ref.watch(tasksStreamProvider);
  final tasks = tasksAsync.valueOrNull ?? const [];
  return TaskSummary.fromTasks(tasks);
});

/// Filter, search, and sort configuration for My Tasks.
class TaskFilterState {
  const TaskFilterState({
    this.searchQuery = '',
    this.selectedCategory,
    this.selectedPriority,
    this.selectedStatus,
    this.sortOption = TaskSortOption.dueDateAsc,
    this.onlyUpcomingDeadlines = false,
  });

  final String searchQuery;
  final String? selectedCategory;
  final TaskPriority? selectedPriority;
  final TaskStatus? selectedStatus;
  final TaskSortOption sortOption;
  final bool onlyUpcomingDeadlines;

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      selectedCategory != null ||
      selectedPriority != null ||
      selectedStatus != null ||
      onlyUpcomingDeadlines;

  TaskFilterState copyWith({
    String? searchQuery,
    String? selectedCategory,
    bool clearCategory = false,
    TaskPriority? selectedPriority,
    bool clearPriority = false,
    TaskStatus? selectedStatus,
    bool clearStatus = false,
    TaskSortOption? sortOption,
    bool? onlyUpcomingDeadlines,
  }) {
    return TaskFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCategory: clearCategory
          ? null
          : (selectedCategory ?? this.selectedCategory),
      selectedPriority: clearPriority
          ? null
          : (selectedPriority ?? this.selectedPriority),
      selectedStatus: clearStatus
          ? null
          : (selectedStatus ?? this.selectedStatus),
      sortOption: sortOption ?? this.sortOption,
      onlyUpcomingDeadlines:
          onlyUpcomingDeadlines ?? this.onlyUpcomingDeadlines,
    );
  }
}

class TaskFilterNotifier extends StateNotifier<TaskFilterState> {
  TaskFilterNotifier() : super(const TaskFilterState());

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setCategory(String? category) {
    if (category == null || state.selectedCategory == category) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(selectedCategory: category);
    }
  }

  void setPriority(TaskPriority? priority) {
    if (priority == null || state.selectedPriority == priority) {
      state = state.copyWith(clearPriority: true);
    } else {
      state = state.copyWith(selectedPriority: priority);
    }
  }

  void setStatus(TaskStatus? status) {
    if (status == null || state.selectedStatus == status) {
      state = state.copyWith(clearStatus: true);
    } else {
      state = state.copyWith(selectedStatus: status);
    }
  }

  void setSortOption(TaskSortOption option) {
    state = state.copyWith(sortOption: option);
  }

  void toggleUpcomingOnly() {
    state = state.copyWith(onlyUpcomingDeadlines: !state.onlyUpcomingDeadlines);
  }

  void resetAll() {
    state = const TaskFilterState();
  }
}

final taskFilterProvider =
    StateNotifierProvider<TaskFilterNotifier, TaskFilterState>(
      (ref) => TaskFilterNotifier(),
    );

/// Filtered and sorted tasks derived from [tasksStreamProvider] and [taskFilterProvider].
final filteredTasksProvider = Provider<AsyncValue<List<TaskEntity>>>((ref) {
  final tasksAsync = ref.watch(tasksStreamProvider);
  final filter = ref.watch(taskFilterProvider);

  return tasksAsync.whenData((tasks) {
    final query = filter.searchQuery.trim().toLowerCase();

    final filtered = tasks.where((task) {
      if (query.isNotEmpty) {
        final inTitle = task.title.toLowerCase().contains(query);
        final inDesc = (task.description ?? '').toLowerCase().contains(query);
        final inNotes = (task.notes ?? '').toLowerCase().contains(query);
        final inCat = task.category.toLowerCase().contains(query);
        if (!inTitle && !inDesc && !inNotes && !inCat) return false;
      }

      if (filter.selectedCategory != null &&
          task.category != filter.selectedCategory) {
        return false;
      }

      if (filter.selectedPriority != null &&
          task.priority != filter.selectedPriority) {
        return false;
      }

      if (filter.selectedStatus != null &&
          task.status != filter.selectedStatus) {
        return false;
      }

      if (filter.onlyUpcomingDeadlines && !task.isUpcomingDeadline) {
        return false;
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      // Keep completed tasks after active tasks when sorting by due date
      switch (filter.sortOption) {
        case TaskSortOption.dueDateAsc:
          if (a.isCompleted != b.isCompleted) {
            return a.isCompleted ? 1 : -1;
          }
          if (a.dueDate == null && b.dueDate == null) {
            return b.createdAt.compareTo(a.createdAt);
          }
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          return a.dueDate!.compareTo(b.dueDate!);
        case TaskSortOption.dueDateDesc:
          if (a.dueDate == null && b.dueDate == null) {
            return b.createdAt.compareTo(a.createdAt);
          }
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          return b.dueDate!.compareTo(a.dueDate!);
        case TaskSortOption.priorityDesc:
          final cmp = b.priority.weight.compareTo(a.priority.weight);
          if (cmp != 0) return cmp;
          return b.createdAt.compareTo(a.createdAt);
        case TaskSortOption.createdAtDesc:
          return b.createdAt.compareTo(a.createdAt);
        case TaskSortOption.titleAsc:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });

    return filtered;
  });
});

/// Finds a single task from the live stream by [taskId].
final taskByIdProvider = Provider.family<TaskEntity?, String>((ref, taskId) {
  final tasks = ref.watch(tasksStreamProvider).valueOrNull ?? const [];
  for (final task in tasks) {
    if (task.id == taskId) return task;
  }
  return null;
});

/// State for task mutations (create, update, delete, status change).
class TaskActionState {
  const TaskActionState({this.isLoading = false, this.errorMessage});

  final bool isLoading;
  final String? errorMessage;

  TaskActionState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TaskActionState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Controller handling Task CRUD and status/priority mutations.
class TaskController extends StateNotifier<TaskActionState> {
  TaskController({
    required TaskRepository repository,
    required String? userId,
  }) : _repository = repository,
       _userId = userId,
       super(const TaskActionState());

  final TaskRepository _repository;
  final String? _userId;

  String _requireUserId() {
    final uid = _userId;
    if (uid == null || uid.isEmpty) {
      throw StateError('Pengguna belum masuk. Silakan login kembali.');
    }
    return uid;
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<TaskEntity?> createTask({
    required String title,
    String? description,
    required String category,
    required TaskPriority priority,
    required TaskStatus status,
    DateTime? startDate,
    DateTime? dueDate,
    String? dueTime,
    String? notes,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final uid = _requireUserId();
      final now = DateTime.now();
      final newTask = TaskEntity(
        id: '',
        userId: uid,
        title: title.trim(),
        description: description?.trim().isEmpty == true
            ? null
            : description?.trim(),
        category: category,
        priority: priority,
        status: status,
        startDate: startDate,
        dueDate: dueDate,
        dueTime: dueTime?.trim().isEmpty == true ? null : dueTime?.trim(),
        notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
        createdAt: now,
        updatedAt: now,
        completedAt: status == TaskStatus.completed ? now : null,
      );

      final created = await _repository.createTask(newTask);
      state = state.copyWith(isLoading: false, clearError: true);
      return created;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal membuat tugas: ${e.toString()}',
      );
      return null;
    }
  }

  Future<bool> updateTask(TaskEntity task) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      _requireUserId();
      await _repository.updateTask(task);
      state = state.copyWith(isLoading: false, clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memperbarui tugas: ${e.toString()}',
      );
      return false;
    }
  }

  Future<bool> toggleComplete(TaskEntity task) async {
    final nextStatus = task.isCompleted
        ? TaskStatus.todo
        : TaskStatus.completed;
    return changeStatus(task, nextStatus);
  }

  Future<bool> changeStatus(TaskEntity task, TaskStatus newStatus) async {
    final now = DateTime.now();
    final updated = task.copyWith(
      status: newStatus,
      updatedAt: now,
      completedAt: newStatus == TaskStatus.completed ? now : null,
      clearCompletedAt: newStatus != TaskStatus.completed,
    );
    return updateTask(updated);
  }

  Future<bool> changePriority(TaskEntity task, TaskPriority newPriority) async {
    final updated = task.copyWith(
      priority: newPriority,
      updatedAt: DateTime.now(),
    );
    return updateTask(updated);
  }

  Future<bool> deleteTask(String taskId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final uid = _requireUserId();
      await _repository.deleteTask(uid, taskId);
      state = state.copyWith(isLoading: false, clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal menghapus tugas: ${e.toString()}',
      );
      return false;
    }
  }
}

final taskControllerProvider =
    StateNotifierProvider<TaskController, TaskActionState>((ref) {
      final repository = ref.watch(taskRepositoryProvider);
      final userId = ref.watch(authControllerProvider).user?.id;
      return TaskController(repository: repository, userId: userId);
    });
