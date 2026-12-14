import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

class SheikhAttendanceTab extends StatefulWidget {
  final Sheikh sheikh;
  final List<Student> students;
  final List<Halaqa> halaqat;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const SheikhAttendanceTab({
    super.key,
    required this.sheikh,
    required this.students,
    required this.halaqat,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<SheikhAttendanceTab> createState() => _SheikhAttendanceTabState();
}

class _SheikhAttendanceTabState extends State<SheikhAttendanceTab> {
  DateTime _attendanceDate = DateTime.now();
  bool _enableAttendancePoints = false;
  int _presentPoints = 5;
  int _latePoints = 2;
  int _absentPoints = 0;

  @override
  void initState() {
    super.initState();
    _loadPointsSettings();
  }

  Future<void> _loadPointsSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sheikhId = widget.sheikh.id;
      if (mounted) {
        setState(() {
          _enableAttendancePoints =
              prefs.getBool('att_points_enabled_$sheikhId') ?? false;
          _presentPoints = prefs.getInt('att_points_present_$sheikhId') ??
              widget.sheikh.defaultAttendancePoints;
          _latePoints = prefs.getInt('att_points_late_$sheikhId') ?? 2;
          _absentPoints = prefs.getInt('att_points_absent_$sheikhId') ?? 0;
        });
      }
    } catch (_) {}
  }

  void _showAttendancePointsSheet(BuildContext context, DataService data) {
    bool tempEnable = _enableAttendancePoints;
    final presentCtrl = TextEditingController(text: _presentPoints.toString());
    final lateCtrl = TextEditingController(text: _latePoints.toString());
    final absentCtrl = TextEditingController(text: _absentPoints.toString());

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setMState) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

          return MihrabGlassSheetContainer(
            title: 'نقاط الحضور والغياب',
            icon: Icons.tune_rounded,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.08 : 0.045),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.28 : 0.16),
                    ),
                  ),
                  child: SwitchListTile(
                    title: Text(
                      'احتساب نقاط الحضور تلقائياً',
                      style: AppTypography.font(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'عند الإيقاف يُسجّل الحضور والغياب فقط دون منح نقاط',
                      style: AppTypography.font(
                        fontSize: 11.8,
                        color: textSecondary,
                      ),
                    ),
                    value: tempEnable,
                    activeThumbColor: Colors.white,
                    activeTrackColor: primary,
                    inactiveThumbColor:
                        isDark ? Colors.white70 : Colors.grey.shade600,
                    inactiveTrackColor: isDark
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.black.withValues(alpha: 0.10),
                    trackOutlineColor:
                        const WidgetStatePropertyAll(Colors.transparent),
                    onChanged: (v) => setMState(() => tempEnable = v),
                  ),
                ),
                if (tempEnable) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: presentCtrl,
                    keyboardType: TextInputType.number,
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(
                      ctx,
                      label: 'نقاط الحاضر',
                    ).copyWith(suffixText: 'نقطة'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: lateCtrl,
                    keyboardType: TextInputType.number,
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(
                      ctx,
                      label: 'نقاط المتأخر',
                    ).copyWith(suffixText: 'نقطة'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: absentCtrl,
                    keyboardType: TextInputType.number,
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(
                      ctx,
                      label: 'نقاط الغائب (عادة صفر)',
                    ).copyWith(suffixText: 'نقطة'),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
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
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                ),
                onPressed: () {
                  final newEnable = tempEnable;
                  int points(String text, int fallback) {
                    final value = int.tryParse(text.trim()) ?? fallback;
                    return value < 0 ? 0 : value;
                  }

                  final newPresent = points(presentCtrl.text, 5);
                  final newLate = points(lateCtrl.text, 2);
                  final newAbsent = points(absentCtrl.text, 0);

                  setState(() {
                    _enableAttendancePoints = newEnable;
                    _presentPoints = newPresent;
                    _latePoints = newLate;
                    _absentPoints = newAbsent;
                  });

                  SharedPreferences.getInstance().then((prefs) {
                    final sheikhId = widget.sheikh.id;
                    prefs.setBool('att_points_enabled_$sheikhId', newEnable);
                    prefs.setInt('att_points_present_$sheikhId', newPresent);
                    prefs.setInt('att_points_late_$sheikhId', newLate);
                    prefs.setInt('att_points_absent_$sheikhId', newAbsent);
                  }).catchError((_) {});

                  data.updateSheikh(
                    sheikhId: widget.sheikh.id,
                    fullName: widget.sheikh.fullName,
                    phone: widget.sheikh.phone,
                    profileImageUrl: widget.sheikh.profileImageUrl,
                    defaultAttendancePoints: newPresent,
                  );

                  Navigator.pop(ctx);
                },
                child: Text(
                  'حفظ',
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
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final d = await showDatePicker(
      context: context,
      initialDate: _attendanceDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
    );
    if (d != null && mounted) {
      setState(() => _attendanceDate = d);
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

    final dateStr = DateFormat('yyyy-MM-dd').format(_attendanceDate);
    final displayDateStr = DateFormat('yyyy/MM/dd').format(_attendanceDate);
    final activeHalaqa = widget.halaqat.firstOrNull;
    final now = DateTime.now();
    final isToday = _attendanceDate.year == now.year &&
        _attendanceDate.month == now.month &&
        _attendanceDate.day == now.day;
    final isScheduledToday =
        activeHalaqa != null && activeHalaqa.isScheduledToday();

    final sessionLabel = isToday
        ? (isScheduledToday
            ? 'جلسة اليوم مجدولة • ${activeHalaqa.formattedDays}'
            : 'جلسة إضافية • ${activeHalaqa?.formattedDays ?? "غير محدد"}')
        : 'جلسة تاريخ $displayDateStr';

    final presentColor =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final lateColor =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final absentColor =
        isDark ? const Color(0xFFD97E7E) : const Color(0xFFB54E4E);
    final buttonRadius = BorderRadius.circular(11);
    final unselectedBg = MihrabGlass.cardFill(context);
    final unselectedBorder =
        primary.withValues(alpha: isDark ? 0.24 : 0.16);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'رصد الحضور',
          count: widget.students.length,
          onBack: widget.onBack,
          bottomRow: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // سطر جلسة اليوم مباشرة على التدرّج بلا غلاف وبألوان هادئة
              Row(
                children: [
                  Icon(
                    isScheduledToday
                        ? Icons.event_available_rounded
                        : Icons.schedule_rounded,
                    size: 14.5,
                    color: isScheduledToday
                        ? primary.withValues(alpha: isDark ? 0.85 : 0.78)
                        : textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      sessionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12.6,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // نقاط الحضور والتاريخ بالتصميم الزجاجي الجديد تحتهما
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AdminHeaderActionPill(
                    key: const ValueKey('sheikhAttendancePointsButton'),
                    label: _enableAttendancePoints
                        ? 'نقاط الحضور (+$_presentPoints)'
                        : 'نقاط الحضور',
                    icon: Icons.tune_rounded,
                    showActiveDot: _enableAttendancePoints,
                    onTap: () => _showAttendancePointsSheet(context, data),
                  ),
                  AdminHeaderActionPill(
                    key: const ValueKey('sheikhAttendanceDateButton'),
                    label: displayDateStr,
                    icon: Icons.calendar_today_outlined,
                    onTap: () => _pickDate(context),
                  ),
                ],
              ),
            ],
          ),
        ),

        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: widget.students.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      48,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    children: [
                      Center(
                        child: Text(
                          'لا يوجد طلاب مسجلون في حلقاتك حالياً',
                          style: AppTypography.font(
                            fontSize: 14,
                            color: textSecondary,
                          ),
                          textAlign: TextAlign.center,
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
                      widget.bottomPadding + 20,
                    ),
                    maxColumns: 2,
                    twoColAt: 720,
                    maxContentWidth: 1160,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: widget.students.length,
                    itemBuilder: (context, idx) {
                      final student = widget.students[idx];
                      final existingAtt = data
                          .getAttendanceForDate(student.halaqaId, dateStr)
                          .where((a) => a.studentId == student.id)
                          .firstOrNull;
                      final currentStatus = existingAtt?.status;

                      final (String? statusText, Color statusColor) =
                          switch (currentStatus) {
                        'present' => ('حاضر', presentColor),
                        'late' => ('متأخر', lateColor),
                        'absent' => ('غائب', absentColor),
                        _ => (null, textSecondary),
                      };

                      return AdminCalmCard(
                        padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // الاسم فقط + الصورة (بلا ترقيم وبلا عدد نقاط)
                            Row(
                              children: [
                                ProfileImagePicker(
                                  radius: 20,
                                  isEditable: false,
                                  initialImageUrl: student.profileImageUrl,
                                  fallbackName: student.fullName,
                                  onImageChanged: (_) {},
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    student.fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                if (statusText != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(
                                        alpha: isDark ? 0.18 : 0.10,
                                      ),
                                      borderRadius: BorderRadius.circular(9),
                                      border: Border.all(
                                        color: statusColor.withValues(
                                          alpha: isDark ? 0.40 : 0.26,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      statusText,
                                      style: AppTypography.font(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 11),
                            Divider(
                              height: 1,
                              thickness: 0.75,
                              color: primary.withValues(
                                alpha: isDark ? 0.18 : 0.12,
                              ),
                            ),
                            const SizedBox(height: 9),

                            // الأزرار الثلاثة تحت الفاصل بزوايا ناعمة وألوان هادئة غير فاقعة
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: currentStatus == 'present'
                                          ? presentColor.withValues(
                                              alpha: isDark ? 0.22 : 0.13,
                                            )
                                          : unselectedBg,
                                      foregroundColor: currentStatus == 'present'
                                          ? presentColor
                                          : textSecondary,
                                      elevation: 0,
                                      shadowColor: Colors.transparent,
                                      side: BorderSide(
                                        color: currentStatus == 'present'
                                            ? presentColor.withValues(
                                                alpha: isDark ? 0.56 : 0.42,
                                              )
                                            : unselectedBorder,
                                        width: currentStatus == 'present'
                                            ? 1.25
                                            : 0.95,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: buttonRadius,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 9,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      data.recordAttendance(
                                        studentId: student.id,
                                        halaqaId: student.halaqaId,
                                        sessionDate: dateStr,
                                        status: 'present',
                                        pointsEarned: _enableAttendancePoints
                                            ? _presentPoints
                                            : 0,
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            _enableAttendancePoints
                                                ? 'تم رصد حضور ${student.fullName} (+$_presentPoints نقطة)'
                                                : 'تم رصد حضور ${student.fullName}',
                                          ),
                                          duration: const Duration(
                                            milliseconds: 700,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      'حاضر',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.6,
                                        fontWeight: currentStatus == 'present'
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        color: currentStatus == 'present'
                                            ? presentColor
                                            : textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: currentStatus == 'late'
                                          ? lateColor.withValues(
                                              alpha: isDark ? 0.22 : 0.13,
                                            )
                                          : unselectedBg,
                                      side: BorderSide(
                                        color: currentStatus == 'late'
                                            ? lateColor.withValues(
                                                alpha: isDark ? 0.56 : 0.42,
                                              )
                                            : unselectedBorder,
                                        width: currentStatus == 'late'
                                            ? 1.25
                                            : 0.95,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: buttonRadius,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 9,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      data.recordAttendance(
                                        studentId: student.id,
                                        halaqaId: student.halaqaId,
                                        sessionDate: dateStr,
                                        status: 'late',
                                        pointsEarned: _enableAttendancePoints
                                            ? _latePoints
                                            : 0,
                                      );
                                    },
                                    child: Text(
                                      'متأخر',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.6,
                                        fontWeight: currentStatus == 'late'
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        color: currentStatus == 'late'
                                            ? lateColor
                                            : textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: currentStatus == 'absent'
                                          ? absentColor.withValues(
                                              alpha: isDark ? 0.22 : 0.13,
                                            )
                                          : unselectedBg,
                                      side: BorderSide(
                                        color: currentStatus == 'absent'
                                            ? absentColor.withValues(
                                                alpha: isDark ? 0.56 : 0.42,
                                              )
                                            : unselectedBorder,
                                        width: currentStatus == 'absent'
                                            ? 1.25
                                            : 0.95,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: buttonRadius,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 9,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      data.recordAttendance(
                                        studentId: student.id,
                                        halaqaId: student.halaqaId,
                                        sessionDate: dateStr,
                                        status: 'absent',
                                        pointsEarned: _enableAttendancePoints
                                            ? _absentPoints
                                            : 0,
                                      );
                                    },
                                    child: Text(
                                      'غائب',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.6,
                                        fontWeight: currentStatus == 'absent'
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        color: currentStatus == 'absent'
                                            ? absentColor
                                            : textSecondary,
                                      ),
                                    ),
                                  ),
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
