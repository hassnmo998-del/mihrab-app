import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/quran_data.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// نافذة تفاصيل الجزء الزجاجية السفلية (عند النقر على أي جزء في شبكة الأجزاء الثلاثين).
void showStudentJuzModal(
  BuildContext context,
  int juzNumber,
  JuzInfo juzInfo,
  Map<String, dynamic> prog,
  bool isDark,
) {
  final count = (prog['memorizedAyahs'] as int?) ?? 0;
  final total = (prog['totalAyahs'] as int?) ?? 1;
  final progress = ((prog['progress'] as double?) ?? 0.0).clamp(0.0, 1.0);
  final isComp = (prog['isCompleted'] as bool?) ?? false;
  final inProg = !isComp && count > 0;
  final pctStr = (progress * 100).toStringAsFixed(progress == 0 || progress == 1 ? 0 : 1);

  showMihrabGlassSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final effectiveDark = isDark || theme.brightness == Brightness.dark;
      final textPrimary =
          effectiveDark ? Colors.white : AppColors.lightTextPrimary;
      final textSecondary = effectiveDark
          ? AppColors.darkTextSecondary
          : AppColors.lightTextSecondary;

      final Color accent;
      final String statusLabel;
      final IconData statusIcon;
      if (isComp) {
        accent = effectiveDark
            ? const Color(0xFF5EB892)
            : const Color(0xFF2D8561);
        statusLabel = 'مكتمل بإتقان';
        statusIcon = Icons.check_circle_outline_rounded;
      } else if (inProg) {
        accent = effectiveDark
            ? const Color(0xFFD8AE62)
            : const Color(0xFFA6782A);
        statusLabel = 'قيد الحفظ والمتابعة';
        statusIcon = Icons.timelapse_rounded;
      } else {
        accent = theme.colorScheme.primary;
        statusLabel = 'لم يبدأ بعد';
        statusIcon = Icons.menu_book_outlined;
      }

      return MihrabGlassSheetContainer(
        title: 'تفاصيل ${juzInfo.name}',
        icon: Icons.auto_stories_outlined,
        accentColor: accent,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: effectiveDark ? 0.18 : 0.11),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          accent.withValues(alpha: effectiveDark ? 0.40 : 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 15, color: accent),
                      const SizedBox(width: 6),
                      Text(
                        statusLabel,
                        style: AppTypography.font(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  '$pctStr%',
                  style: AppTypography.font(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              juzInfo.startDescription,
              style: AppTypography.font(
                fontSize: 13.2,
                height: 1.5,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: effectiveDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.07),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'المحفوظ: $count من أصل $total آية',
              style: AppTypography.font(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(sheetCtx).pop(),
            child: Text(
              'إغلاق',
              style: AppTypography.font(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      );
    },
  );
}
