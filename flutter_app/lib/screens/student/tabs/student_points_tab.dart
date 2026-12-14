import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// قسم «سجل النقاط» للطالب وولي الأمر بالتصميم الزجاجي الهادئ وبلا ترقيم أو إيموجيات.
class StudentPointsTab extends StatelessWidget {
  final List<PointsLog> logs;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const StudentPointsTab({
    super.key,
    required this.logs,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkTheme = isDark || theme.brightness == Brightness.dark;
    final textPrimary =
        isDarkTheme ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final gainColor =
        isDarkTheme ? const Color(0xFFE0B866) : const Color(0xFFA6782A);
    final lossColor =
        isDarkTheme ? const Color(0xFFD97E7E) : const Color(0xFFB54E4E);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'سجل النقاط',
          count: logs.length,
          onBack: onBack,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: logs.isEmpty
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
                          'لا توجد نقاط مسجلة بعد في السجل',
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
                    verticalGap: 8,
                    itemCount: logs.length,
                    itemBuilder: (context, idx) {
                      final log = logs[idx];
                      final dateFormatted =
                          DateFormat('yyyy/MM/dd • hh:mm a').format(
                        log.createdAt,
                      );
                      final isDeduction = log.points < 0;
                      final accent = isDeduction ? lossColor : gainColor;
                      final pointsLabel = isDeduction
                          ? '-${log.points.abs()} نقطة'
                          : '+${log.points} نقطة';

                      return AdminCalmCard(
                        borderRadius: 15,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    log.reason,
                                    style: AppTypography.font(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    dateFormatted,
                                    style: AppTypography.font(
                                      fontSize: 11.6,
                                      color: textSecondary,
                                    ),
                                  ),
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
                                color: accent.withValues(
                                  alpha: isDarkTheme ? 0.16 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: accent.withValues(
                                    alpha: isDarkTheme ? 0.36 : 0.24,
                                  ),
                                ),
                              ),
                              child: Text(
                                pointsLabel,
                                style: AppTypography.font(
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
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
