import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// نافذة استبدال جائزة متعددة القسائم بالتصميم الزجاجي الموحّد.
void showStudentMultiRewardClaimDialog(
  BuildContext context,
  DataService data,
  Student student,
  Reward reward,
  int maxAffordable,
) {
  int quantity = 1;
  final effectiveMax = maxAffordable < 1 ? 1 : maxAffordable;

  showMihrabGlassSheet<void>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final isDark = theme.brightness == Brightness.dark;
      final primary = theme.colorScheme.primary;
      final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
      final textSecondary =
          isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
      final goldAccent =
          isDark ? const Color(0xFFE0B866) : const Color(0xFFA6782A);

      return StatefulBuilder(
        builder: (ctx, setDState) => MihrabGlassSheetContainer(
          title: 'استبدال الجائزة',
          icon: Icons.card_giftcard_outlined,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'الجائزة: ${reward.title}',
                style: AppTypography.font(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              AdminCalmCard(
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 10,
                ),
                child: Column(
                  children: [
                    _InfoRow(
                      label: 'سعر القسيمة',
                      value: '${reward.pointsCost} نقطة',
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                    const SizedBox(height: 6),
                    _InfoRow(
                      label: 'رصيدك الحالي',
                      value: '${student.totalPoints} نقطة',
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                    const SizedBox(height: 6),
                    _InfoRow(
                      label: 'الحد الأقصى المتاح',
                      value: '$effectiveMax قسيمة',
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'العدد المطلوب صرفه',
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AdminHeaderIconPill(
                    tooltip: 'تقليل',
                    icon: Icons.remove_rounded,
                    onTap: quantity > 1
                        ? () => setDState(() => quantity--)
                        : () {},
                  ),
                  const SizedBox(width: 16),
                  Container(
                    constraints: const BoxConstraints(minWidth: 64),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: primary.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      '$quantity',
                      style: AppTypography.font(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  AdminHeaderIconPill(
                    tooltip: 'زيادة',
                    icon: Icons.add_rounded,
                    onTap: quantity < effectiveMax
                        ? () => setDState(() => quantity++)
                        : () {},
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  'الإجمالي: ${quantity * reward.pointsCost} نقطة',
                  style: AppTypography.font(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: goldAccent,
                  ),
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
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                RewardRedemption? lastRed;
                for (int i = 0; i < quantity; i++) {
                  lastRed = data.claimReward(
                    studentId: student.id,
                    rewardId: reward.id,
                  );
                }
                if (lastRed != null) {
                  showMihrabQrSheet(
                    context: context,
                    title: 'قسيمة استلام الجائزة',
                    name: reward.title,
                    subtitle: student.fullName,
                    code: lastRed.redemptionCode,
                    icon: Icons.qr_code_2_rounded,
                    details: [
                      MihrabSheetDetailItem(
                        icon: Icons.stars_rounded,
                        label: 'القيمة',
                        value: '${reward.pointsCost} نقطة',
                      ),
                      if (quantity > 1)
                        MihrabSheetDetailItem(
                          icon: Icons.confirmation_number_outlined,
                          label: 'العدد',
                          value: '$quantity قسيمة',
                        ),
                    ],
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('تم استخراج $quantity قسيمة بنجاح'),
                    ),
                  );
                }
              },
              child: Text(
                'تأكيد استبدال $quantity قسيمة',
                style: AppTypography.font(
                  fontSize: 13.2,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color textPrimary;
  final Color textSecondary;

  const _InfoRow({
    required this.label,
    required this.value,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: AppTypography.font(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: AppTypography.font(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
      ],
    );
  }
}
