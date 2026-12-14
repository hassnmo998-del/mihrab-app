import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/data_service.dart';
import 'admin_glass_sheets.dart';

/// Men's-administration side of the women's-branch handover.
///
/// This sheet is the only place a women's administration can be brought into
/// existence: it mints a single-use `WMV-` token, the women's administration
/// scans it on its own device, and a **separate** mosque record with its own
/// access code is created there. The men's administration never receives access
/// to the branch it provisioned — not even its access code.
class WomenBranchProvisionDialog extends StatefulWidget {
  final String mosqueId;

  const WomenBranchProvisionDialog({super.key, required this.mosqueId});

  static Future<void> show(BuildContext context, String mosqueId) =>
      showMihrabGlassSheet<void>(
        context: context,
        builder: (_) => WomenBranchProvisionDialog(mosqueId: mosqueId),
      );

  @override
  State<WomenBranchProvisionDialog> createState() =>
      _WomenBranchProvisionDialogState();
}

class _WomenBranchProvisionDialogState
    extends State<WomenBranchProvisionDialog> {
  bool _isWorking = false;

  Future<void> _issueToken(DataService data, {required bool isReissue}) async {
    if (isReissue) {
      final confirmed = await showMihrabConfirmSheet(
        context: context,
        title: 'إعادة إصدار رمز التسليم',
        icon: Icons.warning_amber_rounded,
        message:
            'القسم النسائي منشأ مسبقاً وله إدارته وكوده الخاص. إعادة الإصدار تُستخدم '
            'فقط عند فقدان المديرة كودها، ومن يمسح الرمز الجديد ستصبح له إدارة القسم '
            'النسائي بالكامل. سلّم الرمز للمديرة المعتمدة وحدها.',
        confirmLabel: 'إصدار رمز جديد',
      );
      if (confirmed != true) return;
    }

    setState(() => _isWorking = true);
    final token = data.issueWomenProvisionToken(widget.mosqueId);
    if (!mounted) return;
    setState(() => _isWorking = false);

    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تعذّر إصدار الرمز — تأكد من أنك في إدارة مسجد رجالي معتمد',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    _showTokenQr(token);
  }

  void _showTokenQr(String token) {
    showMihrabQrSheet(
      context: context,
      title: 'رمز تسليم القسم النسائي',
      subtitle: 'تمسحه المديرة من جهازها مرة واحدة لإنشاء إدارتها المستقلة.',
      code: token,
      icon: Icons.female_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final mosque = data.getMosqueById(widget.mosqueId);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    if (mosque == null) {
      return MihrabGlassSheetContainer(
        title: 'القسم النسائي',
        icon: Icons.female_rounded,
        body: Text(
          'لم يُعثر على بيانات المسجد',
          style: AppTypography.font(
            fontSize: 14,
            color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
          ),
        ),
      );
    }

    final branch = mosque.womenBranchId != null
        ? data.getMosqueById(mosque.womenBranchId!)
        : null;
    final pendingToken = mosque.womenProvisionToken;

    return MihrabGlassSheetContainer(
      title: 'القسم النسائي',
      icon: Icons.female_rounded,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _InfoBox(
            isDark: isDark,
            icon: Icons.lock_outline_rounded,
            color: primary,
            text:
                'القسم النسائي إدارة مستقلة تماماً بسجلاته وحلقاته وطالباته، '
                'لا تظهر بياناته في إدارة الرجال ولا تظهر بيانات الرجال فيه.',
          ),
          const SizedBox(height: 12),
          if (branch != null)
            _StatusBox(
              isDark: isDark,
              icon: Icons.check_circle_outline_rounded,
              iconColor: AppColors.emeraldSuccess,
              title: 'تم إنشاء إدارة القسم النسائي',
              body:
                  'الفرع: ${branch.name}\n'
                  'كود إدارته محفوظ على جهاز المديرة فقط، ولا تملك إدارة الرجال وصولاً إليه.',
            )
          else if (pendingToken != null)
            _StatusBox(
              isDark: isDark,
              icon: Icons.hourglass_bottom_rounded,
              iconColor: AppColors.goldDark,
              title: 'رمز تسليم بانتظار المسح',
              body:
                  'تم إصدار رمز لم يُستخدم بعد. تمسحه المديرة من جهازها لإنشاء إدارتها المستقلة.',
            )
          else
            _StatusBox(
              isDark: isDark,
              icon: Icons.info_outline_rounded,
              iconColor: primary,
              title: 'لا يوجد قسم نسائي بعد',
              body:
                  'أصدر رمز التسليم ثم اطلب من المديرة مسحه من جهازها لإنشاء الإدارة النسائية.',
            ),
          const SizedBox(height: 16),
          if (branch == null && pendingToken != null) ...[
            ElevatedButton.icon(
              onPressed: _isWorking ? null : () => _showTokenQr(pendingToken),
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: Text(
                'عرض رمز التسليم',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: const StadiumBorder(),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isWorking
                  ? null
                  : () => _issueToken(data, isReissue: false),
              icon: Icon(Icons.autorenew_rounded, size: 18, color: primary),
              label: Text(
                'توليد رمز جديد (يُلغي السابق)',
                style: AppTypography.font(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: primary.withValues(alpha: 0.45)),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ] else if (branch == null) ...[
            ElevatedButton.icon(
              onPressed: _isWorking
                  ? null
                  : () => _issueToken(data, isReissue: false),
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: Text(
                'إصدار رمز إنشاء القسم النسائي',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: const StadiumBorder(),
              ),
            ),
          ] else ...[
            if (pendingToken != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ElevatedButton.icon(
                  onPressed: _isWorking ? null : () => _showTokenQr(pendingToken),
                  icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                  label: Text(
                    'عرض رمز التسليم الحالي',
                    style: AppTypography.font(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _isWorking
                  ? null
                  : () => _issueToken(data, isReissue: true),
              icon: const Icon(
                Icons.restart_alt_rounded,
                size: 18,
                color: Colors.redAccent,
              ),
              label: Text(
                'إعادة إصدار رمز التسليم (فقدان الكود)',
                style: AppTypography.font(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.redAccent,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.redAccent),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final Color color;
  final String text;

  const _InfoBox({
    required this.isDark,
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppTypography.font(
                fontSize: 12.2,
                height: 1.5,
                color: isDark ? Colors.white.withValues(alpha: 0.88) : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBox extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;

  const _StatusBox({
    required this.isDark,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: iconColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.font(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: AppTypography.font(
              fontSize: 12.2,
              height: 1.55,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
