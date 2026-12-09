import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/ai_provider.dart';

/// Configurable HTTP AI Provider calling the LifePilot AI Node.js backend.
///
/// No secret AI API keys are stored in Flutter; the backend manages provider
/// selection (`AI_PROVIDER=gemini|openai`) and keys via environment variables.
class BackendAIProvider implements AIProvider {
  BackendAIProvider({
    http.Client? client,
    this.baseUrl = const String.fromEnvironment(
      'AI_BACKEND_URL',
      defaultValue: 'http://10.0.2.2:8080',
    ),
    this.maxHistoryMessages = 12,
    this.maxContextChars = 6000,
    this.timeout = const Duration(seconds: 28),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final int maxHistoryMessages;
  final int maxContextChars;
  final Duration timeout;

  /// Bounds conversation history by message count and character budget
  /// so API token usage stays predictable.
  List<Map<String, String>> buildBoundedHistory(List<ChatMessage> history) {
    final valid = history
        .where(
          (m) =>
              m.content.trim().isNotEmpty &&
              m.status != ChatMessageStatus.error,
        )
        .toList();

    final recent = valid.length > maxHistoryMessages
        ? valid.sublist(valid.length - maxHistoryMessages)
        : valid;

    final selected = <Map<String, String>>[];
    int totalChars = 0;

    for (final msg in recent.reversed) {
      if (totalChars + msg.content.length > maxContextChars &&
          selected.isNotEmpty) {
        break;
      }
      totalChars += msg.content.length;
      selected.add({'role': msg.role.value, 'content': msg.content});
    }

    return selected.reversed.toList();
  }

  @override
  Future<AIProviderResponse> generateReply({
    required List<ChatMessage> history,
    required AIUserContext context,
  }) async {
    final normalizedBase = baseUrl.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$normalizedBase/api/chat');
    final bounded = buildBoundedHistory(history);

    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'messages': bounded,
              'userContext': context.toMap(),
            }),
          )
          .timeout(timeout);

      final decoded = jsonDecode(response.body);
      final data = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};

      if (response.statusCode == 200) {
        final rawAction = data['pendingAction'];
        return AIProviderResponse(
          reply: (data['reply'] as String?) ?? '',
          pendingAction: rawAction is Map
              ? PendingAIAction.fromMap(Map<String, dynamic>.from(rawAction))
              : null,
          providerName: data['provider'] as String?,
          modelName: data['model'] as String?,
        );
      }

      if (response.statusCode == 429) {
        throw const AIProviderException(
          'Batas penggunaan API tercapai. Silakan tunggu beberapa saat.',
          code: 'RATE_LIMIT',
        );
      }

      if (response.statusCode == 503) {
        throw AIProviderException(
          (data['error'] as String?) ??
              'Layanan AI belum dikonfigurasi pada backend.',
          code: 'AI_NOT_CONFIGURED',
        );
      }

      throw AIProviderException(
        (data['error'] as String?) ??
            'Server AI mengembalikan error (${response.statusCode}).',
        code: (data['code'] as String?) ?? 'SERVER_ERROR',
      );
    } on TimeoutException {
      throw const AIProviderException(
        'Koneksi ke AI timeout. Periksa jaringan atau server backend Anda.',
        code: 'TIMEOUT',
      );
    } on AIProviderException {
      rethrow;
    } on http.ClientException {
      throw const AIProviderException(
        'Tidak dapat terhubung ke server AI. Pastikan backend berjalan dan perangkat terhubung ke jaringan.',
        code: 'NETWORK_ERROR',
      );
    } catch (e) {
      throw AIProviderException(
        'Gagal memproses respons AI: ${e.toString()}',
        code: 'UNKNOWN_ERROR',
      );
    }
  }
}
