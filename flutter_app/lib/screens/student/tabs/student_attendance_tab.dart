import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../services/initiative_schedule.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// قسم «الحضور والالتزام» للطالب وولي الأمر:
/// - يفصل الدوام العادي للحلقة عن المبادرات بفلترة زجاجية أنيقة.
/// - يعرض ملخص الالتزام بأربعة مؤشرات هادئة (حاضر / متأخر / غائب / لم يرصد) بلا إيموجيات.
/// - يعرض سجل الجلسات في بطاقات زجاجية نظيفة بلا ترقيم متسلسل.
class StudentAttendanceTab extends StatefulWidget {
  final Student student;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const StudentAttendanceTab({
    super.key,
    required this.student,
    required this.isDark,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<StudentAttendanceTab> createState() => _StudentAttendanceTabState();
}

class _StudentAttendanceTabState extends State<StudentAttendanceTab> {
  String _selectedSource = 'regular';

  @override
  void didUpdateWidget(covariant StudentAttendanceTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.student.id != widget.student.id) {
      _selectedSource = 'regular';
    }
  }

  Future<void> _openSourcePicker(
    BuildContext context,
    List<Initiative> initiatives,
  ) async {
    final picked = await showMihrabGlassSheet<String>(
      context: context,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
        final textSecondary = isDark
            ? AppColors.darkTextSecondary
            : AppColors.lightTextSecondary;

        return MihrabGlassSheetContainer(
          title: 'عرض سجل الحضور',
          icon: Icons.tune_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SourceOptionTile(
                title: 'الدوام العادي (الحلقة القرآنية)',
                icon: Icons.calendar_month_outlined,
                selected: _selectedSource == 'regular',
                primary: primary,
                textPrimary: textPrimary,
                textSecondary: textSecondary,
                isDark: isDark,
                onTap: () => Navigator.of(sheetCtx).pop('regular'),
              ),
              for (final init in initiatives) ...[
                const SizedBox(height: 8),
                _SourceOptionTile(
                  title: init.isActive ? init.name : '${init.name} (منتهية)',
                  subtitle:
                      '${InitiativeSchedule.formatTiming(init)} • ${init.formattedDays}',
                  icon: Icons.flag_outlined,
                  selected: _selectedSource == init.id,
                  primary: primary,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  isDark: isDark,
                  onTap: () => Navigator.of(sheetCtx).pop(init.id),
                ),
              ],
            ],
          ),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => _selectedSource = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDarkTheme = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        isDarkTheme ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDarkTheme ? 0.20 : 0.13);

    final presentColor = isDarkTheme
        ? const Color(0xFF5EB892)
        : const Color(0xFF2D8561);
    final lateColor = isDarkTheme
        ? const Color(0xFFD8AE62)
        : const Color(0xFFA6782A);
    final absentColor = isDarkTheme
        ? const Color(0xFFD97E7E)
        : const Color(0xFFB54E4E);
    final neutralColor = textSecondary;

    final initiatives = data.getInitiativesForStudent(widget.student);
    if (_selectedSource != 'regular' &&
        !initiatives.any((i) => i.id == _selectedSource)) {
      _selectedSource = 'regular';
    }

    final selectedInitiative = _selectedSource == 'regular'
        ? null
        : initiatives.where((i) => i.id == _selectedSource).firstOrNull;

    final summary = selectedInitiative == null
        ? data.getStudentAttendanceSummary(widget.student.id)
        : data.getStudentInitiativeSummary(
            widget.student.id,
            selectedInitiative.id,
          );

    final rate = summary['attendanceRate'] as String;
    final total = summary['total'] as int;
    final present = summary['present'] as int;
    final late = summary['late'] as int;
    final absent = summary['absent'] as int;
    final unrecorded = (summary['unrecorded'] as int?) ?? 0;
    final todayStatus = (summary['todayStatus'] as String?) ?? 'unrecorded';
    final isScheduledToday = (summary['isScheduledToday'] as bool?) ?? false;

    final List<({String date, String status, String? notes})> timelineEntries;
    if (selectedInitiative == null) {
      final list = (summary['timeline'] as List<AttendanceRecord>?) ??
          (summary['records'] as List<AttendanceRecord>);
      timelineEntries = [
        for (final r in list)
          (date: r.sessionDate, status: r.status, notes: r.notes),
      ];
    } else {
      final list = (summary['timeline'] as List<InitiativeAttendanceRecord>?) ??
          (summary['records'] as List<InitiativeAttendanceRecord>);
      timelineEntries = [
        for (final r in list)
          (date: r.sessionDate, status: r.status, notes: r.notes),
      ];
    }

    final sourceTitle = selectedInitiative == null
        ? 'الدوام العادي'
        : selectedInitiative.name;

    final topBadgeLabel = selectedInitiative == null
        ? (total > 0 ? '$rate% التزام' : 'لم يُرصد بعد')
        : (late > 0 ? '$present حضور • $late متأخر' : '$present حضور');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الحضور والالتزام',
          onBack: widget.onBack,
          bottomRow: initiatives.isNotEmpty
              ? Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AdminHeaderActionPill(
                      key: const ValueKey('studentAttendanceFilterPill'),
                      label: sourceTitle,
                      icon: selectedInitiative == null
                          ? Icons.calendar_month_outlined
                          : Icons.flag_outlined,
                      filled: selectedInitiative != null,
                      showActiveDot: selectedInitiative != null,
                      onTap: () => _openSourcePicker(context, initiatives),
                    ),
                  ],
                )
              : null,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.syncWithSupabase(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                6,
                16,
                widget.bottomPadding + 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  // بطاقة ملخص الحضور
                  AdminCalmCard(
                    borderRadius: 18,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sourceTitle,
                                    style: AppTypography.font(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  if (selectedInitiative != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      '${InitiativeSchedule.formatTiming(selectedInitiative)} • ${selectedInitiative.formattedDays}',
                                      style: AppTypography.font(
                                        fontSize: 11.8,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: primary.withValues(
                                  alpha: isDarkTheme ? 0.18 : 0.11,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                topBadgeLabel,
                                style: AppTypography.font(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (isScheduledToday && todayStatus == 'unrecorded') ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDarkTheme
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'اليوم: لم يرصد بعد',
                                style: AppTypography.font(
                                  fontSize: 11.4,
                                  fontWeight: FontWeight.w700,
                                  color: textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Divider(height: 1, thickness: 0.9, color: hairline),
                        const SizedBox(height: 10),
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              _MetricCell(
                                value: '$present',
                                label: 'حاضر',
                                color: presentColor,
                                textSecondary: textSecondary,
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 0.9,
                                color: hairline,
                              ),
                              _MetricCell(
                                value: '$late',
                                label: 'متأخر',
                                color: lateColor,
                                textSecondary: textSecondary,
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 0.9,
                                color: hairline,
                              ),
                              _MetricCell(
                                value: '$absent',
                                label: 'غائب',
                                color: absentColor,
                                textSecondary: textSecondary,
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 0.9,
                                color: hairline,
                              ),
                              _MetricCell(
                                value: '$unrecorded',
                                label: 'لم يرصد',
                                color: neutralColor,
                                textSecondary: textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // عنوان سجل الجلسات
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        selectedInitiative == null
                            ? 'سجل الجلسات'
                            : 'سجل أيام المبادرة',
                        style: AppTypography.font(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        '$total مرصود${unrecorded > 0 ? " • $unrecorded لم يرصد" : ""}',
                        style: AppTypography.font(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (timelineEntries.isEmpty)
                    AdminCalmCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 26,
                      ),
                      child: Center(
                        child: Text(
                          selectedInitiative == null
                              ? 'لا يوجد سجل حضور مسجل حتى الآن'
                              : 'لم يُرصد حضور في هذه المبادرة حتى الآن',
                          textAlign: TextAlign.center,
                          style: AppTypography.font(
                            fontSize: 13.2,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    MihrabResponsiveGrid(
                      maxColumns: 2,
                      twoColAt: 680,
                      horizontalGap: 10,
                      verticalGap: 8,
                      children: [
                        for (final entry in timelineEntries)
                          _AttendanceRowCard(
                            date: entry.date,
                            status: entry.status,
                            notes: entry.notes,
                            isDark: isDarkTheme,
                            presentColor: presentColor,
                            lateColor: lateColor,
                            absentColor: absentColor,
                            neutralColor: neutralColor,
                          ),
                      ],
                    ),
                ],
              ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SourceOptionTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final bool selected;
  final Color primary;
  final Color textPrimary;
  final Color textSecondary;
  final bool isDark;
  final VoidCallback onTap;

  const _SourceOptionTile({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.selected,
    required this.primary,
    required this.textPrimary,
    required this.textSecondary,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCalmCard(
      onTap: onTap,
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Icon(
            icon,
            size: 19,
            color: selected ? primary : textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.font(
                    fontSize: 13.8,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? primary : textPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTypography.font(
                      fontSize: 11.4,
                      color: textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, size: 19, color: primary),
        ],
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final Color textSecondary;

  const _MetricCell({
    required this.value,
    required this.label,
    required this.color,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: AppTypography.font(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: AppTypography.font(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceRowCard extends StatelessWidget {
  final String date;
  final String status;
  final String? notes;
  final bool isDark;
  final Color presentColor;
  final Color lateColor;
  final Color absentColor;
  final Color neutralColor;

  const _AttendanceRowCard({
    required this.date,
    required this.status,
    required this.notes,
    required this.isDark,
    required this.presentColor,
    required this.lateColor,
    required this.absentColor,
    required this.neutralColor,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final String statusText;
    final Color statusColor;
    switch (status) {
      case 'present':
        statusText = 'حاضر';
        statusColor = presentColor;
        break;
      case 'late':
        statusText = 'متأخر';
        statusColor = lateColor;
        break;
      case 'absent':
        statusText = 'غائب';
        statusColor = absentColor;
        break;
      case 'excused':
        statusText = 'بعذر';
        statusColor = neutralColor;
        break;
      default:
        statusText = 'لم يرصد';
        statusColor = neutralColor;
    }

    return AdminCalmCard(
      borderRadius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  date,
                  style: AppTypography.font(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                if (notes != null && notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    notes!.trim(),
                    style: AppTypography.font(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: statusColor.withValues(alpha: isDark ? 0.36 : 0.24),
              ),
            ),
            child: Text(
              statusText,
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
