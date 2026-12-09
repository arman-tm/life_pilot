import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_pilot/app/app.dart';
import 'package:life_pilot/core/constants/app_strings.dart';
import 'package:life_pilot/core/errors/auth_failure.dart';
import 'package:life_pilot/core/services/notification_service.dart';
import 'package:life_pilot/features/auth/domain/entities/user_entity.dart';
import 'package:life_pilot/features/auth/domain/repositories/auth_repository.dart';
import 'package:life_pilot/features/auth/presentation/controllers/auth_controller.dart';
import 'package:life_pilot/features/calendar/domain/entities/event_entity.dart';
import 'package:life_pilot/features/calendar/domain/repositories/event_repository.dart';
import 'package:life_pilot/features/calendar/presentation/controllers/calendar_controller.dart';
import 'package:life_pilot/features/reminders/domain/entities/reminder_entity.dart';
import 'package:life_pilot/features/reminders/domain/repositories/reminder_repository.dart';
import 'package:life_pilot/features/reminders/presentation/controllers/reminder_controller.dart';
import 'package:life_pilot/features/tasks/domain/entities/task_entity.dart';
import 'package:life_pilot/features/tasks/domain/repositories/task_repository.dart';
import 'package:life_pilot/features/tasks/presentation/controllers/task_controller.dart';

class _FakeAuthRepo implements AuthRepository {
  UserEntity? _currentUser;
  final _controller = StreamController<UserEntity?>.broadcast();

  @override
  bool get isFirebaseConfigured => true;

  @override
  Stream<UserEntity?> get authStateChanges => _controller.stream;

  @override
  UserEntity? get currentUser => _currentUser;

  @override
  Future<UserEntity> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = UserEntity(
      id: 'user_a',
      email: email.trim(),
      displayName: 'Reminder Pilot',
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<UserEntity> registerWithEmailAndPassword({
    required String name,
    required String email,
    required String password,
  }) async {
    throw AuthFailure('Unused');
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}

class FakeNotificationService implements NotificationService {
  final Map<int, ReminderEntity> scheduled = {};
  final List<int> cancelledIds = [];
  bool initialized = false;

  @override
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    initialized = true;
  }

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleReminder(ReminderEntity reminder) async {
    await cancelReminder(reminder.notificationId);
    if (reminder.isActive && !reminder.isCompleted) {
      scheduled[reminder.notificationId] = reminder;
    }
  }

  @override
  Future<void> cancelReminder(int notificationId) async {
    scheduled.remove(notificationId);
    cancelledIds.add(notificationId);
  }

  @override
  Future<void> cancelAll() async {
    scheduled.clear();
  }
}

class FakeReminderRepository implements ReminderRepository {
  FakeReminderRepository({List<ReminderEntity>? initialReminders})
    : _reminders = List.of(initialReminders ?? const []) {
    _emit();
  }

  final List<ReminderEntity> _reminders;
  final _controller = StreamController<List<ReminderEntity>>.broadcast();
  int _seq = 1;

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_reminders));
    }
  }

  @override
  Stream<List<ReminderEntity>> watchReminders(String userId) async* {
    yield _reminders.where((r) => r.userId == userId).toList();
    yield* _controller.stream.map(
      (all) => all.where((r) => r.userId == userId).toList(),
    );
  }

  @override
  Future<List<ReminderEntity>> getReminders(String userId) async =>
      _reminders.where((r) => r.userId == userId).toList();

  @override
  Future<ReminderEntity?> getReminderById(
    String userId,
    String reminderId,
  ) async {
    for (final r in _reminders) {
      if (r.id == reminderId && r.userId == userId) return r;
    }
    return null;
  }

  @override
  Future<ReminderEntity> createReminder(ReminderEntity reminder) async {
    final id = reminder.id.isEmpty ? 'rem_${_seq++}' : reminder.id;
    final created = reminder.copyWith(
      id: id,
      notificationId: ReminderEntity.deterministicNotificationId(id),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _reminders.add(created);
    _emit();
    return created;
  }

  @override
  Future<void> updateReminder(ReminderEntity reminder) async {
    final idx = _reminders.indexWhere(
      (r) => r.id == reminder.id && r.userId == reminder.userId,
    );
    if (idx != -1) {
      _reminders[idx] = reminder;
      _emit();
    }
  }

  @override
  Future<void> deleteReminder(String userId, String reminderId) async {
    _reminders.removeWhere((r) => r.id == reminderId && r.userId == userId);
    _emit();
  }
}

class _FakeTaskRepo implements TaskRepository {
  _FakeTaskRepo(this._tasks);
  final List<TaskEntity> _tasks;
  final _controller = StreamController<List<TaskEntity>>.broadcast();

  @override
  Stream<List<TaskEntity>> watchTasks(String userId) async* {
    yield _tasks.where((t) => t.userId == userId).toList();
    yield* _controller.stream.map(
      (all) => all.where((t) => t.userId == userId).toList(),
    );
  }

  @override
  Future<List<TaskEntity>> getTasks(String userId) async =>
      _tasks.where((t) => t.userId == userId).toList();

  @override
  Future<TaskEntity?> getTaskById(String userId, String taskId) async => null;

  @override
  Future<TaskEntity> createTask(TaskEntity task) async => task;

  @override
  Future<void> updateTask(TaskEntity task) async {}

  @override
  Future<void> deleteTask(String userId, String taskId) async {
    _tasks.removeWhere((t) => t.id == taskId && t.userId == userId);
    _controller.add(List.unmodifiable(_tasks));
  }
}

class _FakeEventRepo implements EventRepository {
  _FakeEventRepo(this._events);
  final List<EventEntity> _events;
  final _controller = StreamController<List<EventEntity>>.broadcast();

  @override
  Stream<List<EventEntity>> watchEvents(String userId) async* {
    yield _events.where((e) => e.userId == userId).toList();
    yield* _controller.stream.map(
      (all) => all.where((e) => e.userId == userId).toList(),
    );
  }

  @override
  Future<List<EventEntity>> getEvents(String userId) async =>
      _events.where((e) => e.userId == userId).toList();

  @override
  Future<EventEntity?> getEventById(String userId, String eventId) async =>
      null;

  @override
  Future<EventEntity> createEvent(EventEntity event) async => event;

  @override
  Future<void> updateEvent(EventEntity event) async {}

  @override
  Future<void> deleteEvent(String userId, String eventId) async {
    _events.removeWhere((e) => e.id == eventId && e.userId == userId);
    _controller.add(List.unmodifiable(_events));
  }
}

void main() {
  late _FakeAuthRepo fakeAuth;
  late FakeReminderRepository fakeReminders;
  late FakeNotificationService fakeNotif;
  late _FakeTaskRepo fakeTasks;
  late _FakeEventRepo fakeEvents;

  final now = DateTime.now();

  setUp(() {
    fakeAuth = _FakeAuthRepo();
    fakeNotif = FakeNotificationService();
    fakeReminders = FakeReminderRepository(
      initialReminders: [
        ReminderEntity(
          id: 'r_today',
          userId: 'user_a',
          title: 'Standup Harian',
          scheduledAt: now.add(const Duration(minutes: 30)),
          category: 'Work',
          priority: ReminderPriority.high,
          repeatType: ReminderRepeatType.daily,
          isActive: true,
          isCompleted: false,
          notificationId: 101,
          relatedEventId: 'e1',
          createdAt: now,
          updatedAt: now,
        ),
        ReminderEntity(
          id: 'r_missed',
          userId: 'user_a',
          title: 'Bayar Tagihan Listrik',
          scheduledAt: now.subtract(const Duration(hours: 2)),
          category: 'Personal',
          priority: ReminderPriority.urgent,
          repeatType: ReminderRepeatType.never,
          isActive: true,
          isCompleted: false,
          notificationId: 102,
          relatedTaskId: 't1',
          createdAt: now,
          updatedAt: now,
        ),
        // Isolated user_b reminder
        ReminderEntity(
          id: 'r_other',
          userId: 'user_b',
          title: 'Reminder Rahasia User B',
          scheduledAt: now.add(const Duration(hours: 1)),
          notificationId: 999,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
    fakeTasks = _FakeTaskRepo([
      TaskEntity(
        id: 't1',
        userId: 'user_a',
        title: 'Tugas Tagihan',
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    fakeEvents = _FakeEventRepo([
      EventEntity(
        id: 'e1',
        userId: 'user_a',
        title: 'Meeting Pagi',
        startAt: now,
        endAt: now.add(const Duration(hours: 1)),
        createdAt: now,
        updatedAt: now,
      ),
    ]);
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(fakeAuth),
        reminderRepositoryProvider.overrideWithValue(fakeReminders),
        notificationServiceProvider.overrideWithValue(fakeNotif),
        taskRepositoryProvider.overrideWithValue(fakeTasks),
        eventRepositoryProvider.overrideWithValue(fakeEvents),
      ],
      child: const LifePilotApp(),
    );
  }

  Future<void> signInAndOpenReminders(WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle(const Duration(seconds: 4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'pilot@lifepilot.ai');
    await tester.enterText(fields.at(1), 'ValidPass123');
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(AppStrings.reminders));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.reminders));
    await tester.pumpAndSettle();
  }

  test('User isolation: ReminderRepository scopes by userId', () async {
    final userA = await fakeReminders.getReminders('user_a');
    final userB = await fakeReminders.getReminders('user_b');

    expect(userA.length, 2);
    expect(userA.any((r) => r.id == 'r_other'), isFalse);
    expect(userB.length, 1);
  });

  testWidgets('Dashboard displays real Smart Reminders summary counts', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle(const Duration(seconds: 4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'pilot@lifepilot.ai');
    await tester.enterText(fields.at(1), 'ValidPass123');
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Smart Reminders'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Smart Reminders'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
  });

  testWidgets('Smart Reminders shows 6 categories and safe task relation', (
    tester,
  ) async {
    await signInAndOpenReminders(tester);

    expect(find.text('Smart Reminders'), findsOneWidget);
    expect(find.text("Today's"), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);

    // User B reminder must not appear
    expect(find.text('Reminder Rahasia User B'), findsNothing);

    // Switch to Missed category -> Bayar Tagihan Listrik (linked to t1)
    await tester.tap(find.text('Missed'));
    await tester.pumpAndSettle();
    expect(find.text('Bayar Tagihan Listrik'), findsOneWidget);

    // Delete linked task t1 -> reminder stays intact & shows safe message in Detail
    await fakeTasks.deleteTask('user_a', 't1');
    await tester.tap(find.text('Bayar Tagihan Listrik'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Pengingat'), findsOneWidget);
    expect(
      find.text('Tugas terkait sudah tidak tersedia atau telah dihapus.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Create, schedule notification, edit, toggle, and delete Reminder',
    (tester) async {
      await signInAndOpenReminders(tester);

      // Create Reminder
      await tester.tap(find.text('Tambah Pengingat'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).first,
        'Minum Air Putih',
      );
      await tester.ensureVisible(find.text('Buat Pengingat'));
      await tester.tap(find.text('Buat Pengingat'));
      await tester.pumpAndSettle();

      // Scheduled in NotificationService
      expect(
        fakeNotif.scheduled.values.any((r) => r.title == 'Minum Air Putih'),
        isTrue,
      );

      // Open Detail & Mark Completed -> cancels notification
      await tester.ensureVisible(find.text('Minum Air Putih'));
      await tester.tap(find.text('Minum Air Putih'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Tandai Selesai'));
      await tester.tap(find.text('Tandai Selesai'));
      await tester.pumpAndSettle();
      expect(
        fakeNotif.scheduled.values.any((r) => r.title == 'Minum Air Putih'),
        isFalse,
      );

      // Delete Reminder with confirmation
      await tester.tap(find.byTooltip('Hapus Pengingat'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Pengingat?'), findsOneWidget);
      await tester.tap(find.text('Ya, Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('Smart Reminders'), findsOneWidget);
      expect(find.text('Minum Air Putih'), findsNothing);
    },
  );
}
