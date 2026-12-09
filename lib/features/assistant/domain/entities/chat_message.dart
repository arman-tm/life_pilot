import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatRole {
  user('user'),
  assistant('assistant'),
  system('system');

  const ChatRole(this.value);
  final String value;

  static ChatRole fromValue(String? value) {
    return ChatRole.values.firstWhere(
      (r) => r.value == value,
      orElse: () => ChatRole.user,
    );
  }
}

enum ChatMessageStatus {
  sending('sending'),
  sent('sent'),
  error('error'),
  stopped('stopped');

  const ChatMessageStatus(this.value);
  final String value;

  static ChatMessageStatus fromValue(String? value) {
    return ChatMessageStatus.values.firstWhere(
      (s) => s.value == value,
      orElse: () => ChatMessageStatus.sent,
    );
  }
}

/// Represents a structured, user-confirmable action proposed by the AI
/// (e.g., creating a reminder, task, or calendar event).
class PendingAIAction {
  const PendingAIAction({
    required this.type,
    required this.payload,
    this.isExecuted = false,
    this.isDismissed = false,
  });

  final String type;
  final Map<String, dynamic> payload;
  final bool isExecuted;
  final bool isDismissed;

  String get title => (payload['title'] as String?) ?? 'Tindakan LifePilot';

  String get label => switch (type) {
    'create_reminder' => 'Buat Pengingat',
    'create_task' => 'Buat Tugas',
    'create_event' => 'Buat Agenda Kalender',
    _ => 'Konfirmasi Tindakan',
  };

  PendingAIAction copyWith({bool? isExecuted, bool? isDismissed}) {
    return PendingAIAction(
      type: type,
      payload: payload,
      isExecuted: isExecuted ?? this.isExecuted,
      isDismissed: isDismissed ?? this.isDismissed,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      ...payload,
      'isExecuted': isExecuted,
      'isDismissed': isDismissed,
    };
  }

  factory PendingAIAction.fromMap(Map<String, dynamic> map) {
    return PendingAIAction(
      type: (map['type'] as String?) ?? 'unknown',
      payload: Map<String, dynamic>.from(map),
      isExecuted: (map['isExecuted'] as bool?) ?? false,
      isDismissed: (map['isDismissed'] as bool?) ?? false,
    );
  }
}

/// Single chat message stored under `users/{uid}/conversations/{cid}/messages/{mid}`.
class ChatMessage {
  const ChatMessage({
    required this.messageId,
    required this.role,
    required this.content,
    this.status = ChatMessageStatus.sent,
    this.pendingAction,
    required this.createdAt,
  });

  final String messageId;
  final ChatRole role;
  final String content;
  final ChatMessageStatus status;
  final PendingAIAction? pendingAction;
  final DateTime createdAt;

  bool get isUser => role == ChatRole.user;
  bool get isAssistant => role == ChatRole.assistant;

  ChatMessage copyWith({
    String? messageId,
    ChatRole? role,
    String? content,
    ChatMessageStatus? status,
    PendingAIAction? pendingAction,
    bool clearPendingAction = false,
    DateTime? createdAt,
  }) {
    return ChatMessage(
      messageId: messageId ?? this.messageId,
      role: role ?? this.role,
      content: content ?? this.content,
      status: status ?? this.status,
      pendingAction: clearPendingAction
          ? null
          : (pendingAction ?? this.pendingAction),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'messageId': messageId,
      'role': role.value,
      'content': content,
      'status': status.value,
      'pendingAction': pendingAction?.toMap(),
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map, {String? fallbackId}) {
    DateTime parseDate(dynamic value, DateTime fallback) {
      if (value is Timestamp) return value.toDate().toLocal();
      if (value is DateTime) return value.toLocal();
      if (value is String && value.isNotEmpty) {
        return DateTime.tryParse(value)?.toLocal() ?? fallback;
      }
      return fallback;
    }

    final rawAction = map['pendingAction'];
    return ChatMessage(
      messageId: (map['messageId'] as String?) ?? fallbackId ?? '',
      role: ChatRole.fromValue(map['role'] as String?),
      content: (map['content'] as String?) ?? '',
      status: ChatMessageStatus.fromValue(map['status'] as String?),
      pendingAction: rawAction is Map
          ? PendingAIAction.fromMap(Map<String, dynamic>.from(rawAction))
          : null,
      createdAt: parseDate(map['createdAt'], DateTime.now()),
    );
  }
}
