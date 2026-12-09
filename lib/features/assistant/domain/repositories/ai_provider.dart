import '../entities/chat_message.dart';

/// Read-only user context passed to the AI provider so LifePilot can answer
/// questions about tasks, calendar events, and reminders safely.
class AIUserContext {
  const AIUserContext({
    required this.userName,
    required this.language,
    required this.tasksSummary,
    required this.eventsSummary,
    required this.remindersSummary,
    required this.currentDateTime,
  });

  final String userName;
  final String language;
  final String tasksSummary;
  final String eventsSummary;
  final String remindersSummary;
  final String currentDateTime;

  Map<String, dynamic> toMap() => {
    'userName': userName,
    'language': language,
    'tasksSummary': tasksSummary,
    'eventsSummary': eventsSummary,
    'remindersSummary': remindersSummary,
    'currentDateTime': currentDateTime,
  };
}

class AIProviderResponse {
  const AIProviderResponse({
    required this.reply,
    this.pendingAction,
    this.providerName,
    this.modelName,
  });

  final String reply;
  final PendingAIAction? pendingAction;
  final String? providerName;
  final String? modelName;
}

class AIProviderException implements Exception {
  const AIProviderException(this.message, {this.code = 'AI_ERROR'});

  final String message;
  final String code;

  @override
  String toString() => message;
}

/// Pluggable AI provider interface so Gemini/OpenAI/custom backends can be
/// swapped without modifying UI or state management.
abstract class AIProvider {
  Future<AIProviderResponse> generateReply({
    required List<ChatMessage> history,
    required AIUserContext context,
  });
}
