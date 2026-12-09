import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_design_tokens.dart';
import '../../../../core/utils/extensions.dart';
import '../../domain/entities/chat_message.dart';

/// Chat message bubble supporting User & LifePilot AI messages, copy action,
/// Text-to-Speech playback controls, and confirmable AI action proposals.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isSpeakingThis,
    required this.isSpeakingPaused,
    required this.onSpeak,
    required this.onPauseSpeaking,
    required this.onStopSpeaking,
    required this.onConfirmAction,
    required this.onDismissAction,
  });

  final ChatMessage message;
  final bool isSpeakingThis;
  final bool isSpeakingPaused;
  final VoidCallback onSpeak;
  final VoidCallback onPauseSpeaking;
  final VoidCallback onStopSpeaking;
  final VoidCallback onConfirmAction;
  final VoidCallback onDismissAction;

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        child: Column(
          crossAxisAlignment: isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isUser) ...[
                  Container(
                    width: 30,
                    height: 30,
                    margin: const EdgeInsets.only(right: AppSpacing.xs + 2),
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
                      size: 16,
                      color: AppColors.white,
                    ),
                  ),
                ],
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 4,
                    ),
                    decoration: BoxDecoration(
                      color: isUser
                          ? AppColors.electricBlue
                          : (isDark ? AppColors.cardDark : AppColors.cardLight),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(AppRadius.lg),
                        topRight: const Radius.circular(AppRadius.lg),
                        bottomLeft: Radius.circular(
                          isUser ? AppRadius.lg : AppRadius.xs,
                        ),
                        bottomRight: Radius.circular(
                          isUser ? AppRadius.xs : AppRadius.lg,
                        ),
                      ),
                      border: isUser
                          ? null
                          : Border.all(
                              color: isDark
                                  ? AppColors.cardDarkBorder
                                  : AppColors.cardLightBorder,
                              width: 0.6,
                            ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          message.content,
                          style: context.textTheme.bodyMedium?.copyWith(
                            color: isUser ? AppColors.white : null,
                            height: 1.45,
                          ),
                        ),
                        if (message.pendingAction != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          _PendingActionCard(
                            action: message.pendingAction!,
                            onConfirm: onConfirmAction,
                            onDismiss: onDismissAction,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: EdgeInsets.only(left: isUser ? 0 : 38),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(message.createdAt),
                    style: context.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: isDark ? AppColors.softGray : AppColors.gray500,
                    ),
                  ),
                  if (!isUser) ...[
                    const SizedBox(width: AppSpacing.sm),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: message.content));
                        ScaffoldMessenger.of(context)
                          ..clearSnackBars()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text('Jawaban disalin ke clipboard'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: AppColors.softGray,
                        ),
                      ),
                    ),
                    if (!isSpeakingThis)
                      InkWell(
                        onTap: onSpeak,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.volume_up_outlined,
                            size: 15,
                            color: AppColors.softGray,
                          ),
                        ),
                      )
                    else ...[
                      if (!isSpeakingPaused)
                        InkWell(
                          onTap: onPauseSpeaking,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.pause_rounded,
                              size: 15,
                              color: AppColors.electricBlue,
                            ),
                          ),
                        ),
                      InkWell(
                        onTap: onStopSpeaking,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(
                            Icons.stop_rounded,
                            size: 15,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingActionCard extends StatelessWidget {
  const _PendingActionCard({
    required this.action,
    required this.onConfirm,
    required this.onDismiss,
  });

  final PendingAIAction action;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 4),
      decoration: BoxDecoration(
        color: AppColors.electricBlue.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.electricBlue.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 16,
                color: AppColors.electricBlue,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Konfirmasi: ${action.label}',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: AppColors.electricBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            action.title,
            style: context.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (action.isExecuted)
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: AppColors.success,
                ),
                const SizedBox(width: 6),
                Text(
                  'Disetujui & berhasil disimpan',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            )
          else if (action.isDismissed)
            Text(
              'Dibatalkan oleh pengguna',
              style: context.textTheme.labelSmall?.copyWith(
                color: AppColors.softGray,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: onConfirm,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('Setujui & Simpan'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton(
                  onPressed: onDismiss,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 8,
                    ),
                  ),
                  child: const Text('Batal'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
