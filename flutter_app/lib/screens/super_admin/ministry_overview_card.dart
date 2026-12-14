import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/datasources/ministry_remote.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../admin/widgets/admin_glass_sheets.dart';

/// بطاقة الإحصائيات المدمجة للمنصة في لوحة المشرف العام:
/// تجمع أرقام الخادم الشاملة ومؤشرات النشاط والمتوسطات وتوزيع المدن في تصميم زجاجي هادئ وبلا حشو.
class MinistryOverviewCard extends StatelessWidget {
  final MinistryOverview overview;
  final String? selectedCity;
  final ValueChanged<String?> onCity;

  /// إحصائيات إضافية اختيارية تُدمج من البيانات المتاحة (دروس عامة / أرشيف).
  final int? publicLessonsCount;
  final int? archivedLessonsCount;

  const MinistryOverviewCard({
    super.key,
    required this.overview,
    required this.selectedCity,
    required this.onCity,
    this.publicLessonsCount,
    this.archivedLessonsCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);

    final activePct = overview.mosques > 0
        ? '${((overview.activeMosques7d / overview.mosques) * 100).round()}%'
        : '0%';
    final avgPerHalaqa = overview.halaqat > 0
        ? (overview.students / overview.halaqat).toStringAsFixed(1)
        : '0';

    final tiles = <_StatTileSpec>[
      _StatTileSpec(
        icon: Icons.mosque_outlined,
        label: 'إجمالي المساجد',
        value: '${overview.mosques}',
        accent: primary,
      ),
      _StatTileSpec(
        icon: Icons.groups_outlined,
        label: 'الطلاب',
        value: '${overview.students}',
        accent: isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561),
      ),
      _StatTileSpec(
        icon: Icons.person_outline_rounded,
        label: 'المشايخ',
        value: '${overview.sheikhs}',
        accent: isDark ? const Color(0xFF7CB0D8) : const Color(0xFF3A7CA5),
      ),
      _StatTileSpec(
        icon: Icons.menu_book_outlined,
        label: 'الحلقات',
        value: '${overview.halaqat}',
        accent: isDark ? const Color(0xFFE0B866) : const Color(0xFFA6782A),
      ),
      _StatTileSpec(
        icon: Icons.how_to_reg_outlined,
        label: 'حضور اليوم',
        value: '${overview.attendanceToday}',
        accent: isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561),
      ),
      _StatTileSpec(
        icon: Icons.bolt_rounded,
        label: 'نشطة هذا الأسبوع',
        value: '${overview.activeMosques7d}',
        accent: primary,
      ),
      _StatTileSpec(
        icon: Icons.pie_chart_outline_rounded,
        label: 'نسبة النشاط',
        value: activePct,
        accent: isDark ? const Color(0xFFE0B866) : const Color(0xFFA6782A),
      ),
      _StatTileSpec(
        icon: Icons.add_business_outlined,
        label: 'جديدة (30 يوماً)',
        value: '${overview.newMosques30d}',
        accent: isDark ? const Color(0xFF7CB0D8) : const Color(0xFF3A7CA5),
      ),
      _StatTileSpec(
        icon: Icons.man_outlined,
        label: 'مساجد الرجال',
        value: '${overview.mosquesMen}',
        accent: primary,
      ),
      _StatTileSpec(
        icon: Icons.female_rounded,
        label: 'أقسام نسائية',
        value: '${overview.mosquesWomen}',
        accent: isDark ? const Color(0xFFC98BA8) : const Color(0xFF9B5B78),
      ),
      _StatTileSpec(
        icon: Icons.analytics_outlined,
        label: 'متوسط طلاب الحلقة',
        value: avgPerHalaqa,
        accent: textSecondary,
      ),
      _StatTileSpec(
        icon: Icons.location_city_outlined,
        label: 'المدن المغطاة',
        value: '${overview.cities.length}',
        accent: textSecondary,
      ),
      if (publicLessonsCount != null && publicLessonsCount! > 0)
        _StatTileSpec(
          icon: Icons.campaign_outlined,
          label: 'مجالس العلم',
          value: '$publicLessonsCount',
          accent: isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561),
        ),
      if (archivedLessonsCount != null && archivedLessonsCount! > 0)
        _StatTileSpec(
          icon: Icons.podcasts_rounded,
          label: 'دروس مسجّلة',
          value: '$archivedLessonsCount',
          accent: isDark ? const Color(0xFFE0B866) : const Color(0xFFA6782A),
        ),
    ];

    return AdminCalmCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: primary),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.50 : 0.35),
                  ),
                ),
                child: Icon(Icons.insights_outlined, size: 18, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'إحصائيات المنصة الشاملة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 620 ? 4 : 2;
              final w = (c.maxWidth - (cols - 1) * 8) / cols;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in tiles)
                    SizedBox(
                      width: w,
                      child: _StatTile(
                        spec: t,
                        isDark: isDark,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                ],
              );
            },
          ),
          if (overview.cities.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, thickness: 0.9, color: hairline),
            const SizedBox(height: 11),
            Text(
              'المساجد حسب المدينة',
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: FontWeight.w700,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final c in overview.cities.take(12))
                  _CityFilterPill(
                    label: '${c.city} (${c.mosques})',
                    selected: selectedCity == c.city,
                    isDark: isDark,
                    onTap: () => onCity(selectedCity == c.city ? null : c.city),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatTileSpec {
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  const _StatTileSpec({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });
}

class _StatTile extends StatelessWidget {
  final _StatTileSpec spec;
  final bool isDark;
  final Color textPrimary;
  final Color textSecondary;

  const _StatTile({
    required this.spec,
    required this.isDark,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final base = isDark ? AppColors.darkCard : Colors.white;
    final fill = Color.alphaBlend(
      spec.accent.withValues(alpha: isDark ? 0.11 : 0.055),
      base,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: spec.accent.withValues(alpha: isDark ? 0.30 : 0.20),
          width: 0.9,
        ),
      ),
      child: Row(
        children: [
          Icon(spec.icon, size: 18, color: spec.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    spec.value,
                    maxLines: 1,
                    style: AppTypography.font(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: textPrimary,
                    ),
                  ),
                ),
                Text(
                  spec.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CityFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _CityFilterPill({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: selected),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: selected),
              width: selected ? 1.3 : 0.9,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.font(
              fontSize: 11.4,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected
                  ? (isDark ? Colors.white : primary)
                  : textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
