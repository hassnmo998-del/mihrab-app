import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/hijri_date_helper.dart';
import '../data/islamic_daily_moments_data.dart';

/// التاريخ التفاعلي أسفل عنوان «منصة محراب»:
/// ينتقل تلقائياً بين الهجري (تقويم أم القرى) والميلادي كل 7 ثوانٍ بخفة تامة،
/// وفي المناسبات الإسلامية الكبرى يضيف سطراً ثالثاً بلونٍ ذهبي يتناوب معهما طوال النهار،
/// ويتحدّث فوراً عند العودة للتطبيق (تجنّباً لبقاء تاريخ اليوم السابق بعد منتصف الليل).
class AppHeaderDateWidget extends StatefulWidget {
  final bool compact;

  /// اختياري للاختبارات لتثبيت تاريخ محدد ومعاينة سطر المناسبات الكبرى.
  final DateTime? nowOverride;

  const AppHeaderDateWidget({
    super.key,
    this.compact = false,
    this.nowOverride,
  });

  @override
  State<AppHeaderDateWidget> createState() => _AppHeaderDateWidgetState();
}

class _AppHeaderDateWidgetState extends State<AppHeaderDateWidget>
    with WidgetsBindingObserver {
  static const Duration _switchInterval = Duration(seconds: 7);

  /// 0 = هجري، 1 = ميلادي، 2 = المناسبة الكبرى (إن وُجدت اليوم).
  int _modeIndex = 0;
  Timer? _autoTimer;

  static bool get _timersAllowed =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  DateTime get _currentNow => (widget.nowOverride ?? DateTime.now()).toLocal();

  int _modeCount(DateTime now) =>
      IslamicDailyMoments.majorHeaderOccasionFor(now) != null ? 3 : 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startAutoSwitch();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {
        final count = _modeCount(_currentNow);
        if (_modeIndex >= count) _modeIndex = 0;
      });
      _startAutoSwitch();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _autoTimer?.cancel();
      _autoTimer = null;
    }
  }

  void _startAutoSwitch() {
    _autoTimer?.cancel();
    if (!_timersAllowed) return;
    _autoTimer = Timer.periodic(_switchInterval, (_) {
      if (!mounted) return;
      final count = _modeCount(_currentNow);
      setState(() => _modeIndex = (_modeIndex + 1) % count);
    });
  }

  void _toggleManually() {
    final count = _modeCount(_currentNow);
    setState(() => _modeIndex = (_modeIndex + 1) % count);
    _startAutoSwitch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final now = _currentNow;
    final occasion = IslamicDailyMoments.majorHeaderOccasionFor(now);
    final count = occasion != null ? 3 : 2;
    final safeIdx = _modeIndex % count;

    final bool isOccasion = safeIdx == 2 && occasion != null;
    final bool isHijri = safeIdx == 0;

    final String displayText;
    final String chipLabel;
    final Color badgeColor;
    final Color textColor;

    if (isOccasion) {
      final goldColor =
          isDark ? const Color(0xFFF6D378) : const Color(0xFFA16207);
      displayText = occasion.title;
      chipLabel = '✦';
      badgeColor = goldColor;
      textColor = goldColor;
    } else if (isHijri) {
      displayText = HijriDateHelper.formatHijri(now, includeSuffix: false);
      chipLabel = 'هـ';
      badgeColor = primary;
      textColor = isDark
          ? Colors.white.withValues(alpha: 0.90)
          : AppColors.lightTextPrimary.withValues(alpha: 0.86);
    } else {
      displayText = HijriDateHelper.formatGregorian(now, includeSuffix: false);
      chipLabel = 'م';
      badgeColor = isDark ? AppColors.goldBright : AppColors.goldDark;
      textColor = isDark
          ? Colors.white.withValues(alpha: 0.90)
          : AppColors.lightTextPrimary.withValues(alpha: 0.86);
    }

    return InkWell(
      key: const ValueKey('headerDateTap'),
      onTap: _toggleManually,
      borderRadius: BorderRadius.circular(8),
      child: Tooltip(
        message: occasion != null
            ? 'انقر للتبديل بين التاريخ الهجري والميلادي ومناسبة اليوم'
            : 'انقر للتبديل بين التقويم الهجري والميلادي',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 1.5, horizontal: 1.0),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.0, 0.25),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        )),
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    displayText,
                    key: ValueKey<String>(
                      '${isOccasion ? 'o' : (isHijri ? 'h' : 'g')}_$displayText',
                    ),
                    maxLines: 1,
                    softWrap: false,
                    style: AppTypography.font(
                      fontSize: widget.compact ? 11.2 : 13,
                      fontWeight: isOccasion ? FontWeight.w800 : FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: isDark ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: badgeColor.withValues(alpha: 0.38),
                      width: 0.7,
                    ),
                  ),
                  child: Text(
                    chipLabel,
                    style: AppTypography.font(
                      fontSize: 9.2,
                      fontWeight: FontWeight.bold,
                      color: badgeColor,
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
