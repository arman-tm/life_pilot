import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_pilot/app/app.dart';
import 'package:life_pilot/core/constants/app_strings.dart';
import 'package:life_pilot/core/errors/auth_failure.dart';
import 'package:life_pilot/core/services/notification_service.dart';
import 'package:life_pilot/core/services/voice_service.dart';
import 'package:life_pilot/features/assistant/data/services/backend_ai_provider.dart';
import 'package:life_pilot/features/assistant/domain/entities/chat_conversation.dart';
import 'package:life_pilot/features/assistant/domain/entities/chat_message.dart';
import 'package:life_pilot/features/assistant/domain/repositories/ai_provider.dart';
import 'package:life_pilot/features/assistant/domain/repositories/chat_repository.dart';
import 'package:life_pilot/features/assistant/presentation/controllers/assistant_controller.dart';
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
      displayName: 'Pilot AI',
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
  }) async => throw AuthFailure('Unused');

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}

class FakeAIProvider implements AIProvider {
  bool shouldThrowNetworkError = false;
  AIUserContext? lastReceivedContext;
  List<ChatMessage> lastHistory = const [];

  @override
  Future<AIProviderResponse> generateReply({
    required List<ChatMessage> history,
    required AIUserContext context,
  }) async {
    lastReceivedContext = context;
    lastHistory = history;

    if (shouldThrowNetworkError) {
      throw const AIProviderException(
        'Koneksi terputus.',
        code: 'NETWORK_ERROR',
      );
    }

    final latestText = history.last.content.toLowerCase();
    if (latestText.contains('ingatkan')) {
      return AIProviderResponse(
        reply: 'Baik, saya siapkan pengingat belajar pukul 19:00 ya.',
        pendingAction: PendingAIAction(
          type: 'create_reminder',
          payload: {
            'type': 'create_reminder',
            'title': 'Belajar Malam',
            'scheduledAt': DateTime.now()
                .add(const Duration(hours: 2))
                .toIso8601String(),
            'category': 'Education',
            'priority': 'high',
            'repeatType': 'never',
          },
        ),
      );
    }

    return AIProviderResponse(
      reply:
          'Tugas aktif Anda: ${context.tasksSummary.isEmpty ? "kosong" : context.tasksSummary}',
    );
  }
}

class FakeChatRepository implements ChatRepository {
  final Map<String, List<ChatConversation>> _convsByUser = {};
  final Map<String, List<ChatMessage>> _msgsByConv = {};
  final _convCtrl = StreamController<void>.broadcast();
  final _msgCtrl = StreamController<void>.broadcast();
  int _seq = 1;

  List<ChatConversation> _convs(String uid) => _convsByUser[uid] ?? const [];

  @override
  Stream<List<ChatConversation>> watchConversations(String userId) async* {
    yield List.unmodifiable(_convs(userId));
    yield* _convCtrl.stream.map((_) => List.unmodifiable(_convs(userId)));
  }

  @override
  Stream<List<ChatMessage>> watchMessages(
    String userId,
    String conversationId,
  ) async* {
    final owns = _convs(userId).any((c) => c.conversationId == conversationId);
    yield owns
        ? List.unmodifiable(_msgsByConv[conversationId] ?? const [])
        : [];
    yield* _msgCtrl.stream.map((_) {
      final stillOwns = _convs(
        userId,
      ).any((c) => c.conversationId == conversationId);
      return stillOwns
          ? List.unmodifiable(_msgsByConv[conversationId] ?? const [])
          : <ChatMessage>[];
    });
  }

  @override
  Future<ChatConversation> createConversation(
    String userId, {
    String title = 'Percakapan Baru',
  }) async {
    final conv = ChatConversation(
      conversationId: 'conv_${_seq++}',
      title: title,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _convsByUser.putIfAbsent(userId, () => []).insert(0, conv);
    _convCtrl.add(null);
    return conv;
  }

  @override
  Future<void> renameConversation(
    String userId,
    String conversationId,
    String newTitle,
  ) async {
    final list = _convsByUser[userId];
    if (list == null) return;
    final idx = list.indexWhere((c) => c.conversationId == conversationId);
    if (idx != -1) {
      list[idx] = list[idx].copyWith(title: newTitle);
      _convCtrl.add(null);
    }
  }

  @override
  Future<void> deleteConversation(String userId, String conversationId) async {
    _convsByUser[userId]?.removeWhere(
      (c) => c.conversationId == conversationId,
    );
    _msgsByConv.remove(conversationId);
    _convCtrl.add(null);
    _msgCtrl.add(null);
  }

  @override
  Future<void> saveMessage(
    String userId,
    String conversationId,
    ChatMessage message, {
    String? lastMessagePreview,
  }) async {
    final list = _msgsByConv.putIfAbsent(conversationId, () => []);
    final idx = list.indexWhere((m) => m.messageId == message.messageId);
    if (idx != -1) {
      list[idx] = message;
    } else {
      list.add(message);
    }
    _msgCtrl.add(null);
    _convCtrl.add(null);
  }
}

class FakeVoiceService implements VoiceService {
  bool micPermissionGranted = true;
  bool _listening = false;
  String? lastSpokenText;
  bool paused = false;
  bool stoppedSpeaking = false;

  @override
  bool get isListening => _listening;

  @override
  Future<bool> initializeStt({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    return micPermissionGranted;
  }

  @override
  Future<void> startListening({
    required String localeId,
    required void Function(String text, bool isFinal) onResult,
  }) async {
    _listening = true;
    onResult('Apa tugas saya', false);
    onResult('Apa saja tugas saya yang belum selesai?', true);
    _listening = false;
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
  }

  @override
  Future<void> cancelListening() async {
    _listening = false;
  }

  @override
  Future<void> speak(
    String text, {
    required String language,
    required double speechRate,
    VoidCallback? onStart,
    VoidCallback? onComplete,
    VoidCallback? onPause,
    void Function(String error)? onError,
  }) async {
    lastSpokenText = text;
    onStart?.call();
  }

  @override
  Future<void> pauseSpeaking() async {
    paused = true;
  }

  @override
  Future<void> stopSpeaking() async {
    stoppedSpeaking = true;
  }
}

class _FakeReminderRepo implements ReminderRepository {
  final List<ReminderEntity> items = [];
  final _ctrl = StreamController<List<ReminderEntity>>.broadcast();

  @override
  Stream<List<ReminderEntity>> watchReminders(String userId) async* {
    yield items.where((r) => r.userId == userId).toList();
    yield* _ctrl.stream.map(
      (all) => all.where((r) => r.userId == userId).toList(),
    );
  }

  @override
  Future<List<ReminderEntity>> getReminders(String userId) async => items;

  @override
  Future<ReminderEntity?> getReminderById(
    String userId,
    String reminderId,
  ) async => null;

  @override
  Future<ReminderEntity> createReminder(ReminderEntity reminder) async {
    final created = reminder.copyWith(id: 'rem_${items.length + 1}');
    items.add(created);
    _ctrl.add(List.unmodifiable(items));
    return created;
  }

  @override
  Future<void> updateReminder(ReminderEntity reminder) async {}

  @override
  Future<void> deleteReminder(String userId, String reminderId) async {}
}

class _FakeTaskRepo implements TaskRepository {
  final _tasks = [
    TaskEntity(
      id: 't1',
      userId: 'user_a',
      title: 'Selesaikan Laporan Sprint',
      priority: TaskPriority.high,
      status: TaskStatus.todo,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ),
  ];

  @override
  Stream<List<TaskEntity>> watchTasks(String userId) =>
      Stream.value(_tasks.where((t) => t.userId == userId).toList());

  @override
  Future<List<TaskEntity>> getTasks(String userId) async => _tasks;

  @override
  Future<TaskEntity?> getTaskById(String userId, String taskId) async => null;

  @override
  Future<TaskEntity> createTask(TaskEntity task) async => task;

  @override
  Future<void> updateTask(TaskEntity task) async {}

  @override
  Future<void> deleteTask(String userId, String taskId) async {}
}

class _FakeEventRepo implements EventRepository {
  @override
  Stream<List<EventEntity>> watchEvents(String userId) =>
      Stream.value(const []);

  @override
  Future<List<EventEntity>> getEvents(String userId) async => const [];

  @override
  Future<EventEntity?> getEventById(String userId, String eventId) async =>
      null;

  @override
  Future<EventEntity> createEvent(EventEntity event) async => event;

  @override
  Future<void> updateEvent(EventEntity event) async {}

  @override
  Future<void> deleteEvent(String userId, String eventId) async {}
}

class _NoOpNotif implements NotificationService {
  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> cancelReminder(int notificationId) async {}

  @override
  Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleReminder(ReminderEntity reminder) async {}
}

void main() {
  late _FakeAuthRepo fakeAuth;
  late FakeAIProvider fakeAI;
  late FakeChatRepository fakeChat;
  late FakeVoiceService fakeVoice;
  late _FakeReminderRepo fakeReminders;

  setUp(() {
    fakeAuth = _FakeAuthRepo();
    fakeAI = FakeAIProvider();
    fakeChat = FakeChatRepository();
    fakeVoice = FakeVoiceService();
    fakeReminders = _FakeReminderRepo();
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(fakeAuth),
        aiProviderProvider.overrideWithValue(fakeAI),
        chatRepositoryProvider.overrideWithValue(fakeChat),
        voiceServiceProvider.overrideWithValue(fakeVoice),
        reminderRepositoryProvider.overrideWithValue(fakeReminders),
        taskRepositoryProvider.overrideWithValue(_FakeTaskRepo()),
        eventRepositoryProvider.overrideWithValue(_FakeEventRepo()),
        notificationServiceProvider.overrideWithValue(_NoOpNotif()),
      ],
      child: const LifePilotApp(),
    );
  }

  Future<void> signInAndOpenAssistant(WidgetTester tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle(const Duration(seconds: 4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'pilot@lifepilot.ai');
    await tester.enterText(fields.at(1), 'ValidPass123');
    await tester.tap(find.text(AppStrings.signIn));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.assistant));
    await tester.pumpAndSettle();
  }

  test('BackendAIProvider bounds conversation history length', () {
    final provider = BackendAIProvider(maxHistoryMessages: 3);
    final history = List.generate(
      6,
      (i) => ChatMessage(
        messageId: 'm$i',
        role: i.isEven ? ChatRole.user : ChatRole.assistant,
        content: 'Message $i',
        createdAt: DateTime.now(),
      ),
    );
    final bounded = provider.buildBoundedHistory(history);
    expect(bounded.length, 3);
    expect(bounded.first['content'], 'Message 3');
  });

  test('ChatRepository isolates conversations between users', () async {
    final convA = await fakeChat.createConversation('user_a', title: 'Chat A');
    await fakeChat.createConversation('user_b', title: 'Chat B');

    final msgsB = await fakeChat
        .watchMessages('user_b', convA.conversationId)
        .first;
    expect(msgsB, isEmpty);
  });

  testWidgets('AI Chat sends message with user Task context and handles TTS', (
    tester,
  ) async {
    await signInAndOpenAssistant(tester);

    expect(find.text('Halo! Saya LifePilot AI'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'Apa saja tugas saya yang belum selesai?',
    );
    await tester.tap(find.byTooltip('Kirim'));
    await tester.pumpAndSettle();

    expect(
      fakeAI.lastReceivedContext?.tasksSummary,
      contains('Selesaikan Laporan Sprint'),
    );
    expect(find.textContaining('Selesaikan Laporan Sprint'), findsWidgets);

    // Trigger Text-to-Speech via speaker button
    await tester.tap(find.byIcon(Icons.volume_up_outlined).first);
    await tester.pumpAndSettle();
    expect(fakeVoice.lastSpokenText, contains('Selesaikan Laporan Sprint'));
  });

  testWidgets(
    'AI Reminder proposal requires explicit confirmation before creating reminder',
    (tester) async {
      await signInAndOpenAssistant(tester);

      await tester.enterText(
        find.byType(TextField),
        'Ingatkan saya belajar pukul 7 malam.',
      );
      await tester.tap(find.byTooltip('Kirim'));
      await tester.pumpAndSettle();

      // Reminder must NOT exist before confirmation
      expect(fakeReminders.items, isEmpty);
      expect(find.text('Konfirmasi: Buat Pengingat'), findsOneWidget);

      await tester.tap(find.text('Setujui & Simpan'));
      await tester.pumpAndSettle();

      expect(fakeReminders.items.length, 1);
      expect(fakeReminders.items.first.title, 'Belajar Malam');
      expect(find.text('Disetujui & berhasil disimpan'), findsOneWidget);
    },
  );

  testWidgets('Voice STT & network error handling work cleanly', (
    tester,
  ) async {
    await signInAndOpenAssistant(tester);

    // Test STT happy path
    await tester.tap(find.byTooltip('Bicara ke LifePilot'));
    await tester.pumpAndSettle();
    expect(
      find.text('Apa saja tugas saya yang belum selesai?'),
      findsOneWidget,
    );

    // Test network error + retry
    fakeAI.shouldThrowNetworkError = true;
    await tester.enterText(find.byType(TextField), 'Tes koneksi');
    await tester.tap(find.byTooltip('Kirim'));
    await tester.pumpAndSettle();

    expect(find.text('Koneksi terputus.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);

    // Test mic permission denied
    fakeVoice.micPermissionGranted = false;
    await tester.tap(find.byTooltip('Bicara ke LifePilot'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Izin mikrofon tidak diberikan'),
      findsOneWidget,
    );
  });
}
