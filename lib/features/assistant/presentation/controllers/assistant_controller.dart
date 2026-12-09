import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/preferences/preferences_provider.dart';
import '../../../../core/services/voice_service.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../calendar/domain/entities/event_entity.dart';
import '../../../calendar/presentation/controllers/calendar_controller.dart';
import '../../../reminders/domain/entities/reminder_entity.dart';
import '../../../reminders/presentation/controllers/reminder_controller.dart';
import '../../../tasks/domain/entities/task_entity.dart';
import '../../../tasks/presentation/controllers/task_controller.dart';
import '../../data/repositories/firestore_chat_repository.dart';
import '../../data/services/backend_ai_provider.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_provider.dart';
import '../../domain/repositories/chat_repository.dart';

/// Global providers (overridable in tests).
final aiProviderProvider = Provider<AIProvider>((ref) => BackendAIProvider());

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => FirestoreChatRepository(),
);

final voiceServiceProvider = Provider<VoiceService>(
  (ref) => DeviceVoiceService(),
);

/// Real-time AI Assistant status shown in the UI header.
enum AssistantStatus {
  ready('Ready'),
  thinking('Thinking...'),
  listening('Listening...'),
  speaking('Speaking...'),
  error('Error');

  const AssistantStatus(this.label);
  final String label;
}

/// Real-time list of conversations for the signed-in user.
final conversationsStreamProvider = StreamProvider<List<ChatConversation>>((
  ref,
) {
  final userId = ref.watch(authControllerProvider).user?.id;
  if (userId == null || userId.isEmpty) return Stream.value(const []);
  return ref.watch(chatRepositoryProvider).watchConversations(userId);
});

/// Currently selected conversation ID (null = new chat / empty state).
final activeConversationIdProvider = StateProvider<String?>((ref) => null);

/// Real-time messages for [activeConversationIdProvider].
final activeMessagesStreamProvider = StreamProvider<List<ChatMessage>>((ref) {
  final userId = ref.watch(authControllerProvider).user?.id;
  final conversationId = ref.watch(activeConversationIdProvider);
  if (userId == null ||
      userId.isEmpty ||
      conversationId == null ||
      conversationId.isEmpty) {
    return Stream.value(const []);
  }
  return ref
      .watch(chatRepositoryProvider)
      .watchMessages(userId, conversationId);
});

class AssistantState {
  const AssistantState({
    this.status = AssistantStatus.ready,
    this.errorMessage,
    this.liveTranscript = '',
    this.speakingMessageId,
    this.isSpeakingPaused = false,
  });

  final AssistantStatus status;
  final String? errorMessage;
  final String liveTranscript;
  final String? speakingMessageId;
  final bool isSpeakingPaused;

  bool get isThinking => status == AssistantStatus.thinking;
  bool get isListening => status == AssistantStatus.listening;
  bool get isSpeaking => status == AssistantStatus.speaking;

  AssistantState copyWith({
    AssistantStatus? status,
    String? errorMessage,
    bool clearError = false,
    String? liveTranscript,
    String? speakingMessageId,
    bool clearSpeakingMessageId = false,
    bool? isSpeakingPaused,
  }) {
    return AssistantState(
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      liveTranscript: liveTranscript ?? this.liveTranscript,
      speakingMessageId: clearSpeakingMessageId
          ? null
          : (speakingMessageId ?? this.speakingMessageId),
      isSpeakingPaused: isSpeakingPaused ?? this.isSpeakingPaused,
    );
  }
}

class AssistantController extends StateNotifier<AssistantState> {
  AssistantController(this._ref) : super(const AssistantState());

  final Ref _ref;
  int _generationToken = 0;

  String? get _userId => _ref.read(authControllerProvider).user?.id;

  void clearError() {
    if (state.errorMessage != null || state.status == AssistantStatus.error) {
      state = state.copyWith(status: AssistantStatus.ready, clearError: true);
    }
  }

  /// Builds a concise read-only snapshot of user's tasks, events, and reminders.
  AIUserContext _buildUserContext() {
    final user = _ref.read(authControllerProvider).user;
    final prefs = _ref.read(preferencesProvider);
    final tasks = _ref.read(tasksStreamProvider).valueOrNull ?? const [];
    final events = _ref.read(eventsStreamProvider).valueOrNull ?? const [];
    final reminders =
        _ref.read(remindersStreamProvider).valueOrNull ?? const [];

    final activeTasks = tasks
        .where((t) => !t.isCompleted)
        .take(10)
        .map((t) {
          final due = t.dueDate != null
              ? ' due ${t.dueDate!.toIso8601String().split('T').first}${t.dueTime != null ? ' ${t.dueTime}' : ''}'
              : '';
          return '- [${t.priority.label}] ${t.title} (${t.status.label}$due)';
        })
        .join('\n');

    final now = DateTime.now();
    final upcomingEvents = events
        .where((e) => e.endAt.isAfter(now.subtract(const Duration(hours: 12))))
        .take(10)
        .map((e) {
          final start = e.startAt.toLocal().toIso8601String().substring(0, 16);
          final loc = e.location != null ? ' @ ${e.location}' : '';
          return '- ${e.title} ($start$loc)';
        })
        .join('\n');

    final activeReminders = reminders
        .where((r) => r.isActive && !r.isCompleted)
        .take(10)
        .map((r) {
          final when = r.scheduledAt.toLocal().toIso8601String().substring(
            0,
            16,
          );
          return '- ${r.title} ($when, ${r.repeatType.label})';
        })
        .join('\n');

    return AIUserContext(
      userName: user?.displayName ?? 'User',
      language: prefs.language.code,
      tasksSummary: activeTasks,
      eventsSummary: upcomingEvents,
      remindersSummary: activeReminders,
      currentDateTime: now.toIso8601String(),
    );
  }

  Future<String?> createNewConversation({
    String title = 'Percakapan Baru',
  }) async {
    final uid = _userId;
    if (uid == null || uid.isEmpty) return null;
    final conv = await _ref
        .read(chatRepositoryProvider)
        .createConversation(uid, title: title);
    _ref.read(activeConversationIdProvider.notifier).state =
        conv.conversationId;
    clearError();
    return conv.conversationId;
  }

  void selectConversation(String? conversationId) {
    _ref.read(activeConversationIdProvider.notifier).state = conversationId;
    clearError();
  }

  Future<void> renameConversation(
    String conversationId,
    String newTitle,
  ) async {
    final uid = _userId;
    if (uid == null || newTitle.trim().isEmpty) return;
    await _ref
        .read(chatRepositoryProvider)
        .renameConversation(uid, conversationId, newTitle);
  }

  Future<void> deleteConversation(String conversationId) async {
    final uid = _userId;
    if (uid == null) return;
    await _ref
        .read(chatRepositoryProvider)
        .deleteConversation(uid, conversationId);
    if (_ref.read(activeConversationIdProvider) == conversationId) {
      _ref.read(activeConversationIdProvider.notifier).state = null;
    }
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    final uid = _userId;
    if (text.isEmpty || uid == null || uid.isEmpty) return;

    final chatRepo = _ref.read(chatRepositoryProvider);
    var convId = _ref.read(activeConversationIdProvider);

    // Create conversation automatically on first message
    if (convId == null || convId.isEmpty) {
      final autoTitle = text.length > 42 ? '${text.substring(0, 42)}...' : text;
      final conv = await chatRepo.createConversation(uid, title: autoTitle);
      convId = conv.conversationId;
      _ref.read(activeConversationIdProvider.notifier).state = convId;
    }

    final existingMessages =
        _ref.read(activeMessagesStreamProvider).valueOrNull ?? const [];

    final userMsg = ChatMessage(
      messageId: 'u_${DateTime.now().microsecondsSinceEpoch}',
      role: ChatRole.user,
      content: text,
      status: ChatMessageStatus.sent,
      createdAt: DateTime.now(),
    );

    await chatRepo.saveMessage(uid, convId, userMsg);

    await _generateAndSaveAssistantReply(
      uid: uid,
      convId: convId,
      history: [...existingMessages, userMsg],
    );
  }

  Future<void> _generateAndSaveAssistantReply({
    required String uid,
    required String convId,
    required List<ChatMessage> history,
  }) async {
    final token = ++_generationToken;
    state = state.copyWith(status: AssistantStatus.thinking, clearError: true);

    try {
      final response = await _ref
          .read(aiProviderProvider)
          .generateReply(history: history, context: _buildUserContext());

      // If user pressed Stop Generation while awaiting response
      if (token != _generationToken) {
        return;
      }

      final aiMsg = ChatMessage(
        messageId: 'a_${DateTime.now().microsecondsSinceEpoch}',
        role: ChatRole.assistant,
        content: response.reply,
        status: ChatMessageStatus.sent,
        pendingAction: response.pendingAction,
        createdAt: DateTime.now(),
      );

      await _ref.read(chatRepositoryProvider).saveMessage(uid, convId, aiMsg);
      state = state.copyWith(status: AssistantStatus.ready, clearError: true);

      final prefs = _ref.read(preferencesProvider);
      if (prefs.voiceAssistantEnabled &&
          prefs.autoReadResponse &&
          response.reply.isNotEmpty) {
        await speakMessage(aiMsg.messageId, response.reply);
      }
    } on AIProviderException catch (e) {
      if (token != _generationToken) return;
      state = state.copyWith(
        status: AssistantStatus.error,
        errorMessage: e.message,
      );
    } catch (e) {
      if (token != _generationToken) return;
      state = state.copyWith(
        status: AssistantStatus.error,
        errorMessage: 'Gagal mendapatkan jawaban AI: ${e.toString()}',
      );
    }
  }

  Future<void> stopGeneration() async {
    if (!state.isThinking) return;
    _generationToken++;
    state = state.copyWith(status: AssistantStatus.ready);
  }

  Future<void> regenerateLastResponse() async {
    final uid = _userId;
    final convId = _ref.read(activeConversationIdProvider);
    if (uid == null || convId == null) return;

    final messages =
        _ref.read(activeMessagesStreamProvider).valueOrNull ?? const [];
    if (messages.isEmpty) return;

    // Find up to the last user message
    final lastUserIdx = messages.lastIndexWhere((m) => m.isUser);
    if (lastUserIdx == -1) return;

    final historyUpToUser = messages.sublist(0, lastUserIdx + 1);
    await _generateAndSaveAssistantReply(
      uid: uid,
      convId: convId,
      history: historyUpToUser,
    );
  }

  /// Executes a user-approved [PendingAIAction] via existing app controllers
  /// (never silently mutates data without explicit confirmation).
  Future<bool> confirmPendingAction(ChatMessage message) async {
    final action = message.pendingAction;
    final uid = _userId;
    final convId = _ref.read(activeConversationIdProvider);
    if (action == null || uid == null || convId == null) return false;

    final payload = action.payload;
    bool ok = false;

    if (action.type == 'create_reminder') {
      final scheduled =
          DateTime.tryParse((payload['scheduledAt'] as String?) ?? '') ??
          DateTime.now().add(const Duration(hours: 1));
      final created = await _ref
          .read(reminderControllerProvider.notifier)
          .createReminder(
            title: (payload['title'] as String?) ?? 'Pengingat LifePilot',
            description: payload['description'] as String?,
            scheduledAt: scheduled,
            category: ReminderCategories.all.contains(payload['category'])
                ? payload['category'] as String
                : 'Personal',
            priority: ReminderPriority.fromValue(
              payload['priority'] as String?,
            ),
            repeatType: ReminderRepeatType.fromValue(
              payload['repeatType'] as String?,
            ),
          );
      ok = created != null;
    } else if (action.type == 'create_task') {
      final dueDate = DateTime.tryParse((payload['dueDate'] as String?) ?? '');
      final created = await _ref
          .read(taskControllerProvider.notifier)
          .createTask(
            title: (payload['title'] as String?) ?? 'Tugas Baru',
            description: payload['description'] as String?,
            category: TaskCategories.all.contains(payload['category'])
                ? payload['category'] as String
                : 'Personal',
            priority: TaskPriority.fromValue(payload['priority'] as String?),
            status: TaskStatus.todo,
            dueDate: dueDate,
            dueTime: payload['dueTime'] as String?,
          );
      ok = created != null;
    } else if (action.type == 'create_event') {
      final start =
          DateTime.tryParse((payload['startAt'] as String?) ?? '') ??
          DateTime.now().add(const Duration(hours: 1));
      final end =
          DateTime.tryParse((payload['endAt'] as String?) ?? '') ??
          start.add(const Duration(hours: 1));
      final created = await _ref
          .read(calendarControllerProvider.notifier)
          .createEvent(
            title: (payload['title'] as String?) ?? 'Agenda Baru',
            description: payload['description'] as String?,
            category: EventCategories.all.contains(payload['category'])
                ? payload['category'] as String
                : 'Personal',
            startAt: start,
            endAt: end.isBefore(start)
                ? start.add(const Duration(hours: 1))
                : end,
            location: payload['location'] as String?,
          );
      ok = created != null;
    }

    if (ok) {
      final updatedMsg = message.copyWith(
        pendingAction: action.copyWith(isExecuted: true),
      );
      await _ref
          .read(chatRepositoryProvider)
          .saveMessage(uid, convId, updatedMsg);
    }

    return ok;
  }

  Future<void> dismissPendingAction(ChatMessage message) async {
    final action = message.pendingAction;
    final uid = _userId;
    final convId = _ref.read(activeConversationIdProvider);
    if (action == null || uid == null || convId == null) return;

    final updatedMsg = message.copyWith(
      pendingAction: action.copyWith(isDismissed: true),
    );
    await _ref
        .read(chatRepositoryProvider)
        .saveMessage(uid, convId, updatedMsg);
  }

  // ──────────────── Voice Assistant (STT & TTS) ────────────────

  Future<void> startVoiceInput({
    required void Function(String finalText) onFinalTranscript,
  }) async {
    final prefs = _ref.read(preferencesProvider);
    if (!prefs.voiceAssistantEnabled) {
      state = state.copyWith(
        status: AssistantStatus.error,
        errorMessage:
            'Voice Assistant dinonaktifkan. Aktifkan di Pengaturan Akun.',
      );
      return;
    }

    await stopSpeaking();
    final voice = _ref.read(voiceServiceProvider);

    final available = await voice.initializeStt(
      onStatus: (sttStatus) {
        if (sttStatus == 'done' || sttStatus == 'notListening') {
          if (state.isListening) {
            state = state.copyWith(status: AssistantStatus.ready);
          }
        }
      },
      onError: (err) {
        state = state.copyWith(
          status: AssistantStatus.error,
          errorMessage: 'Pengenalan suara gagal: $err',
        );
      },
    );

    if (!available) {
      state = state.copyWith(
        status: AssistantStatus.error,
        errorMessage:
            'Izin mikrofon tidak diberikan atau pengenalan suara tidak tersedia.',
      );
      return;
    }

    state = state.copyWith(
      status: AssistantStatus.listening,
      liveTranscript: '',
      clearError: true,
    );

    try {
      await voice.startListening(
        localeId: prefs.speechLocale.code,
        onResult: (text, isFinal) {
          state = state.copyWith(liveTranscript: text);
          if (isFinal && text.trim().isNotEmpty) {
            state = state.copyWith(status: AssistantStatus.ready);
            onFinalTranscript(text.trim());
          }
        },
      );
    } catch (e) {
      state = state.copyWith(
        status: AssistantStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> stopVoiceInput({
    void Function(String transcript)? onTranscriptReady,
  }) async {
    final voice = _ref.read(voiceServiceProvider);
    await voice.stopListening();
    final captured = state.liveTranscript.trim();
    state = state.copyWith(status: AssistantStatus.ready, liveTranscript: '');
    if (captured.isNotEmpty) {
      onTranscriptReady?.call(captured);
    }
  }

  Future<void> speakMessage(String messageId, String content) async {
    final prefs = _ref.read(preferencesProvider);
    if (!prefs.voiceAssistantEnabled || content.trim().isEmpty) return;

    final voice = _ref.read(voiceServiceProvider);
    await voice.speak(
      content,
      language: prefs.speechLocale.code,
      speechRate: prefs.speechSpeed,
      onStart: () {
        state = state.copyWith(
          status: AssistantStatus.speaking,
          speakingMessageId: messageId,
          isSpeakingPaused: false,
        );
      },
      onPause: () {
        state = state.copyWith(isSpeakingPaused: true);
      },
      onComplete: () {
        if (state.speakingMessageId == messageId) {
          state = state.copyWith(
            status: AssistantStatus.ready,
            clearSpeakingMessageId: true,
            isSpeakingPaused: false,
          );
        }
      },
      onError: (err) {
        debugPrint('TTS error: $err');
        state = state.copyWith(
          status: AssistantStatus.error,
          errorMessage: err,
          clearSpeakingMessageId: true,
          isSpeakingPaused: false,
        );
      },
    );
  }

  Future<void> pauseSpeaking() async {
    await _ref.read(voiceServiceProvider).pauseSpeaking();
    state = state.copyWith(isSpeakingPaused: true);
  }

  Future<void> stopSpeaking() async {
    await _ref.read(voiceServiceProvider).stopSpeaking();
    state = state.copyWith(
      status: state.isSpeaking ? AssistantStatus.ready : state.status,
      clearSpeakingMessageId: true,
      isSpeakingPaused: false,
    );
  }
}

final assistantControllerProvider =
    StateNotifierProvider<AssistantController, AssistantState>(
      (ref) => AssistantController(ref),
    );
