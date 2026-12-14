import 'dart:async';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/arabic_time.dart';
import '../../../models/prayer_calculation_settings.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/adhan_service.dart';
import '../dialogs/prayer_settings_dialog.dart';
import 'adhan_activation_floating_banner.dart';
import 'adhan_audio_card.dart';
import 'sky_day_strip.dart';

/// شاشة الأذان ومواقيت الصلاة وبوصلة القبلة بالتصميم الجديد:
/// 1) سماء اللحظة الحقيقية + تدرّج حالة النهار مباشرة على خلفية الشاشة بلا كرت، وتحتها العدّاد.
/// 2) شبكة الصلوات الستة ملتصقة بالشاشة بفواصل أنيقة وأيقونات متجهة ملوّنة لكل وقت صلاة.
/// 3) بطاقة المؤذن الزجاجية ومُضمَّن داخلها الموقع وإعدادات المواقيت بلا حشو.
/// 4) بطاقة صلاحيات هادئة متناسقة مع الثيم عند الحاجة فقط.
/// 5) بوصلة القبلة الدقيقة بلا كرت ملتصقة بأسفل الشاشة بنصوص واضحة ومفهومة.
class PrayerTimesQiblaView extends StatefulWidget {
  final bool isDark;

  /// مسافة سفلية لحساب الشريط السفلي العائم على الهاتف.
  final double bottomPadding;

  const PrayerTimesQiblaView({
    super.key,
    this.isDark = false,
    this.bottomPadding = 24,
  });

  @override
  State<PrayerTimesQiblaView> createState() => _PrayerTimesQiblaViewState();
}

class _PrayerTimesQiblaViewState extends State<PrayerTimesQiblaView> {
  Position? _currentPosition;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();
  bool _isLocatingGps = false;

  // حالة مستشعر البوصلة
  StreamSubscription<CompassEvent>? _compassSub;
  double? _deviceHeading;
  bool _wasAligned = false;

  static const double _meccaLat = 21.4225;
  static const double _meccaLng = 39.8262;
  static const double _aqsaLat = 31.7761;
  static const double _aqsaLng = 35.2358;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    AdhanService.instance.init();
    _fetchLocation();
    if (_isMobile) {
      _initCompass();
    }
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  void _initCompass() {
    try {
      final events = FlutterCompass.events;
      if (events != null) {
        _compassSub = events.listen((event) {
          if (mounted && event.heading != null) {
            final h = (event.heading! + 360.0) % 360.0;
            setState(() => _deviceHeading = h);
            _checkAlignment(h);
          }
        });
      }
    } catch (_) {}
  }

  void _checkAlignment(double currentHeading) {
    final double userLat =
        _currentPosition?.latitude ?? AdhanService.instance.latitude;
    final double userLng =
        _currentPosition?.longitude ?? AdhanService.instance.longitude;
    final double qiblaBearing = _calculateQiblaBearing(userLat, userLng);
    final diff = ((qiblaBearing - currentHeading).abs() % 360);
    final isAligned = diff <= 4.0 || diff >= 356.0;

    if (isAligned && !_wasAligned) {
      HapticFeedback.heavyImpact();
      _wasAligned = true;
    } else if (!isAligned) {
      _wasAligned = false;
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _compassSub?.cancel();
    super.dispose();
  }

  Future<void> _fetchLocation({bool userInitiated = false}) async {
    if (!userInitiated && !AdhanService.instance.isGpsLocation) {
      return;
    }
    setState(() => _isLocatingGps = true);
    try {
      final success = await AdhanService.instance.setLocationToGps();
      if (mounted) {
        if (success) {
          setState(() {
            _currentPosition = Position(
              longitude: AdhanService.instance.longitude,
              latitude: AdhanService.instance.latitude,
              timestamp: DateTime.now(),
              accuracy: 0,
              altitude: 0,
              altitudeAccuracy: 0,
              heading: 0,
              headingAccuracy: 0,
              speed: 0,
              speedAccuracy: 0,
            );
          });
          if (userInitiated) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'تم تحديث موقعك (${AdhanService.instance.cityName}) والمواقيت بنجاح',
                  style: AppTypography.font(fontSize: 12.5, color: Colors.white),
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else if (userInitiated) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'تعذّر تحديد الموقع، تأكد من تشغيل خدمة الموقع ومنح الإذن للتطبيق',
                style: AppTypography.font(fontSize: 12.5, color: Colors.white),
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLocatingGps = false);
    }
  }

  double _calculateQiblaBearing(double lat, double lng) {
    final lat1 = lat * (math.pi / 180.0);
    final lng1 = lng * (math.pi / 180.0);
    final lat2 = _meccaLat * (math.pi / 180.0);
    final lng2 = _meccaLng * (math.pi / 180.0);

    final dLng = lng2 - lng1;
    final y = math.sin(dLng) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);

    final initialBearing = math.atan2(y, x);
    return (initialBearing * (180.0 / math.pi) + 360.0) % 360.0;
  }

  String _formatRemaining(Duration d, {required bool iqamaPhase}) {
    final safe = d.isNegative ? Duration.zero : d;
    if (iqamaPhase) {
      final mm = safe.inMinutes.toString().padLeft(2, '0');
      final ss = (safe.inSeconds % 60).toString().padLeft(2, '0');
      return '$mm:$ss';
    }
    final hh = safe.inHours.toString().padLeft(2, '0');
    final mm = (safe.inMinutes % 60).toString().padLeft(2, '0');
    final ss = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  _PrayerVisualType _prayerTypeOf(String name) {
    if (name.contains('الفجر')) return _PrayerVisualType.fajr;
    if (name.contains('الشروق')) return _PrayerVisualType.sunrise;
    if (name.contains('الظهر')) return _PrayerVisualType.dhuhr;
    if (name.contains('العصر')) return _PrayerVisualType.asr;
    if (name.contains('المغرب')) return _PrayerVisualType.maghrib;
    return _PrayerVisualType.isha;
  }

  /// ألوان التدرّج الجوي لحالة النهار الحالية (مستخلصة من ارتفاع الشمس الفعلي).
  BoxDecoration _dayMoodBackdrop(
    BuildContext context, {
    required bool isDark,
    required bool isIqamaPhase,
    required SkySnapshot? sky,
  }) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final primary = Theme.of(context).colorScheme.primary;

    Color topAtmosphere;
    Color midAtmosphere;

    if (sky != null) {
      final (skyTop, skyHorizon) = SkyPainter.skyColors(sky.sunAltitude);
      topAtmosphere = isIqamaPhase
          ? Color.lerp(skyHorizon, const Color(0xFFEA580C), 0.35)!
          : skyHorizon;
      midAtmosphere = isIqamaPhase
          ? Color.lerp(skyTop, const Color(0xFFC2410C), 0.25)!
          : skyTop;
    } else {
      topAtmosphere = isIqamaPhase ? const Color(0xFFEA580C) : primary;
      midAtmosphere = topAtmosphere;
    }

    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.alphaBlend(
            topAtmosphere.withValues(alpha: isDark ? 0.44 : 0.30),
            bg,
          ),
          Color.alphaBlend(
            midAtmosphere.withValues(alpha: isDark ? 0.22 : 0.14),
            bg,
          ),
          Color.alphaBlend(
            midAtmosphere.withValues(alpha: isDark ? 0.06 : 0.04),
            bg,
          ),
          bg,
        ],
        stops: const [0.0, 0.45, 0.78, 1.0],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    final schedule = AdhanService.instance.calculateTodaySchedule(forDate: _now);
    final prayerState = AdhanService.instance.getCurrentPrayerState();
    final isIqamaPhase =
        prayerState.phase == PrayerCountdownPhase.betweenAdhanAndIqama;

    final double userLat =
        _currentPosition?.latitude ?? AdhanService.instance.latitude;
    final double userLng =
        _currentPosition?.longitude ?? AdhanService.instance.longitude;
    final double qiblaBearing = _calculateQiblaBearing(userLat, userLng);

    DateTime? scheduleTime(String name) => schedule
        .where((p) => p['name'] == name)
        .map((p) => p['time'] as DateTime)
        .firstOrNull;
    final sunrise = scheduleTime('الشروق');
    final sunset = scheduleTime('المغرب');
    final SkySnapshot? sky = (sunrise != null && sunset != null)
        ? SkySnapshot.compute(
            now: _now,
            latitude: AdhanService.instance.latitude,
            longitude: AdhanService.instance.longitude,
            sunrise: sunrise,
            sunset: sunset,
          )
        : null;

    final double distanceToMeccaKm =
        Geolocator.distanceBetween(userLat, userLng, _meccaLat, _meccaLng) /
        1000.0;
    final double distanceToAqsaKm =
        Geolocator.distanceBetween(userLat, userLng, _aqsaLat, _aqsaLng) /
        1000.0;

    final double activeHeading = _deviceHeading ?? 0.0;
    final double offsetToMecca = (qiblaBearing - activeHeading + 360.0) % 360.0;
    final bool isAligned = offsetToMecca <= 4.0 || offsetToMecca >= 356.0;
    final Color iqamaAccent = isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C);
    final Color heroAccent = isIqamaPhase ? iqamaAccent : primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1) سماء اللحظة الحقيقية + تدرّج حالة اليوم مباشرة على ظهر الشاشة بلا كرت + العدّاد
        Container(
          key: const ValueKey('prayerSkyHeroSection'),
          decoration: _dayMoodBackdrop(
            context,
            isDark: isDark,
            isIqamaPhase: isIqamaPhase,
            sky: sky,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sunrise != null && sunset != null)
                SkyDayStrip(
                  latitude: AdhanService.instance.latitude,
                  longitude: AdhanService.instance.longitude,
                  sunrise: sunrise,
                  sunset: sunset,
                  moonTextColor: isDark
                      ? Colors.white.withValues(alpha: 0.88)
                      : AppColors.lightTextPrimary.withValues(alpha: 0.86),
                ),

              // تنبيه مؤدب وهادئ عند صدح الأذان الحي فقط (بلا شريط أحمر صارخ)
              ValueListenableBuilder<String?>(
                valueListenable: AdhanService.instance.liveFiringPrayerNotifier,
                builder: (context, livePrayer, _) {
                  if (livePrayer == null) return const SizedBox.shrink();
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: _buildPoliteLiveAdhanBanner(
                          context,
                          livePrayer: livePrayer,
                          isDark: isDark,
                          accent: iqamaAccent,
                        ),
                      ),
                    ),
                  );
                },
              ),

              // العدّاد الرئيسي مباشرة على تدرّج حالة اليوم
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: MihrabGlass.cardFill(
                              context,
                              highlighted: isIqamaPhase,
                              tint: heroAccent,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: heroAccent.withValues(alpha: isDark ? 0.55 : 0.36),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _PrayerTimeVectorIcon(
                                type: _prayerTypeOf(
                                  isIqamaPhase
                                      ? prayerState.prayerName
                                      : prayerState.nextPrayerName,
                                ),
                                size: 18,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  isIqamaPhase
                                      ? 'حان الآن وقت أذان ${prayerState.prayerName}'
                                      : 'الصلاة القادمة: ${prayerState.nextPrayerName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 13.2,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _formatRemaining(
                            prayerState.remaining,
                            iqamaPhase: isIqamaPhase,
                          ),
                          textDirection: TextDirection.ltr,
                          style: AppTypography.font(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                            letterSpacing: 1.5,
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (isIqamaPhase) ...[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: iqamaAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                isIqamaPhase
                                    ? 'متبقي حتى إقامة صلاة ${prayerState.prayerName}'
                                    : 'متبقي حتى أذان ${prayerState.nextPrayerName}',
                                textAlign: TextAlign.center,
                                style: AppTypography.font(
                                  fontSize: 12.8,
                                  fontWeight: isIqamaPhase ? FontWeight.w700 : FontWeight.w600,
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.78)
                                      : AppColors.lightTextSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // باقي محتوى الشاشة متمركز بعرض مريح على الشاشات العريضة
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 2) شبكة الصلوات الستة ملتصقة بالشاشة بفواصل أنيقة وأيقونات ملوّنة
                  _buildAttachedPrayerGrid(
                    context,
                    schedule: schedule,
                    prayerState: prayerState,
                    isIqamaPhase: isIqamaPhase,
                    isDark: isDark,
                    primary: primary,
                    iqamaAccent: iqamaAccent,
                  ),
                  const SizedBox(height: 18),

                  // 3) بطاقة المؤذن الزجاجية ومُضمَّن داخلها الموقع وإعدادات المواقيت بلا حشو
                  AdhanAudioCard(
                    isDark: isDark,
                    margin: EdgeInsets.zero,
                    showLiveBanner: false,
                    locationFooter: _buildIntegratedLocationFooter(
                      context,
                      isDark: isDark,
                      primary: primary,
                    ),
                  ),

                  // 4) بطاقة صلاحيات هادئة بستايل التطبيق (تظهر عند الحاجة فقط)
                  AdhanActivationFloatingBanner(isDark: isDark),

                  // 5) بوصلة القبلة الدقيقة ملتصقة بالشاشة بلا كرت (على الهاتف)
                  if (_isMobile) ...[
                    const SizedBox(height: 22),
                    _buildSectionHairline(primary, isDark),
                    const SizedBox(height: 18),
                    _buildCardlessQiblaSection(
                      context,
                      isDark: isDark,
                      primary: primary,
                      qiblaBearing: qiblaBearing,
                      activeHeading: activeHeading,
                      offsetToMecca: offsetToMecca,
                      isAligned: isAligned,
                      distanceToMeccaKm: distanceToMeccaKm,
                      distanceToAqsaKm: distanceToAqsaKm,
                    ),
                  ],

                  SizedBox(height: widget.bottomPadding),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// شريط إسكات الأذان الحي بأسلوب مؤدب وهادئ متناسق مع الثيم.
  Widget _buildPoliteLiveAdhanBanner(
    BuildContext context, {
    required String livePrayer,
    required bool isDark,
    required Color accent,
  }) {
    return MihrabGlassCard(
      key: const ValueKey('liveAdhanPoliteBanner'),
      highlighted: true,
      tint: accent,
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.volume_up_rounded, color: accent, size: 19),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'يصدح الآن أذان $livePrayer',
                  style: AppTypography.font(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'اضغط خفض الصوت أو الزر لإيقافه',
                  style: AppTypography.font(
                    fontSize: 11.2,
                    color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            key: const ValueKey('silenceLiveAdhanButton'),
            onPressed: () => AdhanService.instance.silenceAdhan(),
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            icon: const Icon(Icons.volume_off_rounded, size: 16),
            label: Text(
              'إسكات الأذان',
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// شبكة الصلوات الستة ملتصقة مباشرة بالشاشة بفواصل ناعمة أنيقة وأيقونات ملوّنة.
  Widget _buildAttachedPrayerGrid(
    BuildContext context, {
    required List<Map<String, dynamic>> schedule,
    required CurrentPrayerState prayerState,
    required bool isIqamaPhase,
    required bool isDark,
    required Color primary,
    required Color iqamaAccent,
  }) {
    final dividerColor = primary.withValues(alpha: isDark ? 0.24 : 0.16);

    Widget buildCell(Map<String, dynamic> p) {
      final pTime = p['time'] as DateTime;
      final pName = p['name'] as String;
      final isCurrentIqama = isIqamaPhase && pName == prayerState.prayerName;
      final isNextAdhan = !isIqamaPhase &&
          (prayerState.nextPrayerName == pName ||
              prayerState.nextPrayerName.startsWith(pName));
      final isHighlighted = isCurrentIqama || isNextAdhan;
      final activeColor = isCurrentIqama ? iqamaAccent : primary;

      return AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        decoration: isHighlighted
            ? BoxDecoration(
                color: MihrabGlass.cardFill(
                  context,
                  highlighted: true,
                  tint: activeColor,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: activeColor.withValues(alpha: isDark ? 0.70 : 0.52),
                  width: 1.15,
                ),
              )
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PrayerTimeVectorIcon(
              type: _prayerTypeOf(pName),
              size: 26,
            ),
            const SizedBox(height: 6),
            Text(
              isCurrentIqama ? '$pName • إقامة' : pName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 13,
                fontWeight: isHighlighted ? FontWeight.w800 : FontWeight.w700,
                color: isHighlighted
                    ? (isDark ? Colors.white : activeColor)
                    : (isDark ? Colors.white.withValues(alpha: 0.90) : AppColors.lightTextPrimary),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              ArabicTime.clock(pTime),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: isHighlighted ? FontWeight.w800 : FontWeight.w600,
                color: isHighlighted
                    ? (isDark ? Colors.white.withValues(alpha: 0.92) : activeColor)
                    : (isDark ? Colors.white60 : AppColors.lightTextSecondary),
              ).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    Widget vLine() => Container(
          width: 1,
          height: 54,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                dividerColor.withValues(alpha: 0),
                dividerColor,
                dividerColor.withValues(alpha: 0),
              ],
            ),
          ),
        );

    Widget hLine() => Container(
          height: 1,
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                dividerColor.withValues(alpha: 0),
                dividerColor,
                dividerColor,
                dividerColor.withValues(alpha: 0),
              ],
              stops: const [0.0, 0.15, 0.85, 1.0],
            ),
          ),
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600 && schedule.length == 6;

        if (wide) {
          return Column(
            key: const ValueKey('prayerScheduleGrid'),
            children: [
              hLine(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    for (var i = 0; i < schedule.length; i++) ...[
                      if (i > 0) vLine(),
                      Expanded(child: buildCell(schedule[i])),
                    ],
                  ],
                ),
              ),
              hLine(),
            ],
          );
        }

        // على الهاتف: صفّان × 3 صلوات بفواصل ناعمة أنيقة ملتصقة بالشاشة
        final row1 = schedule.take(3).toList();
        final row2 = schedule.skip(3).take(3).toList();
        return Column(
          key: const ValueKey('prayerScheduleGrid'),
          children: [
            hLine(),
            Row(
              children: [
                for (var i = 0; i < row1.length; i++) ...[
                  if (i > 0) vLine(),
                  Expanded(child: buildCell(row1[i])),
                ],
              ],
            ),
            if (row2.isNotEmpty) ...[
              hLine(),
              Row(
                children: [
                  for (var i = 0; i < row2.length; i++) ...[
                    if (i > 0) vLine(),
                    Expanded(child: buildCell(row2[i])),
                  ],
                ],
              ),
            ],
            hLine(),
          ],
        );
      },
    );
  }

  /// شريط الموقع والإعدادات المُضمّن داخل بطاقة المؤذن (مختصر، واضح، بلا حشو، بكل الميزات).
  Widget _buildIntegratedLocationFooter(
    BuildContext context, {
    required bool isDark,
    required Color primary,
  }) {
    final service = AdhanService.instance;

    Widget actionSquare({
      required Key key,
      required String tooltip,
      required VoidCallback? onTap,
      required Widget child,
    }) {
      return Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(11),
            onTap: onTap,
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.12 : 0.07),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.34 : 0.24),
                  width: 0.9,
                ),
              ),
              child: child,
            ),
          ),
        ),
      );
    }

    return Padding(
      key: const ValueKey('integratedLocationRow'),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.location_on_rounded, size: 18, color: primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<String>(
                  valueListenable: service.cityNameNotifier,
                  builder: (context, cityName, _) {
                    return Text(
                      cityName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : AppColors.lightTextPrimary,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 1),
                ValueListenableBuilder<CalculationMethod>(
                  valueListenable: service.calculationMethodNotifier,
                  builder: (context, method, _) {
                    return ValueListenableBuilder<Map<String, int>>(
                      valueListenable: service.manualAdjustmentsNotifier,
                      builder: (context, adjustments, _) {
                        final hasAdj = adjustments.values.any((v) => v != 0);
                        final info = CalculationMethodInfo.getByMethod(method);
                        final label = hasAdj
                            ? '${info.titleAr} • تعديل يدوي'
                            : info.titleAr;
                        return Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontSize: 11.2,
                            color: isDark ? Colors.white60 : AppColors.lightTextSecondary,
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          actionSquare(
            key: const ValueKey('prayerGpsButton'),
            tooltip: 'تحديد موقعي تلقائياً (GPS)',
            onTap: _isLocatingGps ? null : () => _fetchLocation(userInitiated: true),
            child: _isLocatingGps
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: primary,
                    ),
                  )
                : Icon(Icons.my_location_rounded, size: 17, color: primary),
          ),
          const SizedBox(width: 7),
          actionSquare(
            key: const ValueKey('prayerSettingsButton'),
            tooltip: 'تغيير المدينة وإعدادات المواقيت',
            onTap: () => PrayerSettingsDialog.show(context, isDark: isDark),
            child: Icon(Icons.tune_rounded, size: 17, color: primary),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHairline(Color primary, bool isDark) {
    final c = primary.withValues(alpha: isDark ? 0.24 : 0.16);
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c.withValues(alpha: 0), c, c, c.withValues(alpha: 0)],
          stops: const [0.0, 0.2, 0.8, 1.0],
        ),
      ),
    );
  }

  /// بوصلة القبلة الدقيقة ملتصقة بالشاشة مباشرة بلا كرت وبنصوص واضحة ومفهومة.
  Widget _buildCardlessQiblaSection(
    BuildContext context, {
    required bool isDark,
    required Color primary,
    required double qiblaBearing,
    required double activeHeading,
    required double offsetToMecca,
    required bool isAligned,
    required double distanceToMeccaKm,
    required double distanceToAqsaKm,
  }) {
    final alignedColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final signedDelta = ((offsetToMecca + 180.0) % 360.0) - 180.0;
    final turnDegrees = signedDelta.abs().round();
    final String guidance = isAligned
        ? 'أنت باتجاه القبلة'
        : (signedDelta > 0
            ? 'أدر الهاتف لليمين $turnDegrees°'
            : 'أدر الهاتف لليسار $turnDegrees°');

    Widget statColumn(String label, String value) => Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.font(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.font(
                  fontSize: 11,
                  color: isDark ? Colors.white60 : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
        );

    Widget statSep() => Container(
          width: 1,
          height: 28,
          color: primary.withValues(alpha: isDark ? 0.22 : 0.16),
        );

    return Column(
      key: const ValueKey('cardlessQiblaSection'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'اتجاه القبلة',
          style: AppTypography.font(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 8),

        // توجيه واضح ومفهوم للمستخدم
        AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: (isAligned ? alignedColor : primary)
                .withValues(alpha: isDark ? 0.16 : 0.09),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (isAligned ? alignedColor : primary)
                  .withValues(alpha: isDark ? 0.50 : 0.34),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isAligned ? Icons.check_circle_rounded : Icons.explore_outlined,
                size: 16,
                color: isAligned ? alignedColor : primary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  guidance,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: isAligned
                        ? alignedColor
                        : (isDark ? Colors.white : AppColors.lightTextPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // قرص البوصلة الدقيق (مؤشر علوي ثابت + قرص متدرج بالدرجات + إبرة الكعبة المتجهة)
        SizedBox(
          width: 232,
          height: 238,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // علامة اتجاه أعلى الهاتف الثابتة
              Positioned(
                top: 0,
                child: CustomPaint(
                  size: const Size(16, 10),
                  painter: _TopPointerPainter(
                    color: isAligned ? alignedColor : primary,
                  ),
                ),
              ),
              // القرص الدوّار بتقسيمات الدرجات والاتجاهات العربية
              Positioned(
                top: 12,
                child: Transform.rotate(
                  angle: -activeHeading * (math.pi / 180.0),
                  child: CustomPaint(
                    size: const Size(220, 220),
                    painter: _PrecisionCompassDialPainter(
                      isDark: isDark,
                      primary: primary,
                      alignedColor: alignedColor,
                      isAligned: isAligned,
                      fontFamily: AppTypography.currentFontFamily,
                    ),
                  ),
                ),
              ),
              // إبرة القبلة المتجهة نحو الكعبة المشرفة
              Positioned(
                top: 12,
                child: Transform.rotate(
                  angle: offsetToMecca * (math.pi / 180.0),
                  child: CustomPaint(
                    size: const Size(220, 220),
                    painter: _QiblaNeedlePainter(
                      isDark: isDark,
                      accent: isAligned ? alignedColor : primary,
                      isAligned: isAligned,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3 أرقام واضحة ومرتّبة (زاوية القبلة، المسافة لمكة، المسافة للأقصى) بلا جملة المستشعر
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              statColumn('زاوية القبلة', '${qiblaBearing.toStringAsFixed(0)}°'),
              statSep(),
              statColumn('مكة المكرمة', '${distanceToMeccaKm.toStringAsFixed(0)} كم'),
              statSep(),
              statColumn('المسجد الأقصى', '${distanceToAqsaKm.toStringAsFixed(0)} كم'),
            ],
          ),
        ),
      ],
    );
  }
}

/// أنواع الأيقونات المتجهة الملوّنة للصلوات الستة حسب حالة السماء في وقت كل صلاة.
enum _PrayerVisualType { fajr, sunrise, dhuhr, asr, maghrib, isha }

class _PrayerTimeVectorIcon extends StatelessWidget {
  final _PrayerVisualType type;
  final double size;

  const _PrayerTimeVectorIcon({required this.type, this.size = 26});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PrayerTimeIconPainter(type)),
    );
  }
}

class _PrayerTimeIconPainter extends CustomPainter {
  final _PrayerVisualType type;

  const _PrayerTimeIconPainter(this.type);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);

    switch (type) {
      case _PrayerVisualType.fajr:
        // شفق الفجر: هلال مضيء فوق أفق بنفسجي وردي هادئ ونجمة صغيرة
        final horizonY = s * 0.78;
        final glowRect = Rect.fromCircle(center: Offset(s * 0.5, horizonY), radius: s * 0.42);
        canvas.drawOval(
          Rect.fromLTWH(s * 0.12, s * 0.56, s * 0.76, s * 0.28),
          Paint()
            ..shader = RadialGradient(
              colors: const [Color(0xFFF4A29E), Color(0x00A78BFA)],
            ).createShader(glowRect),
        );
        canvas.drawLine(
          Offset(s * 0.14, horizonY),
          Offset(s * 0.86, horizonY),
          Paint()
            ..color = const Color(0xFFC084FC)
            ..strokeWidth = s * 0.075
            ..strokeCap = StrokeCap.round,
        );
        _paintCrescent(
          canvas,
          Offset(s * 0.46, s * 0.36),
          s * 0.24,
          const Color(0xFF93C5FD),
          const Color(0xFF6366F1),
        );
        _paintStar(canvas, Offset(s * 0.74, s * 0.28), s * 0.085, const Color(0xFFFDE68A));

      case _PrayerVisualType.sunrise:
        // الشروق: شمس ذهبية دافئة تشرق فوق الأفق بأشعة ناعمة
        final horizonY = s * 0.72;
        final sunC = Offset(s * 0.5, horizonY);
        final sunR = s * 0.23;
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(0, 0, s, horizonY));
        _paintRays(canvas, sunC, sunR * 1.25, sunR * 1.65, 7, const Color(0xFFFBBF24), s * 0.07);
        canvas.drawCircle(
          sunC,
          sunR,
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0xFFFEF08A), Color(0xFFF97316)],
            ).createShader(Rect.fromCircle(center: sunC, radius: sunR)),
        );
        canvas.restore();
        canvas.drawLine(
          Offset(s * 0.12, horizonY + s * 0.03),
          Offset(s * 0.88, horizonY + s * 0.03),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFFB923C), Color(0xFFF59E0B), Color(0xFFFB923C)],
            ).createShader(Rect.fromLTWH(0, horizonY, s, 4))
            ..strokeWidth = s * 0.08
            ..strokeCap = StrokeCap.round,
        );

      case _PrayerVisualType.dhuhr:
        // الظهر: شمس ساطعة كاملة في كبد السماء
        final sunR = s * 0.24;
        canvas.drawCircle(
          c,
          s * 0.44,
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0x55FACC15), Color(0x00FACC15)],
            ).createShader(Rect.fromCircle(center: c, radius: s * 0.44)),
        );
        _paintRays(canvas, c, sunR * 1.32, sunR * 1.72, 8, const Color(0xFFF59E0B), s * 0.072);
        canvas.drawCircle(
          c,
          sunR,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.25, -0.25),
              colors: [Color(0xFFFEF9C3), Color(0xFFFACC15), Color(0xFFF59E0B)],
            ).createShader(Rect.fromCircle(center: c, radius: sunR)),
        );

      case _PrayerVisualType.asr:
        // العصر: شمس دافئة مائلة مع غيمة ناعمة مضيئة
        final sunC = Offset(s * 0.62, s * 0.36);
        final sunR = s * 0.20;
        _paintRays(canvas, sunC, sunR * 1.28, sunR * 1.62, 8, const Color(0xFFFB923C), s * 0.062);
        canvas.drawCircle(
          sunC,
          sunR,
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0xFFFDE68A), Color(0xFFEA580C)],
            ).createShader(Rect.fromCircle(center: sunC, radius: sunR)),
        );
        final cloud = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(s * 0.14, s * 0.50, s * 0.62, s * 0.26),
              Radius.circular(s * 0.14),
            ),
          )
          ..addOval(Rect.fromCircle(center: Offset(s * 0.36, s * 0.50), radius: s * 0.16))
          ..addOval(Rect.fromCircle(center: Offset(s * 0.54, s * 0.54), radius: s * 0.13));
        canvas.drawPath(
          cloud,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFE0F2FE), Color(0xFF7DD3FC)],
            ).createShader(Rect.fromLTWH(0, s * 0.34, s, s * 0.45)),
        );

      case _PrayerVisualType.maghrib:
        // المغرب: قرص غروب برتقالي-قرمزي ينحدر نحو الأفق
        final horizonY = s * 0.72;
        final sunC = Offset(s * 0.5, horizonY + s * 0.02);
        final sunR = s * 0.24;
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(0, 0, s, horizonY));
        canvas.drawCircle(
          sunC,
          s * 0.42,
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0x55FB7185), Color(0x00F97316)],
            ).createShader(Rect.fromCircle(center: sunC, radius: s * 0.42)),
        );
        canvas.drawCircle(
          sunC,
          sunR,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFBBF24), Color(0xFFEA580C), Color(0xFFDC2626)],
            ).createShader(Rect.fromCircle(center: sunC, radius: sunR)),
        );
        canvas.restore();
        canvas.drawLine(
          Offset(s * 0.12, horizonY + s * 0.03),
          Offset(s * 0.88, horizonY + s * 0.03),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF7C3AED), Color(0xFFEA580C), Color(0xFF7C3AED)],
            ).createShader(Rect.fromLTWH(0, horizonY, s, 4))
            ..strokeWidth = s * 0.08
            ..strokeCap = StrokeCap.round,
        );

      case _PrayerVisualType.isha:
        // العشاء: هلال ليلي نيلي-فضي مع نجمتين لامعتين
        _paintCrescent(
          canvas,
          Offset(s * 0.44, s * 0.52),
          s * 0.30,
          const Color(0xFFFDE68A),
          const Color(0xFF818CF8),
        );
        _paintStar(canvas, Offset(s * 0.74, s * 0.28), s * 0.10, const Color(0xFFFEF08A));
        _paintStar(canvas, Offset(s * 0.80, s * 0.56), s * 0.068, const Color(0xFFC7D2FE));
    }
  }

  void _paintRays(Canvas canvas, Offset center, double innerR, double outerR, int count, Color color, double strokeW) {
    final p = Paint()
      ..color = color
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final a = (i * 2 * math.pi / count) - math.pi / 2;
      canvas.drawLine(
        Offset(center.dx + innerR * math.cos(a), center.dy + innerR * math.sin(a)),
        Offset(center.dx + outerR * math.cos(a), center.dy + outerR * math.sin(a)),
        p,
      );
    }
  }

  void _paintCrescent(Canvas canvas, Offset center, double r, Color c1, Color c2) {
    final full = Path()..addOval(Rect.fromCircle(center: center, radius: r));
    final cut = Path()
      ..addOval(Rect.fromCircle(center: Offset(center.dx + r * 0.44, center.dy - r * 0.20), radius: r * 0.84));
    final crescent = Path.combine(PathOperation.difference, full, cut);
    canvas.drawPath(
      crescent,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
  }

  void _paintStar(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PrayerTimeIconPainter old) => old.type != type;
}

/// مؤشر أعلى الهاتف الثابت فوق قرص البوصلة.
class _TopPointerPainter extends CustomPainter {
  final Color color;

  const _TopPointerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TopPointerPainter old) => old.color != color;
}

/// قرص بوصلة دقيق بتقسيمات 72 درجة ونجمة هندسية خفيفة واتجاهات عربية صافية.
class _PrecisionCompassDialPainter extends CustomPainter {
  final bool isDark;
  final Color primary;
  final Color alignedColor;
  final bool isAligned;
  final String fontFamily;

  const _PrecisionCompassDialPainter({
    required this.isDark,
    required this.primary,
    required this.alignedColor,
    required this.isAligned,
    required this.fontFamily,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final ringAccent = isAligned ? alignedColor : primary;

    // خلفية دائرية زجاجية ناعمة بلا حواف ثقيلة
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            ringAccent.withValues(alpha: isDark ? 0.10 : 0.05),
            ringAccent.withValues(alpha: isDark ? 0.03 : 0.015),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // الحلقة الخارجية
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isAligned ? 2.0 : 1.3
        ..color = ringAccent.withValues(alpha: isAligned ? 0.85 : (isDark ? 0.42 : 0.30)),
    );

    // الحلقة الداخلية الدقيقة
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = ringAccent.withValues(alpha: isDark ? 0.20 : 0.15),
    );

    // خطوط تقاطع هندسية خافتة جداً
    final crossPaint = Paint()
      ..color = ringAccent.withValues(alpha: isDark ? 0.12 : 0.09)
      ..strokeWidth = 0.8;
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(
        Offset(c.dx + r * 0.56 * math.cos(a), c.dy + r * 0.56 * math.sin(a)),
        Offset(c.dx - r * 0.56 * math.cos(a), c.dy - r * 0.56 * math.sin(a)),
        crossPaint,
      );
    }

    // 72 تدريجة دقيقة كل 5 درجات
    for (var i = 0; i < 72; i++) {
      final deg = i * 5;
      final a = (deg - 90) * math.pi / 180.0;
      final isCardinal = deg % 90 == 0;
      final isMajor = deg % 30 == 0;
      final tickLen = isCardinal ? 11.0 : (isMajor ? 7.5 : 4.2);
      final inner = r - tickLen - 3;
      final outer = r - 3;
      final p = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = isCardinal ? 2.0 : (isMajor ? 1.3 : 0.85)
        ..color = deg == 0
            ? const Color(0xFFEF4444)
            : ringAccent.withValues(
                alpha: isCardinal ? 0.75 : (isMajor ? 0.48 : 0.24),
              );
      canvas.drawLine(
        Offset(c.dx + inner * math.cos(a), c.dy + inner * math.sin(a)),
        Offset(c.dx + outer * math.cos(a), c.dy + outer * math.sin(a)),
        p,
      );
    }

    // الاتجاهات الأربعة بالعربية الصافية
    void paintDir(String text, double angleDeg, Color color, {bool bold = false}) {
      final a = (angleDeg - 90) * math.pi / 180.0;
      final pos = Offset(
        c.dx + (r - 27) * math.cos(a),
        c.dy + (r - 27) * math.sin(a),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: bold ? 11.5 : 10.5,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
            color: color,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    final dimLabel = isDark ? Colors.white60 : AppColors.lightTextSecondary;
    paintDir('شمال', 0, const Color(0xFFEF4444), bold: true);
    paintDir('شرق', 90, dimLabel);
    paintDir('جنوب', 180, dimLabel);
    paintDir('غرب', 270, dimLabel);
  }

  @override
  bool shouldRepaint(covariant _PrecisionCompassDialPainter old) =>
      old.isDark != isDark ||
      old.primary != primary ||
      old.isAligned != isAligned ||
      old.fontFamily != fontFamily;
}

/// إبرة القبلة المتجهة بشارة الكعبة المرسومة برمجياً (بلا إيموجي).
class _QiblaNeedlePainter extends CustomPainter {
  final bool isDark;
  final Color accent;
  final bool isAligned;

  const _QiblaNeedlePainter({
    required this.isDark,
    required this.accent,
    required this.isAligned,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // جسم الإبرة المدبّبة نحو القبلة
    final needleTipY = c.dy - r * 0.56;
    final needle = Path()
      ..moveTo(c.dx, needleTipY)
      ..lineTo(c.dx + 4.5, c.dy)
      ..lineTo(c.dx, c.dy + 16)
      ..lineTo(c.dx - 4.5, c.dy)
      ..close();

    canvas.drawPath(
      needle,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent,
            accent.withValues(alpha: 0.65),
            accent.withValues(alpha: 0.18),
          ],
        ).createShader(Rect.fromLTRB(c.dx - 6, needleTipY, c.dx + 6, c.dy + 16)),
    );

    // شارة الكعبة المرسومة برمجياً فوق رأس الإبرة (مكعب أسود بحزام ذهبي)
    final kaabaCenter = Offset(c.dx, c.dy - r * 0.72);
    if (isAligned) {
      canvas.drawCircle(
        kaabaCenter,
        19,
        Paint()
          ..shader = RadialGradient(
            colors: [accent.withValues(alpha: 0.40), accent.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: kaabaCenter, radius: 19)),
      );
    }

    canvas.drawCircle(
      kaabaCenter,
      14,
      Paint()
        ..color = isDark ? const Color(0xFF141210) : Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      kaabaCenter,
      14,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // رمز الكعبة المشرفة (مكعب أسود بحزام الكسوة الذهبي)
    final cube = RRect.fromRectAndRadius(
      Rect.fromCenter(center: kaabaCenter, width: 13.5, height: 14.5),
      const Radius.circular(2.2),
    );
    canvas.drawRRect(cube, Paint()..color = const Color(0xFF18181B));
    canvas.drawRect(
      Rect.fromLTWH(kaabaCenter.dx - 6.75, kaabaCenter.dy - 3.6, 13.5, 2.3),
      Paint()..color = const Color(0xFFF59E0B),
    );
    canvas.drawRect(
      Rect.fromLTWH(kaabaCenter.dx + 1.4, kaabaCenter.dy + 0.5, 2.4, 4.8),
      Paint()..color = const Color(0xFFFBBF24),
    );

    // محور المركز
    canvas.drawCircle(c, 6.5, Paint()..color = accent);
    canvas.drawCircle(
      c,
      3.0,
      Paint()..color = isDark ? const Color(0xFF141210) : Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _QiblaNeedlePainter old) =>
      old.isDark != isDark || old.accent != accent || old.isAligned != isAligned;
}
