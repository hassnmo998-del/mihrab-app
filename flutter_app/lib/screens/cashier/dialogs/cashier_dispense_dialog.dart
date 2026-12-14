import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

class CashierDispenseDialog {
  static void showAlreadyDispensed(
    BuildContext context,
    RewardRedemption item,
  ) {
    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final warnColor =
            isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

        return MihrabGlassSheetContainer(
          title: 'قسيمة مصروفة مسبقاً',
          icon: Icons.warning_amber_rounded,
          accentColor: warnColor,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تم صرف هذه الجائزة مسبقاً للطالب (${item.studentName}).',
                style: AppTypography.font(
                  fontSize: 13.6,
                  height: 1.5,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              _DetailsGlassBox(
                items: [
                  _DetailLine(
                    icon: Icons.card_giftcard_outlined,
                    label: 'الجائزة',
                    value: item.rewardTitle,
                  ),
                  _DetailLine(
                    icon: Icons.event_outlined,
                    label: 'تاريخ الصرف',
                    value: item.dispensedAt != null
                        ? item.dispensedAt.toString().split('.')[0]
                        : 'غير محدد',
                  ),
                  if (item.cashierName != null)
                    _DetailLine(
                      icon: Icons.point_of_sale_outlined,
                      label: 'الصراف',
                      value: item.cashierName!,
                    ),
                ],
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              ),
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'حسناً',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static void showConfirmDispense({
    required BuildContext context,
    required DataService ds,
    required RewardRedemption item,
    required String voucherCode,
    required VoidCallback onSuccess,
  }) {
    final currentSession = ds.currentSession;
    final cashierName = currentSession?.name ?? 'صراف معتمد';

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
        final goldAccent =
            isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);

        return MihrabGlassSheetContainer(
          title: 'تأكيد صرف الجائزة',
          icon: Icons.redeem_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DetailsGlassBox(
                items: [
                  _DetailLine(
                    icon: Icons.person_outline_rounded,
                    label: 'الطالب',
                    value: item.studentName,
                  ),
                  _DetailLine(
                    icon: Icons.mosque_outlined,
                    label: 'المسجد',
                    value: item.mosqueName,
                  ),
                  _DetailLine(
                    icon: Icons.card_giftcard_outlined,
                    label: 'الجائزة',
                    value: item.rewardTitle,
                  ),
                  _DetailLine(
                    icon: Icons.stars_rounded,
                    label: 'النقاط المطلوبة',
                    value: '${item.pointsSpent} نقطة',
                    valueColor: goldAccent,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'سيتم خصم النقاط من رصيد الطالب وتوثيق العملية في سجل الصرف.',
                style: AppTypography.font(
                  fontSize: 12.4,
                  height: 1.45,
                  color: textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'إلغاء',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: Text(
                'تأكيد الصرف والتسليم',
                style: AppTypography.font(
                  fontSize: 13.4,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                final res = ds.dispenseReward(
                  voucherCode: voucherCode,
                  cashierName: cashierName,
                );

                if (res['success'] == true) {
                  onSuccess();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'تم تسليم ${item.rewardTitle} للطالب ${item.studentName} بنجاح',
                      ),
                      backgroundColor: primary,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res['error'] ?? 'تعذر صرف الجائزة'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  static void showConfirmDirectSale({
    required BuildContext context,
    required DataService ds,
    required Student student,
    required Reward reward,
    required VoidCallback onSuccess,
  }) {
    final currentSession = ds.currentSession;
    final cashierName = currentSession?.name ?? 'صراف معتمد';

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
        final goldAccent =
            isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);

        return MihrabGlassSheetContainer(
          title: 'تأكيد البيع المباشر',
          icon: Icons.shopping_cart_checkout_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DetailsGlassBox(
                items: [
                  _DetailLine(
                    icon: Icons.person_outline_rounded,
                    label: 'الطالب',
                    value: student.fullName,
                  ),
                  _DetailLine(
                    icon: Icons.card_giftcard_outlined,
                    label: 'الجائزة',
                    value: reward.title,
                  ),
                  _DetailLine(
                    icon: Icons.stars_rounded,
                    label: 'سعر الجائزة',
                    value: '${reward.pointsCost} نقطة',
                    valueColor: goldAccent,
                  ),
                  _DetailLine(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'رصيد الطالب الحالي',
                    value: '${student.totalPoints} نقطة',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'سيتم خصم ${reward.pointsCost} نقطة من رصيد الطالب فوراً وتسليمه الجائزة.',
                style: AppTypography.font(
                  fontSize: 12.4,
                  height: 1.45,
                  color: textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'إلغاء',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: Text(
                'إتمام البيع والتسليم',
                style: AppTypography.font(
                  fontSize: 13.4,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                final res = ds.sellReward(
                  studentId: student.id,
                  rewardId: reward.id,
                  cashierName: cashierName,
                );

                if (res['success'] == true) {
                  onSuccess();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'تم بيع ${reward.title} للطالب ${student.fullName} بنجاح',
                      ),
                      backgroundColor: primary,
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res['message'] ?? 'فشلت عملية البيع'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }
}

class _DetailLine {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });
}

class _DetailsGlassBox extends StatelessWidget {
  final List<_DetailLine> items;

  const _DetailsGlassBox({required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.08 : 0.045),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: primary.withValues(alpha: isDark ? 0.24 : 0.16),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 14,
                thickness: 0.75,
                color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
              ),
            Row(
              children: [
                Icon(items[i].icon, size: 16, color: primary),
                const SizedBox(width: 8),
                Text(
                  items[i].label,
                  style: AppTypography.font(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    items[i].value,
                    textAlign: TextAlign.end,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w800,
                      color: items[i].valueColor ?? textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
