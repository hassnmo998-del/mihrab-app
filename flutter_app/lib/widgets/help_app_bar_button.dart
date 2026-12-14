import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../screens/help/help_center_screen.dart';
import '../services/help_state.dart';

/// زر «؟» في أعلى التطبيق بجانب اسم المنصة:
/// يضيء بشكل لطيف ومستمر لتحفيز النقر عليه، ويقوى وميضه قبل أول فتح لشاشة التعلّم.
/// (تنبيه ردود المطوّر يظهر حصراً فوق أيقونة الإعدادات في الهيدر، لا هنا.)
/// الحركة معطّلة في الاختبارات كي لا تُبقي إطاراً لا ينتهي.
class HelpAppBarButton extends StatefulWidget {
  final ButtonStyle? style;

  /// مفتاح يقرأ منه نافذة التعريف موضع الزر لتُظلِّل حوله.
  final GlobalKey? anchorKey;

  /// وضع مدمج لشريط الهاتف لإعطاء التاريخ أوسع مساحة ممكنة.
  final bool compact;

  const HelpAppBarButton({
    super.key,
    this.style,
    this.anchorKey,
    this.compact = false,
  });

  @override
  State<HelpAppBarButton> createState() => _HelpAppBarButtonState();
}

class _HelpAppBarButtonState extends State<HelpAppBarButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  static bool get _animationsAllowed =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    HelpState.instance.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    HelpState.instance.removeListener(_sync);
    _pulse.dispose();
    super.dispose();
  }

  void _sync() {
    if (!mounted) return;
    if (_animationsAllowed && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!_animationsAllowed && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
    setState(() {});
  }

  void _open() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HelpCenterScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = HelpState.instance;
    final strongPulse = state.shouldPulse;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_pulse.value);
        final glowColor = strongPulse ? primary : const Color(0xFFF59E0B);
        final haloAlpha = strongPulse
            ? (0.12 + 0.24 * t)
            : (isDark ? 0.09 + 0.12 * t : 0.08 + 0.11 * t);
        final shadowAlpha = strongPulse ? (0.45 * t) : (0.26 * t);

        final boxSize = widget.compact ? 26.0 : 30.0;
        final haloSize = widget.compact ? 24.0 : 28.0;

        return SizedBox(
          width: boxSize,
          height: boxSize,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: haloSize,
                height: haloSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: glowColor.withValues(alpha: haloAlpha),
                  border: Border.all(
                    color: glowColor.withValues(alpha: 0.28 + 0.34 * t),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: glowColor.withValues(alpha: shadowAlpha),
                      blurRadius: strongPulse ? 10 * t : 8 * t,
                      spreadRadius: strongPulse ? 1.4 * t : 0.6 * t,
                    ),
                  ],
                ),
              ),
              IconButton(
                key: widget.anchorKey,
                style: (widget.style ?? const ButtonStyle()).copyWith(
                  minimumSize: WidgetStatePropertyAll(Size(boxSize, boxSize)),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                padding: EdgeInsets.zero,
                constraints: BoxConstraints.tightFor(width: boxSize, height: boxSize),
                tooltip: 'تعلّم استخدام التطبيق',
                icon: Icon(
                  Icons.help_outline_rounded,
                  size: widget.compact ? 16.5 : 19,
                  color: strongPulse
                      ? primary
                      : (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)),
                ),
                onPressed: _open,
              ),
            ],
          ),
        );
      },
    );
  }
}
