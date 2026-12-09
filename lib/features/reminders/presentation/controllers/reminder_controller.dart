import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/notification_service.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../data/repositories/firestore_reminder_repository.dart';
import '../../domain/entities/reminder_entity.dart';
import '../../domain/repositories/reminder_repository.dart';

/// Global provider for [NotificationService]. Overridable in tests.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return LocalNotificationService();
});

/// Global provider for [ReminderRepository]. Overridable in tests.
final reminderRepositoryProvider = Provider<ReminderRepository>((ref) {
  return FirestoreReminderRepository();
});

/// Real-time stream of reminders belonging to the currently authenticated user.
final remindersStreamProvider = StreamProvider<List<ReminderEntity>>((ref) {
  final userId = ref.watch(authControllerProvider).user?.id;
  if (userId == null || userId.isEmpty) {
    return Stream.value(const []);
  }
  return ref.watch(reminderRepositoryProvider).watchReminders(userId);
});

/// Counts for all 6 Smart Reminder dashboard categories.
class ReminderSummary {
  const ReminderSummary({
    this.todayCount = 0,
    this.upcomingCount = 0,
    this.completedCount = 0,
    this.missedCount = 0,
    this.activeCount = 0,
    this.historyCount = 0,
  });

  final int todayCount;
  final int upcomingCount;
  final int completedCount;
  final int missedCount;
  final int activeCount;
  final int historyCount;

  int countFor(ReminderFilterCategory category) {
    return switch (category) {
      ReminderFilterCategory.today => todayCount,
      ReminderFilterCategory.upcoming => upcomingCount,
      ReminderFilterCategory.active => activeCount,
      ReminderFilterCategory.missed => missedCount,
      ReminderFilterCategory.completed => completedCount,
      ReminderFilterCategory.history => historyCount,
    };
  }

  factory ReminderSummary.fromReminders(List<ReminderEntity> reminders) {
    final now = DateTime.now();
    int today = 0;
    int upcoming = 0;
    int completed = 0;
    int missed = 0;
    int active = 0;

    for (final r in reminders) {
      if (r.isToday(now) && !r.isCompleted) today++;
      if (r.isUpcoming(now)) upcoming++;
      if (r.isCompleted) completed++;
      if (r.isMissed(now)) missed++;
      if (r.isActive && !r.isCompleted) active++;
    }

    return ReminderSummary(
      todayCount: today,
      upcomingCount: upcoming,
      completedCount: completed,
      missedCount: missed,
      activeCount: active,
      historyCount: reminders.length,
    );
  }
}

final reminderSummaryProvider = Provider<ReminderSummary>((ref) {
  final reminders = ref.watch(remindersStreamProvider).valueOrNull ?? const [];
  return ReminderSummary.fromReminders(reminders);
});

final reminderFilterCategoryProvider = StateProvider<ReminderFilterCategory>(
  (ref) => ReminderFilterCategory.today,
);

final filteredRemindersProvider = Provider<AsyncValue<List<ReminderEntity>>>((
  ref,
) {
  final remindersAsync = ref.watch(remindersStreamProvider);
  final category = ref.watch(reminderFilterCategoryProvider);
  final now = DateTime.now();

  return remindersAsync.whenData((reminders) {
    final list = reminders.where((r) {
      return switch (category) {
        ReminderFilterCategory.today => r.isToday(now) && !r.isCompleted,
        ReminderFilterCategory.upcoming => r.isUpcoming(now),
        ReminderFilterCategory.active => r.isActive && !r.isCompleted,
        ReminderFilterCategory.missed => r.isMissed(now),
        ReminderFilterCategory.completed => r.isCompleted,
        ReminderFilterCategory.history => true,
      };
    }).toList();

    list.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  });
});

final reminderByIdProvider = Provider.family<ReminderEntity?, String>((
  ref,
  reminderId,
) {
  final reminders = ref.watch(remindersStreamProvider).valueOrNull ?? const [];
  for (final r in reminders) {
    if (r.id == reminderId) return r;
  }
  return null;
});

class ReminderActionState {
  const ReminderActionState({this.isLoading = false, this.errorMessage});

  final bool isLoading;
  final String? errorMessage;

  ReminderActionState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ReminderActionState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Controller coordinating Reminder CRUD with Local Notifications.
class ReminderController extends StateNotifier<ReminderActionState> {
  ReminderController({
    required ReminderRepository repository,
    required NotificationService notificationService,
    required String? userId,
  }) : _repository = repository,
       _notificationService = notificationService,
       _userId = userId,
       super(const ReminderActionState());

  final ReminderRepository _repository;
  final NotificationService _notificationService;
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

  Future<void> _syncNotification(ReminderEntity reminder) async {
    try {
      if (reminder.isActive && !reminder.isCompleted) {
        await _notificationService.requestPermissions();
        await _notificationService.scheduleReminder(reminder);
      } else {
        await _notificationService.cancelReminder(reminder.notificationId);
      }
    } catch (e) {
      debugPrint('Notification scheduling warning: $e');
    }
  }

  Future<ReminderEntity?> createReminder({
    required String title,
    String? description,
    required DateTime scheduledAt,
    required String category,
    required ReminderPriority priority,
    required ReminderRepeatType repeatType,
    Map<String, dynamic>? repeatConfig,
    bool isActive = true,
    String? relatedTaskId,
    String? relatedEventId,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final uid = _requireUserId();
      final now = DateTime.now();
      final reminder = ReminderEntity(
        id: '',
        userId: uid,
        title: title.trim(),
        description: description?.trim().isEmpty == true
            ? null
            : description?.trim(),
        scheduledAt: scheduledAt,
        category: category,
        priority: priority,
        repeatType: repeatType,
        repeatConfig: repeatConfig,
        isActive: isActive,
        isCompleted: false,
        notificationId: 0,
        relatedTaskId: relatedTaskId,
        relatedEventId: relatedEventId,
        createdAt: now,
        updatedAt: now,
      );

      final created = await _repository.createReminder(reminder);
      await _syncNotification(created);
      state = state.copyWith(isLoading: false, clearError: true);
      return created;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal membuat pengingat: ${e.toString()}',
      );
      return null;
    }
  }

  Future<bool> updateReminder(ReminderEntity reminder) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      _requireUserId();
      await _repository.updateReminder(reminder);
      await _syncNotification(reminder);
      state = state.copyWith(isLoading: false, clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memperbarui pengingat: ${e.toString()}',
      );
      return false;
    }
  }

  Future<bool> toggleActive(ReminderEntity reminder) async {
    final updated = reminder.copyWith(
      isActive: !reminder.isActive,
      updatedAt: DateTime.now(),
    );
    return updateReminder(updated);
  }

  Future<bool> toggleCompleted(ReminderEntity reminder) async {
    final nextCompleted = !reminder.isCompleted;
    final updated = reminder.copyWith(
      isCompleted: nextCompleted,
      isActive: nextCompleted ? false : true,
      updatedAt: DateTime.now(),
    );
    return updateReminder(updated);
  }

  Future<bool> rescheduleReminder(
    ReminderEntity reminder,
    DateTime newScheduledAt,
  ) async {
    final updated = reminder.copyWith(
      scheduledAt: newScheduledAt,
      isActive: true,
      isCompleted: false,
      updatedAt: DateTime.now(),
    );
    return updateReminder(updated);
  }

  Future<bool> deleteReminder(ReminderEntity reminder) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final uid = _requireUserId();
      await _notificationService.cancelReminder(reminder.notificationId);
      await _repository.deleteReminder(uid, reminder.id);
      state = state.copyWith(isLoading: false, clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal menghapus pengingat: ${e.toString()}',
      );
      return false;
    }
  }
}

final reminderControllerProvider =
    StateNotifierProvider<ReminderController, ReminderActionState>((ref) {
      final repository = ref.watch(reminderRepositoryProvider);
      final notificationService = ref.watch(notificationServiceProvider);
      final userId = ref.watch(authControllerProvider).user?.id;
      return ReminderController(
        repository: repository,
        notificationService: notificationService,
        userId: userId,
      );
    });
