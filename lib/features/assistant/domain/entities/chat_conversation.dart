import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents an AI chat conversation thread stored under `users/{uid}/conversations/{id}`.
class ChatConversation {
  const ChatConversation({
    required this.conversationId,
    required this.title,
    this.lastMessage,
    required this.createdAt,
    required this.updatedAt,
  });

  final String conversationId;
  final String title;
  final String? lastMessage;
  final DateTime createdAt;
  final DateTime updatedAt;

  ChatConversation copyWith({
    String? conversationId,
    String? title,
    String? lastMessage,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChatConversation(
      conversationId: conversationId ?? this.conversationId,
      title: title ?? this.title,
      lastMessage: lastMessage ?? this.lastMessage,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'conversationId': conversationId,
      'title': title,
      'lastMessage': lastMessage,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory ChatConversation.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
  }) {
    DateTime parseDate(dynamic value, DateTime fallback) {
      if (value is Timestamp) return value.toDate().toLocal();
      if (value is DateTime) return value.toLocal();
      if (value is String && value.isNotEmpty) {
        return DateTime.tryParse(value)?.toLocal() ?? fallback;
      }
      return fallback;
    }

    final now = DateTime.now();
    return ChatConversation(
      conversationId: (map['conversationId'] as String?) ?? fallbackId ?? '',
      title: (map['title'] as String?) ?? 'Percakapan Baru',
      lastMessage: map['lastMessage'] as String?,
      createdAt: parseDate(map['createdAt'], now),
      updatedAt: parseDate(map['updatedAt'], now),
    );
  }
}
