import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../tasks/presentation/controllers/task_controller.dart';
import '../../data/repositories/firestore_event_repository.dart';
import '../../domain/entities/calendar_item.dart';
import '../../domain/entities/event_entity.dart';
import '../../domain/repositories/event_repository.dart';

/// Global provider for [EventRepository]. Overridable in tests.
final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return FirestoreEventRepository();
});

/// Real-time stream of events belonging to the currently authenticated user.
final eventsStreamProvider = StreamProvider<List<EventEntity>>((ref) {
  final userId = ref.watch(authControllerProvider).user?.id;
  if (userId == null || userId.isEmpty) {
    return Stream.value(const []);
  }
  return ref.watch(eventRepositoryProvider).watchEvents(userId);
});

/// Combines user events and deadline-bearing tasks into unified [CalendarItem]s
/// without duplicating tasks as events.
final calendarItemsProvider = Provider<AsyncValue<List<CalendarItem>>>((ref) {
  final eventsAsync = ref.watch(eventsStreamProvider);
  final tasksAsync = ref.watch(tasksStreamProvider);

  if (eventsAsync.isLoading && !eventsAsync.hasValue) {
    return const AsyncLoading();
  }
  if (eventsAsync.hasError) {
    return AsyncError(eventsAsync.error!, eventsAsync.stackTrace!);
  }

  final events = eventsAsync.valueOrNull ?? const [];
  final tasks = tasksAsync.valueOrNull ?? const [];

  final items = <CalendarItem>[
    ...events.map(CalendarItem.fromEvent),
    ...tasks.where((t) => t.dueDate != null).map(CalendarItem.fromTask),
  ]..sort((a, b) => a.sortTime.compareTo(b.sortTime));

  return AsyncData(items);
});

/// Finds a single [EventEntity] from the live stream by [eventId].
final eventByIdProvider = Provider.family<EventEntity?, String>((ref, eventId) {
  final events = ref.watch(eventsStreamProvider).valueOrNull ?? const [];
  for (final event in events) {
    if (event.id == eventId) return event;
  }
  return null;
});

/// State for calendar navigation (view mode, selected day, focused month).
class CalendarNavigationState {
  CalendarNavigationState({
    this.viewMode = CalendarViewMode.monthly,
    DateTime? selectedDate,
    DateTime? focusedMonth,
  }) : selectedDate = _dateOnly(selectedDate ?? DateTime.now()),
       focusedMonth = DateTime(
         (focusedMonth ?? selectedDate ?? DateTime.now()).year,
         (focusedMonth ?? selectedDate ?? DateTime.now()).month,
       );

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  final CalendarViewMode viewMode;
  final DateTime selectedDate;
  final DateTime focusedMonth;

  CalendarNavigationState copyWith({
    CalendarViewMode? viewMode,
    DateTime? selectedDate,
    DateTime? focusedMonth,
  }) {
    return CalendarNavigationState(
      viewMode: viewMode ?? this.viewMode,
      selectedDate: selectedDate ?? this.selectedDate,
      focusedMonth: focusedMonth ?? this.focusedMonth,
    );
  }
}

class CalendarNavigationNotifier
    extends StateNotifier<CalendarNavigationState> {
  CalendarNavigationNotifier() : super(CalendarNavigationState());

  void setViewMode(CalendarViewMode mode) {
    state = state.copyWith(viewMode: mode);
  }

  void selectDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    state = state.copyWith(
      selectedDate: normalized,
      focusedMonth: DateTime(normalized.year, normalized.month),
    );
  }

  void goToToday() {
    final now = DateTime.now();
    selectDate(now);
  }

  void previousPeriod() {
    switch (state.viewMode) {
      case CalendarViewMode.monthly:
        final prevMonth = DateTime(
          state.focusedMonth.year,
          state.focusedMonth.month - 1,
        );
        state = state.copyWith(
          focusedMonth: prevMonth,
          selectedDate: DateTime(prevMonth.year, prevMonth.month, 1),
        );
      case CalendarViewMode.weekly:
        selectDate(state.selectedDate.subtract(const Duration(days: 7)));
      case CalendarViewMode.daily:
        selectDate(state.selectedDate.subtract(const Duration(days: 1)));
    }
  }

  void nextPeriod() {
    switch (state.viewMode) {
      case CalendarViewMode.monthly:
        final nextMonth = DateTime(
          state.focusedMonth.year,
          state.focusedMonth.month + 1,
        );
        state = state.copyWith(
          focusedMonth: nextMonth,
          selectedDate: DateTime(nextMonth.year, nextMonth.month, 1),
        );
      case CalendarViewMode.weekly:
        selectDate(state.selectedDate.add(const Duration(days: 7)));
      case CalendarViewMode.daily:
        selectDate(state.selectedDate.add(const Duration(days: 1)));
    }
  }
}

final calendarNavigationProvider =
    StateNotifierProvider<CalendarNavigationNotifier, CalendarNavigationState>(
      (ref) => CalendarNavigationNotifier(),
    );

/// Real-time Dashboard summary for Smart Calendar.
class CalendarDashboardSummary {
  const CalendarDashboardSummary({
    this.todaysSchedule = const [],
    this.upcomingEvents = const [],
    this.nextEvent,
    this.todaysEventCount = 0,
  });

  final List<CalendarItem> todaysSchedule;
  final List<EventEntity> upcomingEvents;
  final EventEntity? nextEvent;
  final int todaysEventCount;
}

final calendarDashboardSummaryProvider = Provider<CalendarDashboardSummary>((
  ref,
) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  final items = ref.watch(calendarItemsProvider).valueOrNull ?? const [];
  final events = ref.watch(eventsStreamProvider).valueOrNull ?? const [];

  final todaysSchedule = items.where((item) => item.occursOn(today)).toList();
  final todaysEventCount = todaysSchedule.where((i) => i.isEvent).length;

  final upcomingEvents =
      events.where((e) => e.endAt.toLocal().isAfter(now)).toList()
        ..sort((a, b) => a.startAt.compareTo(b.startAt));

  return CalendarDashboardSummary(
    todaysSchedule: todaysSchedule,
    upcomingEvents: upcomingEvents,
    nextEvent: upcomingEvents.isNotEmpty ? upcomingEvents.first : null,
    todaysEventCount: todaysEventCount,
  );
});

/// State for Event CRUD mutations.
class CalendarActionState {
  const CalendarActionState({this.isLoading = false, this.errorMessage});

  final bool isLoading;
  final String? errorMessage;

  CalendarActionState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CalendarActionState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Controller handling Event CRUD operations.
class CalendarController extends StateNotifier<CalendarActionState> {
  CalendarController({
    required EventRepository repository,
    required String? userId,
  }) : _repository = repository,
       _userId = userId,
       super(const CalendarActionState());

  final EventRepository _repository;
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

  Future<EventEntity?> createEvent({
    required String title,
    String? description,
    required String category,
    required DateTime startAt,
    required DateTime endAt,
    String? location,
    String? notes,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final uid = _requireUserId();
      final now = DateTime.now();
      final newEvent = EventEntity(
        id: '',
        userId: uid,
        title: title.trim(),
        description: description?.trim().isEmpty == true
            ? null
            : description?.trim(),
        category: category,
        startAt: startAt,
        endAt: endAt,
        location: location?.trim().isEmpty == true ? null : location?.trim(),
        notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
        createdAt: now,
        updatedAt: now,
      );

      final created = await _repository.createEvent(newEvent);
      state = state.copyWith(isLoading: false, clearError: true);
      return created;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal membuat agenda: ${e.toString()}',
      );
      return null;
    }
  }

  Future<bool> updateEvent(EventEntity event) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      _requireUserId();
      await _repository.updateEvent(event);
      state = state.copyWith(isLoading: false, clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memperbarui agenda: ${e.toString()}',
      );
      return false;
    }
  }

  Future<bool> deleteEvent(String eventId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final uid = _requireUserId();
      await _repository.deleteEvent(uid, eventId);
      state = state.copyWith(isLoading: false, clearError: true);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal menghapus agenda: ${e.toString()}',
      );
      return false;
    }
  }
}

final calendarControllerProvider =
    StateNotifierProvider<CalendarController, CalendarActionState>((ref) {
      final repository = ref.watch(eventRepositoryProvider);
      final userId = ref.watch(authControllerProvider).user?.id;
      return CalendarController(repository: repository, userId: userId);
    });
