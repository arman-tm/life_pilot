import 'package:flutter/material.dart';

import '../../../app/theme/app_design_tokens.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/extensions.dart';

/// Premium AI Assistant card with visual input, latest interaction preview,
/// and quick-ask shortcut chips.
class AIAssistantCard extends StatelessWidget {
  const AIAssistantCard({
    super.key,
    this.onTap,
    this.onQuickPrompt,
    this.latestPreview,
  });

  final VoidCallback? onTap;
  final ValueChanged<String>? onQuickPrompt;
  final String? latestPreview;

  static const _shortcuts = <(String, String)>[
    ('Tanya AI', ''),
    ('Buat rencana', 'Bantu saya menyusun rencana produktif hari ini.'),
    ('Tanya tugas', 'Apa saja tugas saya yang belum selesai?'),
    ('Tanya jadwal', 'Apa saja jadwal dan agenda saya hari ini atau besok?'),
    ('Buat pengingat', 'Ingatkan saya belajar pukul 7 malam.'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    AppColors.electricBlue.withValues(alpha: 0.12),
                    AppColors.electricBlueDark.withValues(alpha: 0.06),
                  ]
                : [
                    AppColors.electricBlue.withValues(alpha: 0.06),
                    AppColors.electricBlueLight.withValues(alpha: 0.03),
                  ],
          ),
          border: Border.all(
            color: AppColors.electricBlue.withValues(
              alpha: isDark ? 0.2 : 0.12,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header row ──
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.blueGradientStart,
                        AppColors.blueGradientEnd,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.electricBlue.withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: AppColors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.askLifePilot,
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        latestPreview?.isNotEmpty == true
                            ? 'Terakhir: $latestPreview'
                            : AppStrings.aiAssistantDescription,
                        style: context.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // ── Visual input ──
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm + 4,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                color: isDark
                    ? AppColors.deepBlack.withValues(alpha: 0.5)
                    : AppColors.surfaceLight,
                border: Border.all(
                  color: isDark
                      ? AppColors.cardDarkBorder
                      : AppColors.cardLightBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: context.isDark
                        ? AppColors.softGray.withValues(alpha: 0.5)
                        : AppColors.gray400,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      AppStrings.aiInputHint,
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: isDark
                            ? AppColors.softGray.withValues(alpha: 0.4)
                            : AppColors.gray400,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm + 2,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                      color: AppColors.electricBlue,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: AppColors.white,
                    ),
                  ),
                ],
              ),
            ),

            if (onQuickPrompt != null) ...[
              const SizedBox(height: AppSpacing.sm + 2),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _shortcuts.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs + 2),
                      child: ActionChip(
                        label: Text(
                          item.$1,
                          style: context.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () {
                          if (item.$2.isEmpty) {
                            onTap?.call();
                          } else {
                            onQuickPrompt!(item.$2);
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
