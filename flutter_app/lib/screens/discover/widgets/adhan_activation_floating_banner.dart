import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/adhan_service.dart';

/// بطاقة تفعيل تنبيهات الأذان بأسلوب هادئ ومتناسق مع ثيم التطبيق (بلا ألوان صارخة).
class AdhanActivationFloatingBanner extends StatefulWidget {
  final bool isDark;

  const AdhanActivationFloatingBanner({super.key, required this.isDark});

  @override
  State<AdhanActivationFloatingBanner> createState() =>
      _AdhanActivationFloatingBannerState();
}

class _AdhanActivationFloatingBannerState
    extends State<AdhanActivationFloatingBanner> with WidgetsBindingObserver {
  static const String _prefDismissedKey = 'adhan_activation_banner_dismissed';

  bool _isDismissed = false;
  bool _isStepMode = false;
  bool _isLoading = true;
  bool _isCompleted = false;

  AdhanPermissionsStatus? _permissionStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkInitialState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isStepMode && !_isCompleted) {
      _checkPermissionsAndAdvance();
    }
  }

  Future<void> _checkInitialState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isDismissed = prefs.getBool(_prefDismissedKey) ?? false;

      final isEnabled = AdhanService.instance.isEnabledNotifier.value;
      final status = await AdhanService.instance.checkPermissionsStatus();

      if (mounted) {
        setState(() {
          _permissionStatus = status;
          _isLoading = false;
          if (isEnabled && status.isFullyGuaranteed) {
            _isDismissed = true;
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _checkPermissionsAndAdvance() async {
    final status = await AdhanService.instance.checkPermissionsStatus();
    if (!mounted) return;

    setState(() => _permissionStatus = status);

    if (status.isFullyGuaranteed) {
      await _onAllPermissionsGranted();
    }
  }

  Future<void> _onAllPermissionsGranted() async {
    setState(() => _isCompleted = true);

    await AdhanService.instance.setAdhanEnabled(true);
    await AdhanService.instance.rescheduleNativeAlarms();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefDismissedKey, true);

    await Future.delayed(const Duration(seconds: 3));
    if (mounted) {
      setState(() => _isDismissed = true);
    }
  }

  Future<void> _dismissBanner() async {
    setState(() => _isDismissed = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefDismissedKey, true);
  }

  @override
  Widget build(BuildContext context) {
    if (_isDismissed || _isLoading) return const SizedBox.shrink();
    if (kIsWeb) return const SizedBox.shrink();

    return ValueListenableBuilder<bool>(
      valueListenable: AdhanService.instance.isEnabledNotifier,
      builder: (context, isEnabled, _) {
        if (isEnabled && (_permissionStatus?.isFullyGuaranteed ?? false)) {
          return const SizedBox.shrink();
        }

        final theme = Theme.of(context);
        final isDark = widget.isDark || theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;

        return MihrabGlassCard(
          key: const ValueKey('adhanPermissionsBanner'),
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
          borderRadius: 18,
          child: _isCompleted
              ? _buildCompletedView(isDark, primary)
              : (_isStepMode
                  ? _buildStepView(isDark, primary)
                  : _buildInitialQuestionView(isDark, primary)),
        );
      },
    );
  }

  Widget _buildInitialQuestionView(bool isDark, Color primary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.18 : 0.11),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.42 : 0.26),
                ),
              ),
              child: Icon(
                Icons.notifications_active_outlined,
                color: primary,
                size: 19,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                'تفعيل تنبيهات الأذان',
                style: AppTypography.font(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'ليعمل الأذان في وقت كل صلاة تلقائياً حتى عند قفل الشاشة.',
          style: AppTypography.font(
            fontSize: 12.5,
            height: 1.45,
            color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            Expanded(
              flex: 1,
              child: OutlinedButton(
                onPressed: _dismissBanner,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  side: BorderSide(
                    color: primary.withValues(alpha: isDark ? 0.30 : 0.24),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'لاحقاً',
                  style: AppTypography.font(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() => _isStepMode = true);
                  _checkPermissionsAndAdvance();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 10.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  'تفعيل الأذان',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepView(bool isDark, Color primary) {
    final status = _permissionStatus;
    final needsNotification = !(status?.notificationsGranted ?? false);
    final needsExactAlarm = !(status?.exactAlarmsGranted ?? false);
    final needsBattery = !(status?.batteryOptimizationIgnored ?? false);

    String stepTitle;
    String stepDesc;
    String btnLabel;
    IconData btnIcon;
    VoidCallback onBtnTap;

    if (needsNotification) {
      stepTitle = 'الخطوة 1 من 3: إذن الإشعارات';
      stepDesc = 'اسمح بإشعارات التطبيق ليتمكن من تنبيهك بدخول وقت الصلاة.';
      btnLabel = 'السماح بالإشعارات';
      btnIcon = Icons.notifications_none_rounded;
      onBtnTap = () async {
        await AdhanService.instance.requestNotificationPermission();
        await _checkPermissionsAndAdvance();
      };
    } else if (needsExactAlarm) {
      stepTitle = 'الخطوة 2 من 3: التوقيت الدقيق';
      stepDesc = 'لضمان صدح الأذان في نفس دقيقة دخول الوقت دون تأخير.';
      btnLabel = 'تفعيل الموعد الدقيق';
      btnIcon = Icons.schedule_rounded;
      onBtnTap = () async {
        await AdhanService.instance.requestExactAlarmPermission();
        await _checkPermissionsAndAdvance();
      };
    } else if (needsBattery) {
      stepTitle = 'الخطوة 3 من 3: العمل في الخلفية';
      stepDesc = 'استثناء التطبيق من توفير البطارية ليعمل الأذان والشاشة مقفلة.';
      btnLabel = 'السماح بالعمل في الخلفية';
      btnIcon = Icons.battery_saver_rounded;
      onBtnTap = () async {
        await AdhanService.instance.requestIgnoreBatteryOptimizations();
        await _checkPermissionsAndAdvance();
      };
    } else {
      return _buildCompletedView(isDark, primary);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.18 : 0.11),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(btnIcon, color: primary, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                stepTitle,
                style: AppTypography.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                ),
              ),
            ),
            IconButton(
              onPressed: _dismissBanner,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: isDark ? Colors.white54 : Colors.black45,
              ),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          stepDesc,
          style: AppTypography.font(
            fontSize: 12.2,
            height: 1.45,
            color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: onBtnTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
          icon: Icon(btnIcon, size: 18),
          label: Text(
            btnLabel,
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompletedView(bool isDark, Color primary) {
    final okColor = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: okColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(Icons.check_rounded, color: okColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'تم تفعيل تنبيهات الأذان بنجاح',
                style: AppTypography.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'سيعمل الأذان في وقت كل صلاة تلقائياً بإذن الله.',
                style: AppTypography.font(
                  fontSize: 12,
                  color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
