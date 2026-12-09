import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_pilot/app/app.dart';
import 'package:life_pilot/core/constants/app_strings.dart';
import 'package:life_pilot/core/errors/auth_failure.dart';
import 'package:life_pilot/features/auth/domain/entities/user_entity.dart';
import 'package:life_pilot/features/auth/domain/repositories/auth_repository.dart';
import 'package:life_pilot/features/auth/presentation/controllers/auth_controller.dart';
import 'package:life_pilot/features/calendar/domain/entities/event_entity.dart';
import 'package:life_pilot/features/calendar/domain/repositories/event_repository.dart';
import 'package:life_pilot/features/calendar/presentation/controllers/calendar_controller.dart';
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
      displayName: 'Calendar Pilot',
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

class FakeEventRepository implements EventRepository {
  FakeEventRepository({List<EventEntity>? initialEvents})
    : _events = List.of(initialEvents ?? const []) {
    _emit();
  }

  final List<EventEntity> _events;
  final _controller = StreamController<List<EventEntity>>.broadcast();
  int _seq = 1;

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_events));
    }
  }

  @override
  Stream<List<EventEntity>> watchEvents(String userId) async* {
    yield _events.where((e) => e.userId == userId).toList();
    yield* _controller.stream.map(
      (all) => all.where((e) => e.userId == userId).toList(),
    );
  }

  @override
  Future<List<EventEntity>> getEvents(String userId) async {
    return _events.where((e) => e.userId == userId).toList();
  }

  @override
  Future<EventEntity?> getEventById(String userId, String eventId) async {
    for (final e in _events) {
      if (e.id == eventId && e.userId == userId) return e;
    }
    return null;
  }

  @override
  Future<EventEntity> createEvent(EventEntity event) async {
    final now = DateTime.now();
    final created = event.copyWith(
      id: event.id.isEmpty ? 'evt_${_seq++}' : event.id,
      createdAt: now,
      updatedAt: now,
    );
    _events.add(created);
    _emit();
    return created;
  }

  @override
  Future<void> updateEvent(EventEntity event) async {
    final idx = _events.indexWhere(
      (e) => e.id == event.id && e.userId == event.userId,
    );
    if (idx != -1) {
      _events[idx] = event;
      _emit();
    }
  }

  @override
  Future<void> deleteEvent(String userId, String eventId) async {
    _events.removeWhere((e) => e.id == eventId && e.userId == userId);
    _emit();
  }
}

class _FakeTaskRepo implements TaskRepository {
  _FakeTaskRepo({List<TaskEntity>? initialTasks})
    : _tasks = List.of(initialTasks ?? const []) {
    _emit();
  }

  final List<TaskEntity> _tasks;
  final _controller = StreamController<List<TaskEntity>>.broadcast();

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_tasks));
    }
  }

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
  Future<void> updateTask(TaskEntity task) async {
    final idx = _tasks.indexWhere((t) => t.id == task.id);
    if (idx != -1) {
      _tasks[idx] = task;
      _emit();
    }
  }

  @override
  Future<void> deleteTask(String userId, String taskId) async {
    _tasks.removeWhere((t) => t.id == taskId && t.userId == userId);
    _emit();
  }
}

void main() {
  late _FakeAuthRepo fakeAuth;
  late FakeEventRepository fakeEvents;
  late _FakeTaskRepo fakeTasks;

  final now = DateTime.now();
  final todayMorning = DateTime(now.year, now.month, now.day, 10, 0);
  final futureEventStart = now.add(const Duration(hours: 2));

  setUp(() {
    fakeAuth = _FakeAuthRepo();
    fakeEvents = FakeEventRepository(
      initialEvents: [
        EventEntity(
          id: 'e1',
          userId: 'user_a',
          title: 'Design Review Sprint',
          description: 'Review UI Calendar',
          category: 'Meeting',
          startAt: futureEventStart,
          endAt: futureEventStart.add(const Duration(hours: 1)),
          location: 'Google Meet',
          createdAt: now,
          updatedAt: now,
        ),
        // Belongs to another user — must be isolated
        EventEntity(
          id: 'e_other',
          userId: 'user_b',
          title: 'Private User B Meeting',
          category: 'Personal',
          startAt: todayMorning,
          endAt: todayMorning.add(const Duration(hours: 1)),
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
    fakeTasks = _FakeTaskRepo(
      initialTasks: [
        TaskEntity(
          id: 't1',
          userId: 'user_a',
          title: 'Submit Laporan Keuangan',
          category: 'Finance',
          priority: TaskPriority.high,
          status: TaskStatus.todo,
          dueDate: now,
          dueTime: '17:00',
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(fakeAuth),
        eventRepositoryProvider.overrideWithValue(fakeEvents),
        taskRepositoryProvider.overrideWithValue(fakeTasks),
      ],
      child: const LifePilotApp(),
    );
  }

  Future<void> signInAndOpenCalendar(WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle(const Duration(seconds: 4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'pilot@lifepilot.ai');
    await tester.enterText(fields.at(1), 'ValidPass123');
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(AppStrings.calendar));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.calendar));
    await tester.pumpAndSettle();
  }

  test('Timezone: EventEntity serializes UTC ISO-8601 and parses to local', () {
    final localTime = DateTime(2026, 12, 5, 14, 30);
    final event = EventEntity(
      id: 'tz_1',
      userId: 'user_a',
      title: 'Timezone Check',
      startAt: localTime,
      endAt: localTime.add(const Duration(hours: 1)),
      createdAt: localTime,
      updatedAt: localTime,
    );

    final map = event.toMap();
    expect((map['startAt'] as String).endsWith('Z'), isTrue);

    final restored = EventEntity.fromMap(map);
    expect(restored.startAt.isUtc, isFalse);
    expect(restored.startAt, localTime);
  });

  test(
    'User isolation: EventRepository scopes events strictly by userId',
    () async {
      final userAEvents = await fakeEvents.getEvents('user_a');
      final userBEvents = await fakeEvents.getEvents('user_b');

      expect(userAEvents.length, 1);
      expect(userAEvents.first.id, 'e1');
      expect(userBEvents.length, 1);
      expect(userBEvents.first.title, 'Private User B Meeting');
    },
  );

  testWidgets('Dashboard shows real Next Event and Today Schedule', (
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
      find.text("Today's Schedule"),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text("Today's Schedule"), findsOneWidget);
    expect(find.text('Design Review Sprint'), findsWidgets);
    expect(find.text('Agenda Hari Ini'), findsOneWidget);
  });

  testWidgets(
    'Calendar switches Monthly/Weekly/Daily, navigates dates, and shows linked Tasks without duplication',
    (tester) async {
      await signInAndOpenCalendar(tester);

      expect(find.text('Smart Calendar'), findsOneWidget);
      // Both event and task deadline appear on today's agenda; user_b event is hidden
      expect(find.text('Design Review Sprint'), findsOneWidget);
      expect(find.text('Submit Laporan Keuangan'), findsOneWidget);
      expect(find.text('TASK DEADLINE'), findsOneWidget);
      expect(find.text('EVENT'), findsOneWidget);
      expect(find.text('Private User B Meeting'), findsNothing);

      // Deleting task removes its marker/item from calendar immediately
      await fakeTasks.deleteTask('user_a', 't1');
      await tester.pumpAndSettle();
      expect(find.text('Submit Laporan Keuangan'), findsNothing);

      // Switch to Weekly & Daily views
      await tester.tap(find.text('Weekly'));
      await tester.pumpAndSettle();
      expect(find.text('Design Review Sprint'), findsOneWidget);

      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      expect(find.text('Design Review Sprint'), findsOneWidget);

      // Navigate next day & return via Today button
      await tester.tap(find.byTooltip('Berikutnya'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Design Review Sprint'), findsOneWidget);
    },
  );

  testWidgets('Create, Edit, and Delete Event with confirmation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await signInAndOpenCalendar(tester);

    // Create Event
    await tester.tap(find.text('Tambah Agenda'));
    await tester.pumpAndSettle();

    // Validation on empty title
    await tester.ensureVisible(find.text('Buat Agenda'));
    await tester.tap(find.text('Buat Agenda'));
    await tester.pumpAndSettle();
    expect(find.text('Judul agenda wajib diisi'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'Demo Produk Phase 04B',
    );
    await tester.ensureVisible(find.text('Buat Agenda'));
    await tester.tap(find.text('Buat Agenda'));
    await tester.pumpAndSettle();

    expect(find.text('Demo Produk Phase 04B'), findsOneWidget);

    // Open Event Detail
    await tester.ensureVisible(find.text('Demo Produk Phase 04B'));
    await tester.tap(find.text('Demo Produk Phase 04B'));
    await tester.pumpAndSettle();
    expect(find.text('Detail Agenda'), findsOneWidget);

    // Edit Event
    await tester.tap(find.byTooltip('Edit Agenda'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Demo Produk Final',
    );
    await tester.ensureVisible(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();
    expect(find.text('Demo Produk Final'), findsOneWidget);

    // Delete Event with confirmation
    await tester.tap(find.byTooltip('Hapus Agenda'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Agenda?'), findsOneWidget);

    await tester.tap(find.text('Ya, Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Smart Calendar'), findsOneWidget);
    expect(find.text('Demo Produk Final'), findsNothing);
  });
}
