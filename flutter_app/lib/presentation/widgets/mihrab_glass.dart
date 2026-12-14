import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// نظام الأسطح الزجاجية المضيئة الجديد لتطبيق محراب.
///
/// مستلهم مباشرة من روح بطاقة الذكر المكتمل في شاشة أذكار المسلم:
/// خلفية زجاجية واضحة للعين تحفظ تباين الخط بالكامل، وحواف مضيئة متناغمة مع الثيم.
class MihrabGlass {
  MihrabGlass._();

  /// خلفية الكرت الزجاجي (عالية التباين كي لا يضعف الخط فوقها أبداً).
  static Color cardFill(BuildContext context, {bool highlighted = false, Color? tint}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = tint ?? theme.colorScheme.primary;
    final base = isDark ? AppColors.darkCard : Colors.white;
    final alpha = highlighted
        ? (isDark ? 0.22 : 0.14)
        : (isDark ? 0.12 : 0.085);
    return Color.alphaBlend(primary.withValues(alpha: alpha), base);
  }

  /// لون الحافة المضيئة حول الكرت أو الشريط.
  static Color glowingBorder(BuildContext context, {bool highlighted = false, Color? tint}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = tint ?? theme.colorScheme.primary;
    return primary.withValues(
      alpha: highlighted
          ? (isDark ? 0.92 : 0.88)
          : (isDark ? 0.62 : 0.56),
    );
  }

  /// توهّج خفيف محيط بالكرت أو الشريط (مضبوط كي يبدو مضيئاً وراقياً بلا ضبابية مزعجة).
  static List<BoxShadow> glowShadows(
    BuildContext context, {
    bool highlighted = false,
    bool floating = false,
    Color? tint,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = tint ?? theme.colorScheme.primary;
    return [
      BoxShadow(
        color: primary.withValues(
          alpha: floating
              ? (isDark ? 0.24 : 0.18)
              : (highlighted ? (isDark ? 0.26 : 0.16) : (isDark ? 0.14 : 0.09)),
        ),
        blurRadius: floating ? 20 : (highlighted ? 16 : 12),
        spreadRadius: floating ? 0.5 : 0,
        offset: Offset(0, floating ? 6 : 3),
      ),
      if (floating)
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.10),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
    ];
  }

  /// تدرّج علوي مدمج في خلفية الشاشة مباشرة أسفل الشريط العلوي (بلا كرت منفصل).
  static BoxDecoration pageTopGradient(BuildContext context, {Color? accent}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = accent ?? theme.colorScheme.primary;
    final bg = theme.scaffoldBackgroundColor;

    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.alphaBlend(primary.withValues(alpha: isDark ? 0.28 : 0.16), bg),
          Color.alphaBlend(primary.withValues(alpha: isDark ? 0.11 : 0.06), bg),
          bg.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.58, 1.0],
      ),
    );
  }
}

/// بطاقة زجاجية مضيئة موحّدة بحواف مضيئة وتدرّج زجاجي يحافظ على وضوح النص 100%.
class MihrabGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool highlighted;
  final Color? tint;
  final VoidCallback? onTap;
  final double? height;
  final BoxConstraints? constraints;

  const MihrabGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.borderRadius = 20,
    this.highlighted = false,
    this.tint,
    this.onTap,
    this.height,
    this.constraints,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = tint ?? theme.colorScheme.primary;
    final radius = BorderRadius.circular(borderRadius);
    final fill = MihrabGlass.cardFill(context, highlighted: highlighted, tint: primary);
    final topSheen = isDark
        ? Colors.white.withValues(alpha: highlighted ? 0.08 : 0.045)
        : Colors.white.withValues(alpha: highlighted ? 0.70 : 0.60);

    Widget content = padding != null ? Padding(padding: padding!, child: child) : child;
    if (onTap != null) {
      content = InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: content,
      );
    }

    return Container(
      height: height,
      constraints: constraints,
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color.alphaBlend(topSheen, fill),
            fill,
          ],
        ),
        border: Border.all(
          color: MihrabGlass.glowingBorder(context, highlighted: highlighted, tint: primary),
          width: highlighted ? 1.85 : 1.35,
        ),
        boxShadow: MihrabGlass.glowShadows(context, highlighted: highlighted, tint: primary),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}

/// حاوية زجاجية حقيقية بتأثير ضبابي (BackdropFilter) للشرائط العائمة مع تباين خط عالٍ.
class MihrabFrostedBar extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final Color? tint;

  const MihrabFrostedBar({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(26)),
    this.padding,
    this.height,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = tint ?? theme.colorScheme.primary;
    final surfaceBase = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.84)
        : Colors.white.withValues(alpha: 0.86);
    final tintedGlass = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.16 : 0.10),
      surfaceBase,
    );

    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: MihrabGlass.glowShadows(context, floating: true, tint: primary),
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(
                    Colors.white.withValues(alpha: isDark ? 0.08 : 0.45),
                    tintedGlass,
                  ),
                  tintedGlass,
                ],
              ),
              border: Border.all(
                color: MihrabGlass.glowingBorder(context, highlighted: true, tint: primary),
                width: 1.5,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
