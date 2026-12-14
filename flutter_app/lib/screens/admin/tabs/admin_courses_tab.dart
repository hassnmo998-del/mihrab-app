import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../dialogs/admin_course_form_dialog.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminCoursesTab extends StatelessWidget {
  final Mosque mosque;
  final List<Sheikh> sheikhs;
  final List<Halaqa> halaqat;
  final List<Student> allStudents;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminCoursesTab({
    super.key,
    required this.mosque,
    required this.sheikhs,
    required this.halaqat,
    required this.allStudents,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  Future<void> _confirmDeleteCourse(
    BuildContext context,
    DataService data,
    IntensiveCourse course,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف الدورة',
      message: 'هل أنت متأكد من حذف دورة "${course.name}"؟',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteIntensiveCourse(course.id);
    }
  }

  static String _getDayName(int day) {
    switch (day) {
      case 6:
        return 'السبت';
      case 7:
        return 'الأحد';
      case 1:
        return 'الإثنين';
      case 2:
        return 'الثلاثاء';
      case 3:
        return 'الأربعاء';
      case 4:
        return 'الخميس';
      case 5:
        return 'الجمعة';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final courses = data.getIntensiveCourses(mosqueId: mosque.id);
    final theme = Theme.of(context);
    final effectiveDark = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = effectiveDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = effectiveDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الدورات',
          count: courses.length,
          onBack: onBack,
          bottomRow: Row(
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('adminAddCourseButton'),
                label: 'إضافة دورة',
                icon: Icons.add_rounded,
                filled: true,
                onTap: () => AdminCourseFormDialog.show(
                  context: context,
                  mosque: mosque,
                  sheikhs: sheikhs,
                  halaqat: halaqat,
                  allStudents: allStudents,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: courses.isEmpty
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
                          'لا توجد دورات مسجلة حالياً',
                          style: AppTypography.font(
                            fontSize: 14,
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
                    twoColAt: 720,
                    maxContentWidth: 1160,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: courses.length,
                    itemBuilder: (context, idx) {
                      final c = courses[idx];
                      final startStr =
                          '${c.startDate.year}/${c.startDate.month}/${c.startDate.day}';
                      final endStr =
                          '${c.endDate.year}/${c.endDate.month}/${c.endDate.day}';
                      final isCounts = c.countsTowardsQuranProgress;
                      final daysStr = c.daysOfWeek
                          .map(_getDayName)
                          .where((s) => s.isNotEmpty)
                          .join('، ');
                      final participantsLabel = c.studentIds.isEmpty
                          ? 'جميع الطلاب'
                          : '${c.studentIds.length} مشارك';

                      return AdminCalmCard(
                        padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // العنوان + عدد المشاركين على الطرف الآخر
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    c.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.25,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(
                                      alpha: effectiveDark ? 0.18 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: primary.withValues(
                                        alpha: effectiveDark ? 0.36 : 0.24,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.groups_outlined,
                                        size: 13.5,
                                        color: primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        participantsLabel,
                                        style: AppTypography.font(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // الفترة الزمنية
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 14,
                                  color: textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'من $startStr إلى $endStr',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // الجلسات والاحتساب
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _CourseTag(
                                  icon: Icons.schedule_rounded,
                                  label:
                                      '${daysStr.isEmpty ? "كل الأيام" : daysStr} (${c.startTime ?? "16:00"} - ${c.endTime ?? "18:00"})',
                                  accent: primary,
                                  isDark: effectiveDark,
                                ),
                                _CourseTag(
                                  icon: isCounts
                                      ? Icons.verified_outlined
                                      : Icons.star_outline_rounded,
                                  label: isCounts
                                      ? 'تُحتسب بالختمة الرسمية'
                                      : 'نقاط تنافسية إضافية',
                                  accent: isCounts
                                      ? AppColors.emeraldSuccess
                                      : AppColors.goldDark,
                                  isDark: effectiveDark,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Divider(
                              height: 1,
                              thickness: 0.75,
                              color: primary.withValues(
                                alpha: effectiveDark ? 0.18 : 0.12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                AdminCardIconAction(
                                  icon: Icons.edit_outlined,
                                  tooltip: 'تعديل الدورة',
                                  color: AppColors.goldDark,
                                  onPressed: () => AdminCourseFormDialog.show(
                                    context: context,
                                    mosque: mosque,
                                    course: c,
                                    sheikhs: sheikhs,
                                    halaqat: halaqat,
                                    allStudents: allStudents,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AdminCardIconAction(
                                  icon: Icons.delete_outline_rounded,
                                  tooltip: 'حذف الدورة',
                                  color: Colors.redAccent,
                                  onPressed: () =>
                                      _confirmDeleteCourse(context, data, c),
                                ),
                              ],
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

class _CourseTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final bool isDark;

  const _CourseTag({
    required this.icon,
    required this.label,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.085),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 0.85,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.88)
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
