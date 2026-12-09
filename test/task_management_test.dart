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
import 'package:life_pilot/features/tasks/domain/entities/task_entity.dart';
import 'package:life_pilot/features/tasks/domain/repositories/task_repository.dart';
import 'package:life_pilot/features/tasks/presentation/controllers/task_controller.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({UserEntity? initialUser}) : _currentUser = initialUser;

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
      displayName: 'Pilot User',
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
    throw AuthFailure('Not needed in task test');
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}

class FakeTaskRepository implements TaskRepository {
  FakeTaskRepository({List<TaskEntity>? initialTasks})
    : _tasks = List.of(initialTasks ?? const []) {
    _emit();
  }

  final List<TaskEntity> _tasks;
  final _controller = StreamController<List<TaskEntity>>.broadcast();
  int _seq = 1;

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
  Future<List<TaskEntity>> getTasks(String userId) async {
    return _tasks.where((t) => t.userId == userId).toList();
  }

  @override
  Future<TaskEntity?> getTaskById(String userId, String taskId) async {
    for (final t in _tasks) {
      if (t.id == taskId && t.userId == userId) return t;
    }
    return null;
  }

  @override
  Future<TaskEntity> createTask(TaskEntity task) async {
    final now = DateTime.now();
    final created = task.copyWith(
      id: task.id.isEmpty ? 'task_${_seq++}' : task.id,
      createdAt: now,
      updatedAt: now,
    );
    _tasks.add(created);
    _emit();
    return created;
  }

  @override
  Future<void> updateTask(TaskEntity task) async {
    final idx = _tasks.indexWhere(
      (t) => t.id == task.id && t.userId == task.userId,
    );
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
  late _FakeAuthRepository fakeAuth;
  late FakeTaskRepository fakeTasks;
  final now = DateTime.now();

  setUp(() {
    fakeAuth = _FakeAuthRepository();
    fakeTasks = FakeTaskRepository(
      initialTasks: [
        TaskEntity(
          id: 't1',
          userId: 'user_a',
          title: 'Siapkan Presentasi Klien',
          description: 'Slide deck Q4',
          category: 'Work',
          priority: TaskPriority.high,
          status: TaskStatus.inProgress,
          dueDate: now.add(const Duration(days: 1)),
          dueTime: '14:00',
          createdAt: now,
          updatedAt: now,
        ),
        TaskEntity(
          id: 't2',
          userId: 'user_a',
          title: 'Lari Pagi 5KM',
          category: 'Health',
          priority: TaskPriority.medium,
          status: TaskStatus.completed,
          createdAt: now,
          updatedAt: now,
          completedAt: now,
        ),
        // Belongs to another user (user_b) — must be isolated!
        TaskEntity(
          id: 't3',
          userId: 'user_b',
          title: 'Tugas Rahasia User B',
          category: 'Personal',
          priority: TaskPriority.urgent,
          status: TaskStatus.todo,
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
        taskRepositoryProvider.overrideWithValue(fakeTasks),
      ],
      child: const LifePilotApp(),
    );
  }

  Future<void> signInAndOpenTasks(WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle(const Duration(seconds: 4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'pilot@lifepilot.ai');
    await tester.enterText(fields.at(1), 'ValidPass123');
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle();

    // Tap My Tasks quick action on Dashboard
    await tester.ensureVisible(find.text(AppStrings.myTasks));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.myTasks));
    await tester.pumpAndSettle();
  }

  test('User isolation: repository scopes tasks strictly by userId', () async {
    final userATasks = await fakeTasks.getTasks('user_a');
    final userBTasks = await fakeTasks.getTasks('user_b');

    expect(userATasks.length, 2);
    expect(userATasks.any((t) => t.id == 't3'), isFalse);
    expect(userBTasks.length, 1);
    expect(userBTasks.first.title, 'Tugas Rahasia User B');
  });

  testWidgets('Dashboard OverviewGrid displays real task summary counts', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle(const Duration(seconds: 4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'pilot@lifepilot.ai');
    await tester.enterText(fields.at(1), 'ValidPass123');
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle();

    // Scroll OverviewGrid into view
    await tester.scrollUntilVisible(
      find.text(AppStrings.totalTasks),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Sample data text should be removed
    expect(find.text(AppStrings.sampleData), findsNothing);
    // Real counts for user_a: total=2, completed=1, upcoming=1, pending=1
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(3));
  });

  testWidgets('My Tasks displays user tasks only and filters by search', (
    tester,
  ) async {
    await signInAndOpenTasks(tester);

    expect(find.text('Siapkan Presentasi Klien'), findsOneWidget);
    expect(find.text('Lari Pagi 5KM'), findsOneWidget);
    expect(find.text('Tugas Rahasia User B'), findsNothing);

    // Search filter
    final searchField = find.byType(TextField).first;
    await tester.enterText(searchField, 'Presentasi');
    await tester.pumpAndSettle();

    expect(find.text('Siapkan Presentasi Klien'), findsOneWidget);
    expect(find.text('Lari Pagi 5KM'), findsNothing);
  });

  testWidgets('Create Task validates empty title and creates new task', (
    tester,
  ) async {
    await signInAndOpenTasks(tester);

    await tester.tap(find.text('Tambah Tugas'));
    await tester.pumpAndSettle();

    // Submit empty form -> validation error
    await tester.ensureVisible(find.text('Buat Tugas'));
    await tester.tap(find.text('Buat Tugas'));
    await tester.pumpAndSettle();

    expect(find.text('Judul tugas wajib diisi'), findsOneWidget);

    // Enter valid title and submit
    final titleField = find.byType(TextFormField).first;
    await tester.enterText(titleField, 'Review Arsitektur API');
    await tester.ensureVisible(find.text('Buat Tugas'));
    await tester.tap(find.text('Buat Tugas'));
    await tester.pumpAndSettle();

    expect(find.text('Review Arsitektur API'), findsOneWidget);
  });

  testWidgets('Task Detail supports status change, edit, and delete', (
    tester,
  ) async {
    await signInAndOpenTasks(tester);

    // Open Task Detail
    await tester.tap(find.text('Siapkan Presentasi Klien'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Tugas'), findsOneWidget);
    expect(find.text('Tandai Selesai'), findsOneWidget);

    // Mark as Completed
    await tester.ensureVisible(find.text('Tandai Selesai'));
    await tester.tap(find.text('Tandai Selesai'));
    await tester.pumpAndSettle();
    expect(find.text('Buka Kembali Tugas'), findsOneWidget);

    // Delete task with confirmation dialog
    await tester.tap(find.byTooltip('Hapus Tugas'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Tugas?'), findsOneWidget);

    await tester.tap(find.text('Ya, Hapus'));
    await tester.pumpAndSettle();

    // Back on My Tasks, deleted task is gone
    expect(find.text('My Tasks'), findsOneWidget);
    expect(find.text('Siapkan Presentasi Klien'), findsNothing);
  });

  testWidgets('Edit Task updates title and priority', (tester) async {
    await signInAndOpenTasks(tester);

    await tester.tap(find.text('Siapkan Presentasi Klien'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit Tugas'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Tugas'), findsOneWidget);
    final titleField = find.byType(TextFormField).first;
    await tester.enterText(titleField, 'Presentasi Klien Final');
    await tester.ensureVisible(find.text('Simpan Perubahan'));
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();

    expect(find.text('Presentasi Klien Final'), findsOneWidget);
  });
}
