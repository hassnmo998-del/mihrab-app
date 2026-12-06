import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/widgets.dart';
import '../../../services/data_service.dart';
import '../../../services/initiative_schedule.dart';

/// تبويب «سجل الحضور والالتزام» في شاشة الطالب/ولي الأمر:
/// - يعرض الدوام العادي للحلقة منفصلاً تماماً عن المبادرات.
/// - عند وجود مبادرات مشمول بها الطالب، تظهر فلترة واضحة لاختيار «الدوام العادي»
///   أو أي مبادرة لمتابعة حضورها وحدها.
/// - يُظهر صراحةً «لم يرصد» للأيام المجدولة التي لم يُرصد فيها حضور أو غياب بعد.
class StudentAttendanceTab extends StatefulWidget {
  final Student student;
  final bool isDark;

  const StudentAttendanceTab({
    super.key,
    required this.student,
    required this.isDark,
  });

  @override
  State<StudentAttendanceTab> createState() => _StudentAttendanceTabState();
}

class _StudentAttendanceTabState extends State<StudentAttendanceTab> {
  String _selectedSource = 'regular'; // 'regular' أو معرّف المبادرة

  @override
  void didUpdateWidget(covariant StudentAttendanceTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.student.id != widget.student.id) {
      _selectedSource = 'regular';
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDarkTheme ? Colors.white12 : Colors.black12;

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
        for (final r in list) (date: r.sessionDate, status: r.status, notes: r.notes),
      ];
    } else {
      final list = (summary['timeline'] as List<InitiativeAttendanceRecord>?) ??
          (summary['records'] as List<InitiativeAttendanceRecord>);
      timelineEntries = [
        for (final r in list) (date: r.sessionDate, status: r.status, notes: r.notes),
      ];
    }

    final headerTitle = selectedInitiative == null
        ? 'سجل الالتزام والحضور بالحلقة'
        : 'سجل حضور مبادرة: ${selectedInitiative.name}';

    final headerSubtitle = selectedInitiative == null
        ? 'متابعة دورية وتفصيلية لحضور الطالب في جلسات الحلقة (الدوام العادي).'
        : '${InitiativeSchedule.formatTiming(selectedInitiative)} • ${selectedInitiative.formattedDays} • ${InitiativeSchedule.formatPeriod(selectedInitiative)}';

    final topBadgeLabel = selectedInitiative == null
        ? (total > 0 ? '$rate% نسبة الالتزام' : 'لم يُرصد بعد')
        : (late > 0 ? '$present حضور • $late متأخر' : '$present حضور');

    return RefreshIndicator(
      onRefresh: () => data.syncWithSupabase(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // فلتر التبديل بين الدوام العادي والمبادرات (يظهر عند وجود مبادرات)
            if (initiatives.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey('std_att_src_${widget.student.id}_$_selectedSource'),
                  initialValue: _selectedSource,
                  decoration: InputDecoration(
                    labelText: 'عرض سجل الحضور حسب',
                    prefixIcon: Icon(
                      _selectedSource == 'regular'
                          ? Icons.calendar_month_outlined
                          : Icons.flag_rounded,
                      size: 20,
                      color: AppColors.terracottaPrimary,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'regular',
                      child: Text(
                        'الدوام العادي (الحلقة القرآنية)',
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleBold(context, fontSize: 13.5),
                      ),
                    ),
                    ...initiatives.map((init) {
                      final suffix = init.isActive ? '' : ' (منتهية)';
                      return DropdownMenuItem(
                        value: init.id,
                        child: Text(
                          'مبادرة: ${init.name}$suffix',
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyRegular(context, fontSize: 13.5),
                        ),
                      );
                    }),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedSource = v);
                  },
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Header Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    headerTitle,
                    style: AppTypography.verveHeaderTitle(context),
                  ),
                  UnifiedBadge(
                    label: topBadgeLabel,
                    backgroundColor: AppColors.terracottaPrimary.withValues(alpha: 0.1),
                    textColor: AppColors.terracottaPrimary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                headerSubtitle,
                style: AppTypography.verveSubtitle(context),
              ),
            ),
            if (isScheduledToday && todayStatus == 'unrecorded') ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: UnifiedBadge(
                    label: 'حالة اليوم: لم يرصد بعد',
                    backgroundColor: isDarkTheme
                        ? Colors.white10
                        : const Color(0xFFF1F5F9),
                    textColor: isDarkTheme
                        ? Colors.white70
                        : AppColors.obsidianEspresso,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Verve Open Metrics Row (حاضر / متأخر / غائب / لم يرصد)
            Divider(height: 1, thickness: 0.8, color: dividerColor),
            IntrinsicHeight(
              child: Row(
                children: [
                  _metricCell(
                    context,
                    value: '$present',
                    label: 'حاضر ✅',
                    color: Colors.green.shade700,
                  ),
                  VerticalDivider(width: 1, thickness: 0.8, color: dividerColor),
                  _metricCell(
                    context,
                    value: '$late',
                    label: 'متأخر ⏳',
                    color: AppColors.goldDark,
                  ),
                  VerticalDivider(width: 1, thickness: 0.8, color: dividerColor),
                  _metricCell(
                    context,
                    value: '$absent',
                    label: 'غائب ❌',
                    color: Colors.redAccent,
                  ),
                  VerticalDivider(width: 1, thickness: 0.8, color: dividerColor),
                  _metricCell(
                    context,
                    value: '$unrecorded',
                    label: 'لم يرصد ⚪',
                    color: isDarkTheme ? Colors.white70 : Colors.blueGrey.shade700,
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 0.8, color: dividerColor),
            const SizedBox(height: 24),

            // Detailed Attendance History Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    selectedInitiative == null
                        ? 'سجل الجلسات السابقة'
                        : 'سجل أيام المبادرة',
                    style: AppTypography.verveHeaderTitle(context),
                  ),
                  Text(
                    '$total مرصود${unrecorded > 0 ? " • $unrecorded لم يرصد" : ""}',
                    style: AppTypography.bodyRegular(context, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Open Attendance Timeline
            if (timelineEntries.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    selectedInitiative == null
                        ? 'لا يوجد سجل حضور مسجل للطالب حتى الآن'
                        : 'لم يُرصد حضور للطالب في هذه المبادرة حتى الآن',
                    style: AppTypography.verveSubtitle(context),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: timelineEntries.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, thickness: 0.8, color: dividerColor),
                itemBuilder: (ctx, idx) {
                  final rec = timelineEntries[idx];
                  final serialNumber = (idx + 1).toString().padLeft(2, '0');

                  String statusText = 'حاضر ✅';
                  Color statusBg = Colors.green.withValues(alpha: 0.1);
                  Color statusColor = Colors.green.shade800;

                  if (rec.status == 'late') {
                    statusText = 'متأخر ⏳';
                    statusBg = AppColors.gold.withValues(alpha: 0.15);
                    statusColor = AppColors.goldDark;
                  } else if (rec.status == 'absent') {
                    statusText = 'غائب ❌';
                    statusBg = Colors.redAccent.withValues(alpha: 0.1);
                    statusColor = Colors.redAccent;
                  } else if (rec.status == 'excused') {
                    statusText = 'غياب بعذر';
                    statusBg = Colors.blueGrey.withValues(alpha: 0.12);
                    statusColor = Colors.blueGrey.shade700;
                  } else if (rec.status == 'unrecorded') {
                    statusText = 'لم يرصد ⚪';
                    statusBg = isDarkTheme ? Colors.white10 : const Color(0xFFF1F5F9);
                    statusColor = isDarkTheme ? Colors.white70 : Colors.blueGrey.shade700;
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text(
                            serialNumber,
                            style: AppTypography.verveNumber(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'تاريخ: ${rec.date}',
                                style: AppTypography.verveTitle(context),
                              ),
                              if (rec.notes != null && rec.notes!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  rec.notes!,
                                  style: AppTypography.verveSubtitle(context),
                                ),
                              ],
                            ],
                          ),
                        ),
                        UnifiedBadge(
                          label: statusText,
                          backgroundColor: statusBg,
                          textColor: statusColor,
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _metricCell(
    BuildContext context, {
    required String value,
    required String label,
    required Color color,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 4),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: AppTypography.verveNumber(context).copyWith(
                  fontSize: 28,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: AppTypography.verveSubtitle(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
