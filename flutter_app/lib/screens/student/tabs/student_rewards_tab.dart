import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// قسم «الجوائز» للطالب وولي الأمر:
/// - ترويسة زجاجية تعرض الرصيد المتاح بلا بطاقة تدرّج مكررة.
/// - بطاقات جوائز زجاجية هادئة مع فتح نافذة باركود الصراف الزجاجية مباشرةً.
class StudentRewardsTab extends StatelessWidget {
  final Student student;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const StudentRewardsTab({
    super.key,
    required this.student,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDarkTheme = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        isDarkTheme ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final goldAccent =
        isDarkTheme ? const Color(0xFFE0B866) : const Color(0xFFA6782A);
    final hairline = primary.withValues(alpha: isDarkTheme ? 0.20 : 0.13);

    final availableRewards = data
        .getRewards(mosqueId: student.mosqueId)
        .where((r) => r.isActive)
        .toList();
    final myRedemptions = data.getRedemptions(studentId: student.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الجوائز',
          count: availableRewards.length,
          onBack: onBack,
          bottomRow: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: goldAccent.withValues(
                    alpha: isDarkTheme ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: goldAccent.withValues(
                      alpha: isDarkTheme ? 0.40 : 0.28,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.stars_rounded, size: 15, color: goldAccent),
                    const SizedBox(width: 6),
                    Text(
                      'رصيدك: ${student.totalPoints} نقطة',
                      style: AppTypography.font(
                        fontSize: 12.6,
                        fontWeight: FontWeight.w800,
                        color: goldAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.syncWithSupabase(),
            child: availableRewards.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      48,
                      16,
                      bottomPadding + 20,
                    ),
                    children: [
                      Center(
                        child: Text(
                          'لا توجد جوائز معروضة حالياً',
                          style: AppTypography.font(
                            fontSize: 13.8,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ],
                  )
                : MihrabResponsiveListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      bottomPadding + 20,
                    ),
                    maxColumns: 2,
                    twoColAt: 700,
                    maxContentWidth: 1120,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: availableRewards.length,
                    itemBuilder: (context, index) {
                      final reward = availableRewards[index];
                      final canAfford =
                          student.totalPoints >= reward.pointsCost;
                      final redeemedTimes = myRedemptions
                          .where((r) => r.rewardId == reward.id)
                          .length;
                      final maxAffordable = reward.pointsCost > 0
                          ? (student.totalPoints ~/ reward.pointsCost)
                          : 1;

                      final metaParts = <String>[
                        if (canAfford && maxAffordable > 1)
                          'متاح صرف حتى $maxAffordable مرات',
                        if (redeemedTimes > 0)
                          'صُرفت سابقاً $redeemedTimes مرة',
                      ];

                      return AdminCalmCard(
                        borderRadius: 17,
                        padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        reward.title,
                                        style: AppTypography.font(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: textPrimary,
                                        ),
                                      ),
                                      if (reward.description != null &&
                                          reward.description!
                                              .trim()
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          reward.description!.trim(),
                                          style: AppTypography.font(
                                            fontSize: 12.4,
                                            height: 1.4,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: goldAccent.withValues(
                                      alpha: isDarkTheme ? 0.16 : 0.10,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: goldAccent.withValues(
                                        alpha: isDarkTheme ? 0.36 : 0.24,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '${reward.pointsCost} نقطة',
                                    style: AppTypography.font(
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w800,
                                      color: goldAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (metaParts.isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Text(
                                metaParts.join(' • '),
                                style: AppTypography.font(
                                  fontSize: 11.8,
                                  fontWeight: FontWeight.w600,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Divider(height: 1, thickness: 0.9, color: hairline),
                            const SizedBox(height: 9),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: canAfford
                                  ? AdminHeaderActionPill(
                                      label: 'استبدال الجائزة',
                                      icon: Icons.qr_code_2_rounded,
                                      filled: true,
                                      onTap: () => showMihrabQrSheet(
                                        context: context,
                                        title: 'أبرز الباركود للصراف',
                                        name: reward.title,
                                        subtitle: student.fullName,
                                        profileImageUrl:
                                            student.profileImageUrl,
                                        code: student.code,
                                        icon: Icons.qr_code_2_rounded,
                                        details: [
                                          MihrabSheetDetailItem(
                                            icon: Icons.card_giftcard_outlined,
                                            label: 'الجائزة',
                                            value: reward.title,
                                          ),
                                          MihrabSheetDetailItem(
                                            icon: Icons.stars_rounded,
                                            label: 'التكلفة',
                                            value: '${reward.pointsCost} نقطة',
                                          ),
                                          MihrabSheetDetailItem(
                                            icon: Icons
                                                .account_balance_wallet_outlined,
                                            label: 'رصيدك',
                                            value:
                                                '${student.totalPoints} نقطة',
                                          ),
                                        ],
                                      ),
                                    )
                                  : Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDarkTheme
                                            ? Colors.white
                                                .withValues(alpha: 0.06)
                                            : Colors.black
                                                .withValues(alpha: 0.045),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'النقاط لا تكفي',
                                        style: AppTypography.font(
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w700,
                                          color: textSecondary.withValues(
                                            alpha: 0.72,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
