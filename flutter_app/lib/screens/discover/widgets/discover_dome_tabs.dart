import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// شريط الفصل الزجاجي المضيء بشكل القبة المسطحة المفتوحة للأسفل (ثابت في مكانه):
/// ╭──────────────┬──────────────╮
/// │  مجالس العلم  │ الدروس المسجلة │
///
/// - يبقى في مكانه تماماً أثناء التمرير العرضي أو النقر بين الأقسام.
/// - تنزلق الإضاءة الداخلية وشعاع الحافة العليا بنعومة لحظية مع [pageProgress]
///   (`0.0` = مجالس العلم، `1.0` = الدروس المسجلة، `2.0` = التبرع حيث تتلاشى الإضاءة).
class DiscoverDomeTabs extends StatelessWidget {
  /// التقدّم اللحظي للصفحة: `0.0` مجالس العلم، `1.0` الدروس المسجلة، `2.0` التبرع.
  final double pageProgress;
  final int upcomingCount;
  final int archiveCount;
  final ValueChanged<int> onSelect;

  const DiscoverDomeTabs({
    super.key,
    required this.pageProgress,
    required this.upcomingCount,
    required this.archiveCount,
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
    // موضع الإضاءة المنزلقة بين القسم الأول (0.0) والقسم الثاني (1.0)
    final slideT = clamped.clamp(0.0, 1.0);
    // شدة إضاءة التحديد: كاملة بين 0 و1، وتتلاشى بنعومة عند الانزلاق إلى صفحة التبرع (1 -> 2)
    final highlightOpacity = (1.0 - (clamped - 1.0).clamp(0.0, 1.0)).clamp(0.0, 1.0);
    // نشاط كل قسم لتلوين النص والأيقونة والعداد بانسيابية لحظية
    final lessonsActivity = (1.0 - clamped).clamp(0.0, 1.0);
    final archiveActivity = (1.0 - (clamped - 1.0).abs()).clamp(0.0, 1.0);

    final glassBase = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.78);
    final glassTinted = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.14 : 0.08),
      glassBase,
    );

    return ClipRRect(
      borderRadius: domeRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: CustomPaint(
          foregroundPainter: _FlatDomeBorderPainter(
            borderColor: primary.withValues(alpha: isDark ? 0.80 : 0.72),
            glowColor: primary.withValues(alpha: isDark ? 0.34 : 0.22),
            dividerColor: primary.withValues(alpha: isDark ? 0.50 : 0.42),
            cornerRadius: 24,
          ),
          child: Container(
            key: const ValueKey('discoverDomeTabs'),
            height: 50,
            decoration: BoxDecoration(
              borderRadius: domeRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  glassTinted,
                  glassTinted.withValues(alpha: isDark ? 0.45 : 0.55),
                  theme.scaffoldBackgroundColor.withValues(alpha: 0.05),
                ],
                stops: const [0.0, 0.72, 1.0],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // طبقة الإضاءة المنزلقة بسلاسة بين القسمين (ومقصوصة تلقائياً بزوايا القبة)
                if (highlightOpacity > 0.001)
                  Opacity(
                    opacity: highlightOpacity,
                    child: Align(
                      alignment: AlignmentDirectional(-1.0 + 2.0 * slideT, 0.0),
                      child: FractionallySizedBox(
                        widthFactor: 0.5,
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
                                    primary.withValues(alpha: isDark ? 0.32 : 0.20),
                                    primary.withValues(alpha: isDark ? 0.13 : 0.07),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                            // خط إضاءة علوي ناعم ينزلق بمحاذاة حافة القبة العليا تماماً (بلا تداخل مع النص)
                            Positioned(
                              top: 0,
                              left: 24,
                              right: 24,
                              child: Container(
                                key: const ValueKey('domeTabIndicator'),
                                height: 2.5,
                                decoration: BoxDecoration(
                                  color: primary,
                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primary.withValues(alpha: 0.65),
                                      blurRadius: 8,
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
                  ),

                // نص وأيقونة كل قسم فوق الإضاءة المنزلقة
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _DomeTabSegment(
                        key: const ValueKey('discoverDomeTab_lessons'),
                        label: 'مجالس العلم',
                        count: upcomingCount,
                        icon: Icons.event_available_rounded,
                        activity: lessonsActivity,
                        isStart: true,
                        onTap: () => onSelect(0),
                      ),
                    ),
                    const SizedBox(width: 1),
                    Expanded(
                      child: _DomeTabSegment(
                        key: const ValueKey('discoverDomeTab_archive'),
                        label: 'الدروس المسجلة',
                        count: archiveCount,
                        icon: Icons.podcasts_rounded,
                        activity: archiveActivity,
                        isStart: false,
                        onTap: () => onSelect(1),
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

class _DomeTabSegment extends StatelessWidget {
  final String label;
  final int count;
  final IconData icon;
  final double activity;
  final bool isStart;
  final VoidCallback onTap;

  const _DomeTabSegment({
    super.key,
    required this.label,
    required this.count,
    required this.icon,
    required this.activity,
    required this.isStart,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final corner = isStart
        ? const BorderRadius.only(topRight: Radius.circular(23))
        : const BorderRadius.only(topLeft: Radius.circular(23));

    final inactiveText = isDark
        ? Colors.white.withValues(alpha: 0.80)
        : AppColors.lightTextPrimary.withValues(alpha: 0.74);
    final activeText = isDark ? Colors.white : primary;
    final textColor = Color.lerp(inactiveText, activeText, activity) ?? activeText;

    final inactiveIcon = isDark ? Colors.white70 : AppColors.lightTextSecondary;
    final iconColor = Color.lerp(inactiveIcon, primary, activity) ?? primary;

    final inactiveBadge = isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.07);
    final activeBadge = primary.withValues(alpha: isDark ? 0.34 : 0.18);
    final badgeColor = Color.lerp(inactiveBadge, activeBadge, activity) ?? activeBadge;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: corner,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: iconColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 13.5,
                      fontWeight: activity >= 0.5 ? FontWeight.w800 : FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(AppRadius.rPill),
                    ),
                    child: Text(
                      '$count',
                      style: AppTypography.font(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// يرسم القبة المسطحة المفتوحة من الأسفل مع التوهّج والخط الفاصل الأوسط.
class _FlatDomeBorderPainter extends CustomPainter {
  final Color borderColor;
  final Color glowColor;
  final Color dividerColor;
  final double cornerRadius;

  const _FlatDomeBorderPainter({
    required this.borderColor,
    required this.glowColor,
    required this.dividerColor,
    required this.cornerRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = cornerRadius.clamp(0.0, mathMin(w / 2, h));

    // القوس المفتوح من الأسفل: صعوداً من اليسار ← انحناء ← خط علوي مستقيم ← انحناء ← نزولاً من اليمين
    final arch = Path()
      ..moveTo(1, h)
      ..lineTo(1, r)
      ..quadraticBezierTo(1, 1, r, 1)
      ..lineTo(w - r, 1)
      ..quadraticBezierTo(w - 1, 1, w - 1, r)
      ..lineTo(w - 1, h);

    // تدرج التلاشي نحو الأسفل حتى تبدو القبة مفتوحة ومندمجة بسلاسة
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

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
      ..color = glowColor;

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..shader = archShader;

    canvas.drawPath(arch, glowPaint);
    canvas.drawPath(arch, borderPaint);

    // الخط الفاصل العمودي في المنتصف (يتلاشى بلطف نحو الأسفل)
    final dividerShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        dividerColor,
        dividerColor.withValues(alpha: 0.0),
      ],
      stops: const [0.1, 0.92],
    ).createShader(Rect.fromLTWH(w / 2 - 1, 2, 2, h - 2));

    canvas.drawLine(
      Offset(w / 2, 2),
      Offset(w / 2, h * 0.88),
      Paint()
        ..strokeWidth = 1.35
        ..shader = dividerShader,
    );
  }

  double mathMin(double a, double b) => a < b ? a : b;

  @override
  bool shouldRepaint(covariant _FlatDomeBorderPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.dividerColor != dividerColor ||
      oldDelegate.cornerRadius != cornerRadius;
}
