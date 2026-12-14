import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../models/models.dart';
import '../../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// نافذة تأكيد حذف جامع بالكامل بالتصميم الزجاجي السفلي مع عدّاد الأمان (10 ثوانٍ).
class DeleteMosqueConfirmDialog extends StatefulWidget {
  final Mosque mosque;

  const DeleteMosqueConfirmDialog({
    super.key,
    required this.mosque,
  });

  static Future<bool?> show(BuildContext context, Mosque mosque) {
    return showMihrabGlassSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => DeleteMosqueConfirmDialog(mosque: mosque),
    );
  }

  @override
  State<DeleteMosqueConfirmDialog> createState() =>
      _DeleteMosqueConfirmDialogState();
}

class _DeleteMosqueConfirmDialogState extends State<DeleteMosqueConfirmDialog> {
  Timer? _timer;
  int _secondsLeft = 10;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft > 1) {
        if (mounted) setState(() => _secondsLeft--);
      } else {
        if (mounted) setState(() => _secondsLeft = 0);
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final danger =
        isDark ? const Color(0xFFD97E7E) : const Color(0xFFC53B3B);
    final warnColor =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final mosque = widget.mosque;

    return MihrabGlassSheetContainer(
      title: 'حذف الجامع بالكامل',
      icon: Icons.warning_amber_rounded,
      accentColor: danger,
      showCloseButton: !_isDeleting,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminCalmCard(
            borderRadius: 14,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mosque.name,
                  style: AppTypography.font(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                if (mosque.city.isNotEmpty ||
                    (mosque.address?.isNotEmpty ?? false)) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${mosque.city}${(mosque.address?.isNotEmpty ?? false) ? ' • ${mosque.address}' : ''}',
                    style: AppTypography.font(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                ],
                if (mosque.accessCode.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'كود الإدارة: ${mosque.accessCode}',
                    style: AppTypography.font(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'سيتم مسح ما يلي نهائياً بلا إمكانية للتراجع:',
            style: AppTypography.font(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: danger,
            ),
          ),
          const SizedBox(height: 8),
          _bullet('كافة الشيوخ والمعلمات والحلقات والفعاليات التابعة للمسجد.',
              textSecondary, danger),
          _bullet('سجلات الطلاب والتسميع والنقاط والحضور والجوائز.',
              textSecondary, danger),
          _bullet('السجلات السحابية في Supabase وجلسات الدخول على هذا الجهاز.',
              textSecondary, danger),
          const SizedBox(height: 14),
          if (_secondsLeft > 0) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.timer_outlined, size: 15, color: warnColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'يتفعّل زر الحذف بعد $_secondsLeft ثوانٍ',
                    style: AppTypography.font(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: warnColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (10 - _secondsLeft) / 10.0,
                backgroundColor: isDark ? Colors.white10 : Colors.black12,
                valueColor: AlwaysStoppedAnimation<Color>(warnColor),
                minHeight: 4,
              ),
            ),
          ] else
            Text(
              'يمكنك الآن تأكيد الحذف النهائي إن كنت متأكداً تماماً.',
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: FontWeight.w700,
                color: danger,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.pop(context, false),
          child: Text(
            'إلغاء وتراجع',
            style: AppTypography.font(
              fontSize: 13.2,
              fontWeight: FontWeight.w700,
              color: textSecondary,
            ),
          ),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: _secondsLeft == 0 ? danger : Colors.grey.shade700,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          ),
          onPressed: (_secondsLeft > 0 || _isDeleting)
              ? null
              : () async {
                  setState(() => _isDeleting = true);
                  final data = context.read<DataService>();
                  final messenger = ScaffoldMessenger.of(context);
                  final navigator = Navigator.of(context);
                  final mosqueName = mosque.name;

                  try {
                    await data.deleteMosqueCompletely(
                      mosque.id,
                      fallback: mosque,
                    );
                    if (mounted) {
                      navigator.pop(true);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            'تم حذف جامع ($mosqueName) وكافة بياناته نهائياً',
                          ),
                          backgroundColor: Colors.redAccent,
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() => _isDeleting = false);
                      messenger.showSnackBar(
                        SnackBar(content: Text('حدث خطأ أثناء الحذف: $e')),
                      );
                    }
                  }
                },
          icon: _isDeleting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.delete_forever_outlined, size: 17),
          label: Text(
            _secondsLeft > 0
                ? 'انتظر ($_secondsLeft ث)...'
                : 'تأكيد الحذف النهائي',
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

  Widget _bullet(String text, Color textColor, Color dotColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: dotColor,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: AppTypography.font(
                fontSize: 12.2,
                height: 1.4,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
