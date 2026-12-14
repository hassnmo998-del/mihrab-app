import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// شريط القبة المسطحة المفتوحة للأسفل لفهرس القرآن الكريم (نص فقط بلا أيقونات):
/// ╭──────────┬──────────┬──────────╮
/// │  السور   │  الأجزاء │  الصفحات │
///
/// - ثابت في مكانه أثناء التمرير العرضي بين الأنواع الثلاثة.
/// - الإضاءة الزجاجية وشعاع الحافة العليا ينزلقان بسلاسة لحظية مع [pageProgress] (`0.0`..`2.0`).
class QuranDomeTabs extends StatelessWidget {
  final double pageProgress;
  final ValueChanged<int> onSelect;

  static const List<String> labels = ['السور', 'الأجزاء', 'الصفحات'];

  const QuranDomeTabs({
    super.key,
    required this.pageProgress,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    const topRadius = Radius.circular(24);
    const domeRadius = BorderRadius.vertical(top: topRadius);

    final clamped = pageProgress.clamp(0.0, 2.0);

    final glassBase = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.78);
    final glassTinted = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.12 : 0.07),
      glassBase,
    );

    return ClipRRect(
      borderRadius: domeRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: CustomPaint(
          foregroundPainter: _QuranThreePartDomePainter(
            borderColor: primary.withValues(alpha: isDark ? 0.75 : 0.65),
            glowColor: primary.withValues(alpha: isDark ? 0.28 : 0.18),
            dividerColor: primary.withValues(alpha: isDark ? 0.44 : 0.36),
            cornerRadius: 24,
          ),
          child: Container(
            key: const ValueKey('quranDomeTabs'),
            height: 48,
            decoration: BoxDecoration(
              borderRadius: domeRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  glassTinted,
                  glassTinted.withValues(alpha: isDark ? 0.44 : 0.54),
                  theme.scaffoldBackgroundColor.withValues(alpha: 0.05),
                ],
                stops: const [0.0, 0.72, 1.0],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // الإضاءة المنزلقة بسلاسة بين الأقسام الثلاثة (-1.0 ← 0.0 ← +1.0 في AlignmentDirectional)
                Align(
                  alignment: AlignmentDirectional(-1.0 + clamped, 0.0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / 3,
                    heightFactor: 1.0,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                primary.withValues(alpha: isDark ? 0.28 : 0.17),
                                primary.withValues(alpha: isDark ? 0.10 : 0.05),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 20,
                          right: 20,
                          child: Container(
                            key: const ValueKey('quranDomeIndicator'),
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: primary,
                              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.55),
                                  blurRadius: 7,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // عناوين الأقسام الثلاثة (نص فقط بلا أيقونات ولا أرقام)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < labels.length; i++)
                      Expanded(
                        child: _QuranDomeLabel(
                          key: ValueKey('quranDomeTab_$i'),
                          label: labels[i],
                          activity: (1.0 - (clamped - i).abs()).clamp(0.0, 1.0),
                          corner: i == 0
                              ? const BorderRadius.only(topRight: Radius.circular(23))
                              : (i == labels.length - 1
                                  ? const BorderRadius.only(topLeft: Radius.circular(23))
                                  : BorderRadius.zero),
                          onTap: () => onSelect(i),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuranDomeLabel extends StatelessWidget {
  final String label;
  final double activity;
  final BorderRadius corner;
  final VoidCallback onTap;

  const _QuranDomeLabel({
    super.key,
    required this.label,
    required this.activity,
    required this.corner,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    final inactiveText = isDark
        ? Colors.white.withValues(alpha: 0.78)
        : AppColors.lightTextPrimary.withValues(alpha: 0.72);
    final activeText = isDark ? Colors.white : primary;
    final textColor = Color.lerp(inactiveText, activeText, activity) ?? activeText;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: corner,
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.font(
              fontSize: 14,
              fontWeight: activity >= 0.5 ? FontWeight.w800 : FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// يرسم القبة المسطحة المفتوحة من الأسفل بفاصلين عموديين متلاشيين لثلاثة أقسام متساوية.
class _QuranThreePartDomePainter extends CustomPainter {
  final Color borderColor;
  final Color glowColor;
  final Color dividerColor;
  final double cornerRadius;

  const _QuranThreePartDomePainter({
    required this.borderColor,
    required this.glowColor,
    required this.dividerColor,
    required this.cornerRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = cornerRadius.clamp(0.0, w / 2 < h ? w / 2 : h);

    final arch = Path()
      ..moveTo(1, h)
      ..lineTo(1, r)
      ..quadraticBezierTo(1, 1, r, 1)
      ..lineTo(w - r, 1)
      ..quadraticBezierTo(w - 1, 1, w - 1, r)
      ..lineTo(w - 1, h);

    final archShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        borderColor,
        borderColor.withValues(alpha: borderColor.a * 0.65),
        borderColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.72, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
        ..color = glowColor,
    );
    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..shader = archShader,
    );

    final dividerShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        dividerColor,
        dividerColor.withValues(alpha: 0.0),
      ],
      stops: const [0.1, 0.92],
    ).createShader(Rect.fromLTWH(0, 2, w, h - 2));

    final divPaint = Paint()
      ..strokeWidth = 1.25
      ..shader = dividerShader;

    canvas.drawLine(Offset(w / 3, 2), Offset(w / 3, h * 0.88), divPaint);
    canvas.drawLine(Offset(w * 2 / 3, 2), Offset(w * 2 / 3, h * 0.88), divPaint);
  }

  @override
  bool shouldRepaint(covariant _QuranThreePartDomePainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.dividerColor != dividerColor ||
      oldDelegate.cornerRadius != cornerRadius;
}
