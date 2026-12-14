import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../services/adhan_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// نافذة صلاحيات الأذان السفلية الزجاجية الهادئة المتناسقة مع ثيم التطبيق.
class AdhanPermissionsDialog extends StatefulWidget {
  final bool isDark;

  const AdhanPermissionsDialog({super.key, required this.isDark});

  static Future<bool> show(
    BuildContext context, {
    required bool isDark,
  }) async {
    final result = await showMihrabGlassSheet<bool>(
      context: context,
      builder: (ctx) => AdhanPermissionsDialog(isDark: isDark),
    );
    return result ?? false;
  }

  @override
  State<AdhanPermissionsDialog> createState() => _AdhanPermissionsDialogState();
}

class _AdhanPermissionsDialogState extends State<AdhanPermissionsDialog>
    with WidgetsBindingObserver {
  AdhanPermissionsStatus? _status;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkStatus();
    }
  }

  Future<void> _checkStatus() async {
    setState(() => _isLoading = true);
    final status = await AdhanService.instance.checkPermissionsStatus();
    if (mounted) {
      setState(() {
        _status = status;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final status = _status;
    final bool allDone = status?.isFullyGuaranteed ?? false;
    final bool notifGranted = status?.notificationsGranted ?? false;

    return MihrabGlassSheetContainer(
      title: 'صلاحيات تنبيه الأذان',
      icon: Icons.notifications_active_outlined,
      body: _isLoading
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: CircularProgressIndicator(color: primary),
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'لضمان عمل الأذان بدقة حتى عند قفل الشاشة',
                  style: AppTypography.font(
                    fontSize: 12.4,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                _permissionRow(
                  context: context,
                  icon: Icons.notifications_none_rounded,
                  title: 'إذن الإشعارات والصوت',
                  desc: 'إظهار إشعار الأذان وتشغيل الصوت عند دخول الوقت',
                  isGranted: notifGranted,
                  actionLabel: 'منح الإذن',
                  onAction: () async {
                    await AdhanService.instance.requestNotificationPermission();
                    await _checkStatus();
                  },
                ),
                const SizedBox(height: 9),
                _permissionRow(
                  context: context,
                  icon: Icons.schedule_rounded,
                  title: 'التنبيه في الموعد الدقيق',
                  desc: 'جدولة الأذان في نفس دقيقة دخول الوقت دون تأخير',
                  isGranted: status?.exactAlarmsGranted ?? false,
                  actionLabel: 'تفعيل',
                  onAction: () async {
                    await AdhanService.instance.requestExactAlarmPermission();
                    await _checkStatus();
                  },
                ),
                const SizedBox(height: 9),
                _permissionRow(
                  context: context,
                  icon: Icons.battery_saver_rounded,
                  title: 'العمل أثناء سكون الجهاز',
                  desc: 'استثناء التطبيق من قيود البطارية لعدم توقف الأذان',
                  isGranted: status?.batteryOptimizationIgnored ?? false,
                  actionLabel: 'سماح',
                  onAction: () async {
                    await AdhanService.instance
                        .requestIgnoreBatteryOptimizations();
                    await _checkStatus();
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  allDone
                      ? 'كافة الصلاحيات مكتملة، سيعمل الأذان بدقة في وقته.'
                      : 'استكمل الصلاحيات المطلوبة ليصدح الأذان بانتظام في الخلفية.',
                  style: AppTypography.font(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
      actions: _isLoading
          ? null
          : [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'إلغاء',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (!notifGranted) {
                    final granted = await AdhanService.instance
                        .requestNotificationPermission();
                    await _checkStatus();
                    if (!granted && mounted) {
                      final isPerm =
                          await Permission.notification.isPermanentlyDenied;
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isPerm
                                  ? 'إذن الإشعارات مطلوب لتشغيل الأذان، يمكنك تفعيله من إعدادات النظام'
                                  : 'يرجى منح إذن الإشعارات لتفعيل تنبيهات الأذان',
                              style: AppTypography.font(
                                fontSize: 12.5,
                                color: Colors.white,
                              ),
                            ),
                            behavior: SnackBarBehavior.floating,
                            action: isPerm
                                ? SnackBarAction(
                                    label: 'الإعدادات',
                                    textColor: Colors.white,
                                    onPressed: openAppSettings,
                                  )
                                : null,
                          ),
                        );
                      }
                      return;
                    }
                  }
                  if (context.mounted) {
                    Navigator.of(context).pop(true);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  shape: const StadiumBorder(),
                ),
                icon: Icon(
                  notifGranted
                      ? Icons.check_rounded
                      : Icons.notifications_active_outlined,
                  size: 17,
                ),
                label: Text(
                  notifGranted
                      ? (allDone ? 'تأكيد تفعيل الأذان' : 'تفعيل والمتابعة')
                      : 'منح إذن الإشعارات',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
    );
  }

  Widget _permissionRow({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String desc,
    required bool isGranted,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final isDark =
        widget.isDark || Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final okColor =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final accent = isGranted ? okColor : primary;

    return AdminCalmCard(
      borderRadius: 14,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isGranted ? Icons.check_rounded : icon,
              size: 18,
              color: accent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppTypography.font(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isGranted ? 'مفعّل' : 'مطلوب',
                      style: AppTypography.font(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: AppTypography.font(
                    fontSize: 11.4,
                    height: 1.38,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                if (!isGranted) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AdminHeaderActionPill(
                      label: actionLabel,
                      icon: Icons.check_circle_outline_rounded,
                      onTap: onAction,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
