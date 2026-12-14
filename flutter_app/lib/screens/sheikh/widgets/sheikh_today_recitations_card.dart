import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

class SheikhTodayRecitationsCard extends StatelessWidget {
  final List<MemorizationRecord> todayRecitations;
  final List<Student> students;

  const SheikhTodayRecitationsCard({
    super.key,
    required this.todayRecitations,
    required this.students,
  });

  String _sessionTypeLabel(String type) {
    switch (type) {
      case 'test':
        return 'اختبار معتمد';
      case 'review':
        return 'مراجعة';
      default:
        return 'حفظ جديد';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);

    return AdminCalmCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.history_edu_rounded, size: 18, color: primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تسميعات اليوم (${todayRecitations.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                DateFormat('yyyy/MM/dd').format(DateTime.now()),
                style: AppTypography.font(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, thickness: 0.9, color: dividerColor),
          if (todayRecitations.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
              child: Text(
                'لم يتم تسجيل تسميع بعد في جلسة اليوم',
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 13,
                  color: textSecondary,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 4),
              itemCount: todayRecitations.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                thickness: 0.8,
                color: dividerColor,
              ),
              itemBuilder: (context, idx) {
                final item = todayRecitations[idx];
                final st = students.firstWhere(
                  (s) => s.id == item.studentId,
                  orElse: () => Student(
                    id: '',
                    mosqueId: '',
                    halaqaId: '',
                    fullName: 'طالب',
                    gender: 'male',
                    phone: '',
                    code: '',
                  ),
                );
                final showPoints =
                    item.pointsEarned > 0 && item.countsTowardsStatistics;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.menu_book_rounded,
                          size: 17,
                          color: primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${st.fullName} • ${item.surahName} (${item.fromAyah}-${item.toAyah})',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 13.2,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'جزء ${item.juzNumber} • ${_sessionTypeLabel(item.sessionType)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 11.8,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (showPoints) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.emeraldSuccess
                                .withValues(alpha: isDark ? 0.18 : 0.11),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.emeraldSuccess
                                  .withValues(alpha: isDark ? 0.42 : 0.28),
                            ),
                          ),
                          child: Text(
                            '+${item.pointsEarned}ن',
                            style: AppTypography.font(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w800,
                              color: AppColors.emeraldSuccess,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
