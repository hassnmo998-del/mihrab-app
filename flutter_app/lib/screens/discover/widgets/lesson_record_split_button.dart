import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// زرّان متقوّسان متقابلان على غرار كبسولتي «سأحضر | اسأل»:
/// النصف الأول «بدء الدرس» (أو «متابعة البث») للتسجيل المباشر من الهاتف،
/// والنصف الثاني «رفع ملف صوتي» لمن سجّل الدرس بجهاز آخر ويرفع ملفه هنا.
class LessonRecordSplitButton extends StatelessWidget {
  /// الدرس جارٍ الآن: نصف التسجيل يصير «متابعة البث».
  final bool isLive;
  final VoidCallback onRecord;
  final VoidCallback onImport;

  const LessonRecordSplitButton({
    super.key,
    required this.isLive,
    required this.onRecord,
    required this.onImport,
  });

  static const recordKey = ValueKey('lessonRecordHalf');
  static const importKey = ValueKey('lessonImportHalf');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final recordAccent =
        isLive ? const Color(0xFFDC2626) : const Color(0xFF059669);
    const importAccent = Color(0xFF0284C7);

    // نفس الهندسة المتقوّسة لـ «سأحضر | اسأل»: حواف خارجية مقوّسة وداخلية شبه مستقيمة
    const recordRadius = BorderRadiusDirectional.horizontal(
      start: Radius.circular(18),
      end: Radius.circular(5),
    );
    const importRadius = BorderRadiusDirectional.horizontal(
      start: Radius.circular(5),
      end: Radius.circular(18),
    );

    return IntrinsicHeight(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: _InterlockedGlassHalf(
              key: recordKey,
              accent: recordAccent,
              filled: isLive,
              isDark: isDark,
              borderRadius: recordRadius,
              icon: isLive ? Icons.radio_button_checked_rounded : Icons.mic_rounded,
              label: isLive ? 'متابعة البث' : 'بدء الدرس',
              tooltip: isLive
                  ? 'العودة إلى التسجيل الجاري'
                  : 'تسجيل الدرس من هذا الهاتف',
              onTap: onRecord,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: _InterlockedGlassHalf(
              key: importKey,
              accent: importAccent,
              filled: false,
              isDark: isDark,
              borderRadius: importRadius,
              icon: Icons.upload_file_rounded,
              label: 'رفع ملف صوتي',
              tooltip: 'سُجّل الدرس بجهاز آخر؟ ارفع ملفه الصوتي من هنا',
              onTap: onImport,
            ),
          ),
        ],
      ),
    );
  }
}

class _InterlockedGlassHalf extends StatelessWidget {
  final Color accent;
  final bool filled;
  final bool isDark;
  final BorderRadiusGeometry borderRadius;
  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  const _InterlockedGlassHalf({
    super.key,
    required this.accent,
    required this.filled,
    required this.isDark,
    required this.borderRadius,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedRadius = borderRadius.resolve(Directionality.of(context));
    final fgColor = filled
        ? Colors.white
        : (isDark
            ? Color.alphaBlend(Colors.white.withValues(alpha: 0.42), accent)
            : Color.alphaBlend(Colors.black.withValues(alpha: 0.14), accent));

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: resolvedRadius,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(
              color: filled
                  ? accent
                  : accent.withValues(alpha: isDark ? 0.20 : 0.11),
              borderRadius: resolvedRadius,
              border: Border.all(
                color: accent.withValues(alpha: filled ? 1.0 : 0.70),
                width: 1.3,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: fgColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      color: fgColor,
                      fontSize: 12.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
