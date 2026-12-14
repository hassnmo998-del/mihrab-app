import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// زر «التبرع» في الشريط العلوي (بدل أيقونة الملف الشخصي):
/// يعرض كلمة «التبرع» مع قلب أحمر ملوّن ينبض بلطف كل بضع ثوانٍ ليلفت الانتباه
/// بأناقة بلا إزعاج. الحركة معطّلة في الاختبارات.
class DonationHeaderButton extends StatefulWidget {
  final bool isActive;
  final bool compact;
  final VoidCallback onTap;

  const DonationHeaderButton({
    super.key,
    required this.isActive,
    required this.compact,
    required this.onTap,
  });

  @override
  State<DonationHeaderButton> createState() => _DonationHeaderButtonState();
}

class _DonationHeaderButtonState extends State<DonationHeaderButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  );

  static bool get _animationsAllowed =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    if (_animationsAllowed) {
      _beat.repeat();
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  /// نبضة لطيفة سريعة في بداية الدورة ثم هدوء لبقية الثواني.
  double _heartScale(double t) {
    if (t < 0.08) {
      // ارتفاع أول
      return 1.0 + 0.24 * Curves.easeOut.transform(t / 0.08);
    } else if (t < 0.16) {
      // هبوط
      return 1.24 - 0.24 * Curves.easeIn.transform((t - 0.08) / 0.08);
    } else if (t < 0.23) {
      // نبضة ثانية أصغر (كالقلب الحقيقي)
      return 1.0 + 0.15 * Curves.easeOut.transform((t - 0.16) / 0.07);
    } else if (t < 0.32) {
      return 1.15 - 0.15 * Curves.easeIn.transform((t - 0.23) / 0.09);
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const crimson = Color(0xFFE11D48);
    final bgColor = widget.isActive
        ? crimson.withValues(alpha: isDark ? 0.28 : 0.16)
        : crimson.withValues(alpha: isDark ? 0.14 : 0.09);
    final borderColor = crimson.withValues(alpha: widget.isActive ? 0.85 : 0.42);

    return Tooltip(
      message: 'التبرع الإلكتروني للمساجد',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('headerDonationButton'),
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(AppRadius.rPill),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 9.5 : 11,
              vertical: widget.compact ? 5 : 6,
            ),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppRadius.rPill),
              border: Border.all(color: borderColor, width: widget.isActive ? 1.5 : 1.1),
              boxShadow: [
                BoxShadow(
                  color: crimson.withValues(alpha: widget.isActive ? 0.26 : 0.12),
                  blurRadius: widget.isActive ? 10 : 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _beat,
                  builder: (context, child) {
                    final scale = _animationsAllowed ? _heartScale(_beat.value) : 1.0;
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Icon(
                    Icons.favorite_rounded,
                    color: const Color(0xFFEF4444),
                    size: widget.compact ? 15 : 17,
                  ),
                ),
                SizedBox(width: widget.compact ? 4 : 5),
                Text(
                  'التبرع',
                  style: AppTypography.font(
                    fontSize: widget.compact ? 11.5 : 12.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? const Color(0xFFFFB3C1) : const Color(0xFFBE123C),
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
