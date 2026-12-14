import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/hijri_date_helper.dart';
import '../data/islamic_daily_moments_data.dart';
import '../presentation/widgets/mihrab_glass.dart';

/// نظام شاشة البداية الدائمة + شاشات الترحيب والمشاركة لأول فتحة بعد التحديث الجديد:
/// 1. عند أول فتحة على الإصدار الجديد فقط (`v2_welcome_seen_v1`):
///    - الشاشة الأولى: ترحيب مختصر بتطبيق محراب بحلّته الجديدة + زر «متابعة».
///    - الشاشة الثانية: دعوة راقية لمشاركة التطبيق كصدقة جارية (زر «مشاركة التطبيق» + زر «متابعة»).
/// 2. في كل فتحة تالية للتطبيق:
///    - شاشة كاملة زجاجية/ضبابية فوق التطبيق تكتب النص بحركة لوحة مفاتيح سريعة (Typewriter).
///    - يظهر زر «متابعة» بعد 3 ثوانٍ ليتمكّن المستخدم من قراءة الذكر أو الحدث بهدوء.
///    - في أيام الأحداث الإسلامية: أول فتحة في اليوم تعرض الحدث المختصر الموثوق،
///      وباقي الفتحات في اليوم نفسه (والأيام العادية) تعرض ذكراً مأثوراً مناسباً لفترة اليوم.
class StartupMomentsOverlay {
  StartupMomentsOverlay._();

  static const String v2WelcomeSeenKey = 'v2_welcome_seen_v1';
  static const String eventSeenDayKey = 'startup_event_seen_day_v1';
  static const String lastDhikrIdKey = 'startup_last_dhikr_id_v1';
  static const String shareUrl = 'https://hassnmo998-del.github.io/mihrab-app/';
  static const String shareMessage =
      'تطبيق محراب — القرآن الكريم، الأذكار، الأذان، المكتبة الشاملة وحلقات المساجد في مكانٍ واحد.\n'
      'حمّله الآن وشاركه كصدقةٍ جارية:\n$shareUrl';

  static OverlayEntry? _entry;
  static bool get isShowing => _entry != null;

  /// يُنادى مرة عند دخول [MainShell] (في الوضع العادي خارج الاختبارات).
  static Future<void> showOnLaunch(
    BuildContext context, {
    DateTime? now,
    VoidCallback? onClosed,
  }) async {
    if (_entry != null || !context.mounted) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final current = (now ?? DateTime.now()).toLocal();
    bool showV2Welcome = false;
    IslamicCalendarMoment? eventToShow;
    DailyDhikrMoment? dhikrToShow;

    try {
      final prefs = await SharedPreferences.getInstance();
      showV2Welcome = !(prefs.getBool(v2WelcomeSeenKey) ?? false);

      if (!showV2Welcome) {
        final todayKey = _dayKey(current);
        final seenEventDay = prefs.getString(eventSeenDayKey);
        final todayEvent = IslamicDailyMoments.startupEventFor(current);

        if (todayEvent != null && seenEventDay != todayKey) {
          eventToShow = todayEvent;
          await prefs.setString(eventSeenDayKey, todayKey);
        } else {
          final lastId = prefs.getString(lastDhikrIdKey);
          final picked = IslamicDailyMoments.pickDhikrFor(
            current,
            lastShownId: lastId,
          );
          dhikrToShow = picked;
          await prefs.setString(lastDhikrIdKey, picked.id);
        }
      }
    } catch (_) {
      dhikrToShow = IslamicDailyMoments.pickDhikrFor(current);
    }

    if (!context.mounted || _entry != null) return;

    late final OverlayEntry entry;
    void close() {
      entry.remove();
      _entry = null;
      onClosed?.call();
    }

    entry = OverlayEntry(
      builder: (_) => showV2Welcome
          ? _V2WelcomeShareFlow(
              onFinish: () async {
                try {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool(v2WelcomeSeenKey, true);
                } catch (_) {}
                close();
              },
            )
          : DailyMomentTypewriterOverlay(
              event: eventToShow,
              dhikr: dhikrToShow,
              now: current,
              onContinue: close,
            ),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @visibleForTesting
  static void dismissForTest() {
    _entry?.remove();
    _entry = null;
  }
}

/// شاشة الترحيب بالإصدار الجديد (صفحتان: ترحيب بالحلة الجديدة + مشاركة التطبيق كصدقة جارية).
class _V2WelcomeShareFlow extends StatefulWidget {
  final VoidCallback onFinish;

  const _V2WelcomeShareFlow({required this.onFinish});

  @override
  State<_V2WelcomeShareFlow> createState() => _V2WelcomeShareFlowState();
}

class _V2WelcomeShareFlowState extends State<_V2WelcomeShareFlow> {
  int _step = 0; // 0 = ترحيب، 1 = مشاركة
  bool _sharedNotice = false;

  Future<void> _shareApp() async {
    try {
      await Share.share(
        StartupMomentsOverlay.shareMessage,
        subject: 'تطبيق محراب',
      );
    } catch (_) {
      // احتياطي لأنظمة قد لا تدعم نافذة المشاركة
      try {
        await Clipboard.setData(
          const ClipboardData(text: StartupMomentsOverlay.shareMessage),
        );
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _sharedNotice = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final gold = isDark ? const Color(0xFFF6D378) : const Color(0xFFB47812);
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Material(
      key: const ValueKey('v2WelcomeOverlay'),
      type: MaterialType.transparency,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          fit: StackFit.expand,
          children: [
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: ColoredBox(
                color: (isDark ? Colors.black : const Color(0xFF1A120E))
                    .withValues(alpha: isDark ? 0.68 : 0.45),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                      decoration: BoxDecoration(
                        color: MihrabGlass.cardFill(context, highlighted: true)
                            .withValues(alpha: isDark ? 0.92 : 0.96),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: MihrabGlass.glowingBorder(context, highlighted: true),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: isDark ? 0.28 : 0.20),
                            blurRadius: 34,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _step == 0
                            ? _buildWelcomePage(
                                primary: primary,
                                gold: gold,
                                isDark: isDark,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              )
                            : _buildSharePage(
                                primary: primary,
                                gold: gold,
                                isDark: isDark,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomePage({
    required Color primary,
    required Color gold,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      key: const ValueKey('v2WelcomeStep0'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 68,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                primary.withValues(alpha: 0.28),
                gold.withValues(alpha: 0.18),
              ],
            ),
            border: Border.all(color: primary.withValues(alpha: 0.65), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.32),
                blurRadius: 22,
              ),
            ],
          ),
          child: Icon(Icons.mosque_rounded, size: 34, color: primary),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: gold.withValues(alpha: isDark ? 0.16 : 0.12),
            borderRadius: BorderRadius.circular(AppRadius.rPill),
            border: Border.all(color: gold.withValues(alpha: 0.45)),
          ),
          child: Text(
            'الإصدار الجديد',
            style: AppTypography.font(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: gold,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'أهلاً بك في مِحْرَاب بحلّته الجديدة',
          textAlign: TextAlign.center,
          style: AppTypography.font(
            fontSize: 21,
            fontWeight: FontWeight.w900,
            height: 1.35,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'جدّدنا تصميم التطبيق بالكامل بتجربةٍ أهدأ وأوضح وأسرع؛ لتكون تلاوتك وأذكارك ومواقيت صلاتك وحلقات المسجد أقرب وأجمل من أي وقتٍ مضى.',
          textAlign: TextAlign.center,
          style: AppTypography.font(
            fontSize: 14.2,
            height: 1.7,
            color: textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey('v2WelcomeNextBtn'),
            onPressed: () => setState(() => _step = 1),
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: const StadiumBorder(),
            ),
            child: Text(
              'متابعة',
              style: AppTypography.font(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSharePage({
    required Color primary,
    required Color gold,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      key: const ValueKey('v2WelcomeStep1'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 68,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                gold.withValues(alpha: 0.26),
                primary.withValues(alpha: 0.22),
              ],
            ),
            border: Border.all(color: gold.withValues(alpha: 0.65), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: gold.withValues(alpha: 0.28),
                blurRadius: 22,
              ),
            ],
          ),
          child: Icon(Icons.volunteer_activism_rounded, size: 32, color: gold),
        ),
        const SizedBox(height: 16),
        Text(
          'الدالّ على الخير كفاعله',
          textAlign: TextAlign.center,
          style: AppTypography.font(
            fontSize: 20.5,
            fontWeight: FontWeight.w900,
            height: 1.35,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'إن وجدتَ في محراب نفعاً لك أو لمسجدك، فشاركه مع أهلك وأحبابك؛ فلعلّ آيةً يُتلى بها أو ذكراً يُردَّد أو صلاةً يُنبَّه لها يكون لك مثل أجرها صدقةً جارية.',
          textAlign: TextAlign.center,
          style: AppTypography.font(
            fontSize: 14.2,
            height: 1.72,
            color: textSecondary,
          ),
        ),
        if (_sharedNotice) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(AppRadius.rPill),
            ),
            child: Text(
              'جزاك الله خيراً على نشر الخير',
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF10B981),
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const ValueKey('v2WelcomeShareBtn'),
            onPressed: _shareApp,
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.share_rounded, size: 19),
            label: Text(
              'مشاركة التطبيق',
              style: AppTypography.font(
                fontSize: 14.8,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            key: const ValueKey('v2WelcomeContinueBtn'),
            onPressed: widget.onFinish,
            style: OutlinedButton.styleFrom(
              foregroundColor: textPrimary,
              side: BorderSide(color: primary.withValues(alpha: isDark ? 0.40 : 0.30)),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: const StadiumBorder(),
            ),
            child: Text(
              'متابعة إلى التطبيق',
              style: AppTypography.font(
                fontSize: 14.2,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// شاشة البداية اليومية الضبابية بحركة الكتابة السريعة (Typewriter) وزر المتابعة بعد 3 ثوانٍ.
class DailyMomentTypewriterOverlay extends StatefulWidget {
  final IslamicCalendarMoment? event;
  final DailyDhikrMoment? dhikr;
  final DateTime now;
  final VoidCallback onContinue;
  final Duration buttonDelay;
  final Duration charInterval;

  const DailyMomentTypewriterOverlay({
    super.key,
    this.event,
    this.dhikr,
    required this.now,
    required this.onContinue,
    this.buttonDelay = const Duration(seconds: 3),
    this.charInterval = const Duration(milliseconds: 24),
  });

  @override
  State<DailyMomentTypewriterOverlay> createState() =>
      _DailyMomentTypewriterOverlayState();
}

class _DailyMomentTypewriterOverlayState
    extends State<DailyMomentTypewriterOverlay> {
  Timer? _typeTimer;
  Timer? _buttonTimer;
  int _revealedChars = 0;
  bool _canContinue = false;

  late final String _fullText;
  late final String _badgeLabel;
  late final String _headline;
  late final String _sourceLabel;
  late final bool _isEvent;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    if (event != null) {
      _isEvent = true;
      _badgeLabel = HijriDateHelper.formatHijri(widget.now);
      _headline = event.title;
      _fullText = '${event.body}\n\n${event.guidance}';
      _sourceLabel = event.source;
    } else {
      _isEvent = false;
      final d = widget.dhikr ?? IslamicDailyMoments.pickDhikrFor(widget.now);
      _badgeLabel = d.period.arabicTitle;
      _headline = d.promptLabel;
      _fullText = d.text;
      _sourceLabel = d.source;
    }

    _startTyping();
    _buttonTimer = Timer(widget.buttonDelay, () {
      if (mounted) setState(() => _canContinue = true);
    });
  }

  void _startTyping() {
    if (_fullText.isEmpty) {
      _revealedChars = 0;
      return;
    }
    // حركة كتابة سريعة ولطيفة (حرفان كل نبضة للنصوص الطويلة، وحرف واحد للقصيرة)
    final charsPerTick = _fullText.length > 130 ? 2 : 1;
    final inTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    final interval = inTest ? const Duration(milliseconds: 10) : widget.charInterval;

    _typeTimer = Timer.periodic(interval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _revealedChars = (_revealedChars + charsPerTick).clamp(0, _fullText.length);
      });
      if (_revealedChars >= _fullText.length) {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    _buttonTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final accent = _isEvent
        ? (isDark ? const Color(0xFFF6D378) : const Color(0xFFB47812))
        : primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final visibleText = _fullText.substring(0, _revealedChars);
    final isTyping = _revealedChars < _fullText.length;

    return Material(
      key: const ValueKey('dailyMomentOverlay'),
      type: MaterialType.transparency,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ضبابية كاملة تُخفي ما خلفها بهدوء وتُبقي روح التطبيق ظاهرة
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: ColoredBox(
                color: (isDark ? Colors.black : const Color(0xFF1A120E))
                    .withValues(alpha: isDark ? 0.66 : 0.44),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                      decoration: BoxDecoration(
                        color: MihrabGlass.cardFill(context, highlighted: true)
                            .withValues(alpha: isDark ? 0.90 : 0.95),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: accent.withValues(alpha: isDark ? 0.68 : 0.50),
                          width: 1.35,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: isDark ? 0.25 : 0.16),
                            blurRadius: 34,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // شارة الفترة أو التاريخ الهجري
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: isDark ? 0.18 : 0.11),
                              borderRadius: BorderRadius.circular(AppRadius.rPill),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.42),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isEvent
                                      ? Icons.auto_awesome_rounded
                                      : Icons.wb_twilight_rounded,
                                  size: 14.5,
                                  color: accent,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    _badgeLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 11.8,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // العنوان («قُل الآن» أو عنوان الحدث)
                          Text(
                            _headline,
                            key: const ValueKey('dailyMomentHeadline'),
                            textAlign: TextAlign.center,
                            style: AppTypography.font(
                              fontSize: _isEvent ? 19.5 : 16,
                              fontWeight: FontWeight.w900,
                              color: _isEvent ? textPrimary : accent,
                            ),
                          ),

                          const SizedBox(height: 16),

                          // نص الذكر أو الحدث بحركة الكتابة السريعة مع حجز الارتفاع لمنع الاهتزاز
                          Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              Opacity(
                                opacity: 0.0,
                                child: Text(
                                  _fullText,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.font(
                                    fontSize: _isEvent ? 15.5 : 18.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.85,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                isTyping ? '$visibleText|' : visibleText,
                                key: const ValueKey('dailyMomentBody'),
                                textAlign: TextAlign.center,
                                style: AppTypography.font(
                                  fontSize: _isEvent ? 15.5 : 18.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.85,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // التخريج / المصدر الموثوق
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 280),
                            opacity: isTyping ? 0.55 : 0.95,
                            child: Text(
                              _sourceLabel,
                              textAlign: TextAlign.center,
                              style: AppTypography.font(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w700,
                                color: textSecondary,
                              ),
                            ),
                          ),

                          const SizedBox(height: 22),

                          // زر المتابعة — يظهر بنعومة بعد 3 ثوانٍ
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            switchInCurve: Curves.easeOutCubic,
                            child: _canContinue
                                ? SizedBox(
                                    key: const ValueKey('dailyMomentContinueWrap'),
                                    width: double.infinity,
                                    child: FilledButton(
                                      key: const ValueKey('dailyMomentContinueBtn'),
                                      onPressed: widget.onContinue,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: primary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(
                                        'متابعة إلى التطبيق',
                                        style: AppTypography.font(
                                          fontSize: 14.8,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  )
                                : SizedBox(
                                    key: const ValueKey('dailyMomentWaitingWrap'),
                                    height: 48,
                                    child: Center(
                                      child: SizedBox(
                                        width: 110,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(AppRadius.rPill),
                                          child: LinearProgressIndicator(
                                            minHeight: 3.5,
                                            backgroundColor: accent.withValues(alpha: 0.16),
                                            color: accent.withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
