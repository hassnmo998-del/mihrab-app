import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

class CompetitionCoursesTab extends StatefulWidget {
  final String gender;
  final bool isDark;
  final double bottomPadding;
  final bool embedded;
  final String? externalSearchQuery;
  final String? externalMosqueFilter;
  final ValueChanged<String>? onOpenCourseLeaderboard;

  const CompetitionCoursesTab({
    super.key,
    required this.gender,
    this.isDark = false,
    this.bottomPadding = 20,
    this.embedded = false,
    this.externalSearchQuery,
    this.externalMosqueFilter,
    this.onOpenCourseLeaderboard,
  });

  @override
  State<CompetitionCoursesTab> createState() => _CompetitionCoursesTabState();
}

class _CompetitionCoursesTabState extends State<CompetitionCoursesTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searchOpen = false;
  String _courseSearchQuery = '';
  String _courseMosqueFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);

    final mosques = data.getMosques(gender: widget.gender);
    final branchMosqueIds = mosques.map((m) => m.id).toSet();
    var courses = data
        .getIntensiveCourses()
        .where((c) => branchMosqueIds.contains(c.mosqueId))
        .toList();

    final effectiveMosqueFilter =
        widget.externalMosqueFilter ?? _courseMosqueFilter;
    final effectiveSearch =
        (widget.externalSearchQuery ?? _courseSearchQuery).trim();

    if (effectiveMosqueFilter != 'all') {
      courses =
          courses.where((c) => c.mosqueId == effectiveMosqueFilter).toList();
    }

    if (effectiveSearch.isNotEmpty) {
      final q = effectiveSearch.toLowerCase();
      courses = courses
          .where(
            (c) =>
                c.name.toLowerCase().contains(q) ||
                (c.description?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }

    final activeColor =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final upcomingColor =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);

    final listContent = RefreshIndicator(
      onRefresh: () => data.syncWithSupabase(),
      child: courses.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                52,
                16,
                widget.bottomPadding + 22,
              ),
              children: [
                Center(
                  child: Text(
                    'لا توجد دورات مطابقة حالياً',
                    textAlign: TextAlign.center,
                    style: AppTypography.font(
                      fontSize: 14,
                      color: textSecondary,
                    ),
                  ),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                6,
                16,
                widget.bottomPadding + 22,
              ),
              itemCount: courses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final c = courses[idx];
                final mosque = data.getMosqueById(c.mosqueId);
                final startStr =
                    '${c.startDate.year}/${c.startDate.month}/${c.startDate.day}';
                final endStr =
                    '${c.endDate.year}/${c.endDate.month}/${c.endDate.day}';
                final isCounts = c.countsTowardsQuranProgress;
                final daysStr = c.daysOfWeek
                    .map(_getDayName)
                    .where((s) => s.isNotEmpty)
                    .join('، ');

                final now = DateTime.now();
                final isCurrent = !now.isBefore(c.startDate) &&
                    !now.isAfter(c.endDate.add(const Duration(days: 1)));
                final isUpcoming = now.isBefore(c.startDate);
                final statusLabel =
                    isCurrent ? 'جارية الآن' : (isUpcoming ? 'قريباً' : 'منتهية');
                final statusColor = isCurrent
                    ? activeColor
                    : (isUpcoming ? upcomingColor : textSecondary);

                return AdminCalmCard(
                  onTap: widget.onOpenCourseLeaderboard == null
                      ? null
                      : () => widget.onOpenCourseLeaderboard!(c.id),
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              c.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                                height: 1.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(
                                alpha: isDark ? 0.18 : 0.11,
                              ),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: statusColor.withValues(
                                  alpha: isDark ? 0.42 : 0.28,
                                ),
                              ),
                            ),
                            child: Text(
                              statusLabel,
                              style: AppTypography.font(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.mosque_outlined,
                            size: 14,
                            color: textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${mosque?.name ?? "المسجد"} • من $startStr إلى $endStr',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 12.2,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: primary.withValues(alpha: 0.82),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${daysStr.isEmpty ? "كل الأيام" : daysStr} • ${c.startTime ?? "16:00"} - ${c.endTime ?? "18:00"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w700,
                                color: textPrimary.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (c.description != null &&
                          c.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          c.description!.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontSize: 12.2,
                            color: textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Divider(height: 1, thickness: 0.85, color: dividerColor),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _CourseMetaTag(
                                  label: isCounts
                                      ? 'ضمن خطة الختمة'
                                      : 'نقاط تنافسية',
                                  accent: isCounts ? activeColor : upcomingColor,
                                  isDark: isDark,
                                ),
                                _CourseMetaTag(
                                  label: c.studentIds.isEmpty
                                      ? 'لعموم الطلاب'
                                      : '${c.studentIds.length} طالب',
                                  accent: textSecondary,
                                  isDark: isDark,
                                ),
                              ],
                            ),
                          ),
                          if (widget.onOpenCourseLeaderboard != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: MihrabGlass.cardFill(
                                  context,
                                  highlighted: true,
                                ),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: MihrabGlass.glowingBorder(
                                    context,
                                    highlighted: true,
                                  ),
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.emoji_events_outlined,
                                    size: 14,
                                    color: primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'الأبطال',
                                    style: AppTypography.font(
                                      fontSize: 11.8,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );

    if (widget.embedded) {
      return listContent;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الدورات القرآنية الاستثنائية',
          count: courses.length,
          bottomRow: Row(
            children: [
              AdminHeaderIconPill(
                tooltip: 'بحث',
                icon: Icons.search_rounded,
                active: _searchOpen || _courseSearchQuery.isNotEmpty,
                onTap: () => setState(() {
                  if (_searchOpen) {
                    _searchCtrl.clear();
                    _courseSearchQuery = '';
                    _searchOpen = false;
                  } else {
                    _searchOpen = true;
                  }
                }),
              ),
              if (mosques.length > 1) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: ValueKey('standalone_course_mosque_$_courseMosqueFilter'),
                    initialValue: _courseMosqueFilter,
                    style: AppTypography.font(fontSize: 13, color: textPrimary),
                    decoration: adminInputDecoration(
                      context,
                      label: 'المسجد',
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text(
                          'جميع المساجد',
                          style: AppTypography.font(
                            fontSize: 13,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      ...mosques.map(
                        (m) => DropdownMenuItem(
                          value: m.id,
                          child: Text(
                            m.name,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 13,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                    onChanged: (val) =>
                        setState(() => _courseMosqueFilter = val ?? 'all'),
                  ),
                ),
              ],
            ],
          ),
          extraBelow: _searchOpen
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextField(
                    controller: _searchCtrl,
                    style:
                        AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(
                      context,
                      label: 'بحث باسم الدورة...',
                      prefixIcon: Icons.search_rounded,
                    ),
                    onChanged: (val) =>
                        setState(() => _courseSearchQuery = val.trim()),
                  ),
                )
              : null,
        ),
        Expanded(child: listContent),
      ],
    );
  }
}

class _CourseMetaTag extends StatelessWidget {
  final String label;
  final Color accent;
  final bool isDark;

  const _CourseMetaTag({
    required this.label,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 0.85,
        ),
      ),
      child: Text(
        label,
        style: AppTypography.font(
          fontSize: 11.2,
          fontWeight: FontWeight.w700,
          color: accent,
        ),
      ),
    );
  }
}
