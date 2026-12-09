import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../app/theme/app_design_tokens.dart';
import '../../core/utils/extensions.dart';
import 'presentation/controllers/assistant_controller.dart';
import 'presentation/widgets/chat_message_bubble.dart';
import 'presentation/widgets/conversation_drawer.dart';

/// LifePilot AI Chat & Voice Assistant screen.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key, this.initialPrompt});

  final String? initialPrompt;

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  late final TextEditingController _inputController;
  late final ScrollController _scrollController;

  static const _quickPrompts = [
    'Apa saja tugas saya yang belum selesai?',
    'Apakah besok saya punya jadwal?',
    'Bantu saya membuat jadwal belajar besok.',
    'Ingatkan saya belajar pukul 7 malam.',
  ];

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController(text: widget.initialPrompt ?? '');
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: AppDurations.fast,
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _inputController.text).trim();
    if (text.isEmpty) return;
    _inputController.clear();
    await ref.read(assistantControllerProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  void _openHistorySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => const ConversationHistorySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final padding = context.pagePadding;

    final assistantState = ref.watch(assistantControllerProvider);
    final messagesAsync = ref.watch(activeMessagesStreamProvider);
    final controller = ref.read(assistantControllerProvider.notifier);

    ref.listen(activeMessagesStreamProvider, (_, _) => _scrollToBottom());

    final statusColor = switch (assistantState.status) {
      AssistantStatus.ready => AppColors.success,
      AssistantStatus.thinking => AppColors.electricBlue,
      AssistantStatus.listening => AppColors.warning,
      AssistantStatus.speaking => AppColors.info,
      AssistantStatus.error => AppColors.error,
    };

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [
                    AppColors.blueGradientStart,
                    AppColors.blueGradientEnd,
                  ],
                ),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 17,
                color: AppColors.white,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LifePilot AI',
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      assistantState.status.label,
                      style: context.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Riwayat Percakapan',
            icon: const Icon(Icons.history_rounded),
            onPressed: _openHistorySheet,
          ),
          IconButton(
            tooltip: 'Percakapan Baru',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: () => controller.selectConversation(null),
          ),
          IconButton(
            tooltip: 'Pengaturan Voice',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push(RoutePaths.settings),
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.35],
            colors: isDark
                ? [AppColors.darkNavy, AppColors.deepBlack]
                : [AppColors.surfaceLight, AppColors.white],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // ── Messages Area ──
              Expanded(
                child: messagesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Text('Gagal memuat pesan: $e'),
                    ),
                  ),
                  data: (messages) {
                    if (messages.isEmpty) {
                      return _EmptyAssistantView(
                        prompts: _quickPrompts,
                        onSelectPrompt: (prompt) => _send(prompt),
                      );
                    }

                    return ListView.separated(
                      controller: _scrollController,
                      padding: EdgeInsets.symmetric(
                        horizontal: padding,
                        vertical: AppSpacing.md,
                      ),
                      itemCount: messages.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isSpeakingThis =
                            assistantState.speakingMessageId == msg.messageId;
                        return ChatMessageBubble(
                          message: msg,
                          isSpeakingThis: isSpeakingThis,
                          isSpeakingPaused: assistantState.isSpeakingPaused,
                          onSpeak: () => controller.speakMessage(
                            msg.messageId,
                            msg.content,
                          ),
                          onPauseSpeaking: controller.pauseSpeaking,
                          onStopSpeaking: controller.stopSpeaking,
                          onConfirmAction: () =>
                              controller.confirmPendingAction(msg),
                          onDismissAction: () =>
                              controller.dismissPendingAction(msg),
                        );
                      },
                    );
                  },
                ),
              ),

              // ── Thinking / Stop Generation Bar ──
              if (assistantState.isThinking)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: padding,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'LifePilot sedang menyusun jawaban...',
                          style: context.textTheme.labelSmall,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: controller.stopGeneration,
                        icon: const Icon(Icons.stop_circle_outlined, size: 16),
                        label: const Text('Stop'),
                      ),
                    ],
                  ),
                ),

              // ── Listening Banner ──
              if (assistantState.isListening)
                Container(
                  margin: EdgeInsets.symmetric(
                    horizontal: padding,
                    vertical: AppSpacing.xs,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.mic_rounded,
                        color: AppColors.warning,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          assistantState.liveTranscript.isEmpty
                              ? 'Mendengarkan suara Anda...'
                              : assistantState.liveTranscript,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: () => controller.stopVoiceInput(
                          onTranscriptReady: (text) => _send(text),
                        ),
                        child: const Text('Selesai'),
                      ),
                    ],
                  ),
                ),

              // ── Error + Regenerate Banner ──
              if (assistantState.errorMessage != null)
                Container(
                  margin: EdgeInsets.symmetric(
                    horizontal: padding,
                    vertical: AppSpacing.xs,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.error,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          assistantState.errorMessage!,
                          style: context.textTheme.labelSmall?.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: controller.regenerateLastResponse,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),

              // ── Chat Input + Mic + Send ──
              Container(
                padding: EdgeInsets.fromLTRB(
                  padding,
                  AppSpacing.sm,
                  padding,
                  AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.surfaceDark
                      : AppColors.surfaceLightElevated,
                  border: Border(
                    top: BorderSide(
                      color: isDark
                          ? AppColors.cardDarkBorder
                          : AppColors.cardLightBorder,
                      width: 0.5,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: assistantState.isListening
                          ? 'Hentikan Suara'
                          : 'Bicara ke LifePilot',
                      icon: Icon(
                        assistantState.isListening
                            ? Icons.stop_rounded
                            : Icons.mic_none_rounded,
                        color: assistantState.isListening
                            ? AppColors.error
                            : AppColors.electricBlue,
                      ),
                      onPressed: assistantState.isThinking
                          ? null
                          : () {
                              if (assistantState.isListening) {
                                controller.stopVoiceInput(
                                  onTranscriptReady: (t) => _send(t),
                                );
                              } else {
                                controller.startVoiceInput(
                                  onFinalTranscript: (t) => _send(t),
                                );
                              }
                            },
                    ),
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'Tanya LifePilot apa saja...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    if (!assistantState.isThinking &&
                        (messagesAsync.valueOrNull?.isNotEmpty ?? false))
                      IconButton(
                        tooltip: 'Regenerate Jawaban',
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        onPressed: controller.regenerateLastResponse,
                      ),
                    IconButton.filled(
                      tooltip: 'Kirim',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.electricBlue,
                        foregroundColor: AppColors.white,
                      ),
                      onPressed: assistantState.isThinking ? null : _send,
                      icon: const Icon(Icons.send_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAssistantView extends StatelessWidget {
  const _EmptyAssistantView({
    required this.prompts,
    required this.onSelectPrompt,
  });

  final List<String> prompts;
  final ValueChanged<String> onSelectPrompt;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.lg),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [
                  AppColors.blueGradientStart,
                  AppColors.blueGradientEnd,
                ],
              ),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.white,
              size: 34,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Halo! Saya LifePilot AI',
            style: context.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tanyakan jadwal, tugas, pengingat, atau minta bantuan menyusun rencana harian melalui teks maupun suara.',
            style: context.textTheme.bodySmall?.copyWith(
              color: isDark ? AppColors.softGray : AppColors.gray600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          ...prompts.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: InkWell(
                onTap: () => onSelectPrompt(p),
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm + 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.cardDark : AppColors.cardLight,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: isDark
                          ? AppColors.cardDarkBorder
                          : AppColors.cardLightBorder,
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                        color: AppColors.electricBlue,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(p, style: context.textTheme.bodySmall),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 13,
                        color: AppColors.softGray,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
