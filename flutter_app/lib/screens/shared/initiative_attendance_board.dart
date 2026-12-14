import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../presentation/widgets/profile_image_picker.dart';
import '../../services/data_service.dart';
import '../../services/initiative_schedule.dart';
import '../admin/widgets/admin_glass_sheets.dart';

/// شاشة موحّدة لرصد حضور المبادرة وعرض ترتيبها بالحضور بالستايل الزجاجي الهادئ؛
/// تُستخدم في كلٍّ من تبويب المبادرات لدى الإدارة وتبويب المبادرات لدى الشيخ.
class InitiativeAttendanceBoard extends StatefulWidget {
  final List<Initiative> initiatives;
  final List<Halaqa> halaqat;
  final String? initialInitiativeId;
  final String? recorderLabel;
  final bool isDark;
  final double bottomPadding;

  const InitiativeAttendanceBoard({
    super.key,
    required this.initiatives,
    required this.halaqat,
    this.initialInitiativeId,
    this.recorderLabel,
    this.isDark = false,
    this.bottomPadding = 20,
  });

  @override
  State<InitiativeAttendanceBoard> createState() =>
      _InitiativeAttendanceBoardState();
}

class _InitiativeAttendanceBoardState extends State<InitiativeAttendanceBoard> {
  String? _selectedInitiativeId;
  int _subMode = 0; // 0: رصد الحضور، 1: ترتيب المبادرة (بالحضور)
  DateTime _selectedDate = DateTime.now();

  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  String _searchQuery = '';
  String _halaqaFilter = 'all';

  // فلاتر فترة الترتيب
  String _rankRange = 'all'; // 'all', 'week', 'month', 'custom'
  DateTime? _rankStart;
  DateTime? _rankEnd;

  @override
  void initState() {
    super.initState();
    _selectedInitiativeId =
        widget.initialInitiativeId ?? widget.initiatives.firstOrNull?.id;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant InitiativeAttendanceBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialInitiativeId != null &&
        widget.initialInitiativeId != oldWidget.initialInitiativeId &&
        widget.initiatives.any((i) => i.id == widget.initialInitiativeId)) {
      _selectedInitiativeId = widget.initialInitiativeId;
    } else if (_selectedInitiativeId == null ||
        !widget.initiatives.any((i) => i.id == _selectedInitiativeId)) {
      _selectedInitiativeId = widget.initiatives.firstOrNull?.id;
    }
  }

  void _toggleSearch() {
    setState(() {
      if (_searchOpen) {
        _searchCtrl.clear();
        _searchQuery = '';
        _searchOpen = false;
        _searchFocus.unfocus();
      } else {
        _searchOpen = true;
      }
    });
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  Future<void> _showHalaqaFilterSheet(
    BuildContext context,
    List<Halaqa> relevantHalaqat,
  ) async {
    await showMihrabGlassSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

        Widget tile(String label, String value) {
          final selected = _halaqaFilter == value;
          return InkWell(
            onTap: () {
              setState(() => _halaqaFilter = value);
              Navigator.pop(sheetCtx);
            },
            borderRadius: BorderRadius.circular(13),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? primary.withValues(alpha: isDark ? 0.22 : 0.13)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: selected
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.22 : 0.14),
                  width: selected ? 1.3 : 0.9,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 13.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected ? primary : textPrimary,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_rounded, size: 18, color: primary),
                ],
              ),
            ),
          );
        }

        return MihrabGlassSheetContainer(
          title: 'فرز حسب الحلقة',
          icon: Icons.tune_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile('كل الحلقات', 'all'),
              for (final h in relevantHalaqat) ...[
                const SizedBox(height: 6),
                tile(h.name, h.id),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _attendanceLabel(int present, int late) {
    if (late > 0) return '$present حضور • $late متأخر';
    return '$present حضور';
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

    if (widget.initiatives.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لا توجد مبادرات متاحة حالياً',
            style: AppTypography.font(fontSize: 14, color: textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final current = widget.initiatives
            .where((i) => i.id == _selectedInitiativeId)
            .firstOrNull ??
        widget.initiatives.first;
    _selectedInitiativeId = current.id;

    final allIncluded = data.getStudentsForInitiative(current);
    final includedHalaqaIds = allIncluded.map((s) => s.halaqaId).toSet();
    final relevantHalaqat =
        widget.halaqat.where((h) => includedHalaqaIds.contains(h.id)).toList();
    if (_halaqaFilter != 'all' &&
        !relevantHalaqat.any((h) => h.id == _halaqaFilter)) {
      _halaqaFilter = 'all';
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final displayDateStr = DateFormat('yyyy/MM/dd').format(_selectedDate);
    final now = DateTime.now();
    final isToday = _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
    final isScheduledOnDate = current.isScheduledOn(_selectedDate);
    final timingText =
        InitiativeSchedule.formatTiming(current, forDate: _selectedDate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.initiatives.length > 1) ...[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey('init_sel_${current.id}'),
                  initialValue: current.id,
                  dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                  decoration: adminInputDecoration(
                    context,
                    label: 'المبادرة (${widget.initiatives.length})',
                    prefixIcon: Icons.flag_outlined,
                  ),
                  items: widget.initiatives.map((init) {
                    final suffix = init.isActive ? '' : ' (منتهية)';
                    return DropdownMenuItem(
                      value: init.id,
                      child: Text(
                        '${init.name}$suffix',
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _selectedInitiativeId = v;
                        _halaqaFilter = 'all';
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],

              // ملخص المبادرة المختارة بشكل هادئ
              AdminCalmCard(
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            current.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 14.8,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (current.isActive
                                    ? AppColors.emeraldSuccess
                                    : Colors.blueGrey)
                                .withValues(alpha: isDark ? 0.20 : 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            current.isActive ? 'نشطة' : 'منتهية',
                            style: AppTypography.font(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: current.isActive
                                  ? AppColors.emeraldSuccess
                                  : textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$timingText • ${current.formattedDays} • ${current.enableAttendancePoints ? "+${current.presentPoints} حاضر / +${current.latePoints} متأخر" : "بدون نقاط"}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 11.8,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // مبدّل زجاجي بين رصد الحضور وترتيب المبادرة
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.30 : 0.20),
                  ),
                ),
                child: Row(
                  children: [
                    _BoardModePill(
                      label: 'رصد الحضور',
                      icon: Icons.check_circle_outline,
                      selected: _subMode == 0,
                      onTap: () => setState(() => _subMode = 0),
                    ),
                    const SizedBox(width: 4),
                    _BoardModePill(
                      label: 'ترتيب المبادرة',
                      icon: Icons.leaderboard_outlined,
                      selected: _subMode == 1,
                      onTap: () => setState(() => _subMode = 1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (_subMode == 0)
          Expanded(
            child: _buildRecordingView(
              context: context,
              data: data,
              initiative: current,
              allIncluded: allIncluded,
              relevantHalaqat: relevantHalaqat,
              dateStr: dateStr,
              displayDateStr: displayDateStr,
              isToday: isToday,
              isScheduledOnDate: isScheduledOnDate,
              isDark: isDark,
              primary: primary,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
          )
        else
          Expanded(
            child: _buildRankingView(
              context: context,
              data: data,
              initiative: current,
              relevantHalaqat: relevantHalaqat,
              isDark: isDark,
              primary: primary,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
          ),
      ],
    );
  }

  Widget _buildRecordingView({
    required BuildContext context,
    required DataService data,
    required Initiative initiative,
    required List<Student> allIncluded,
    required List<Halaqa> relevantHalaqat,
    required String dateStr,
    required String displayDateStr,
    required bool isToday,
    required bool isScheduledOnDate,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final dayRecords =
        data.getInitiativeAttendanceForDate(initiative.id, dateStr);
    final recByStudent = {for (final r in dayRecords) r.studentId: r};

    var visibleStudents = allIncluded;
    if (_halaqaFilter != 'all') {
      visibleStudents =
          visibleStudents.where((s) => s.halaqaId == _halaqaFilter).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      visibleStudents = visibleStudents
          .where(
            (s) =>
                s.fullName.toLowerCase().contains(q) ||
                s.code.toLowerCase().contains(q),
          )
          .toList();
    }

    int presentCount = 0;
    int lateCount = 0;
    int absentCount = 0;
    for (final s in allIncluded) {
      final st = recByStudent[s.id]?.status;
      if (st == 'present') {
        presentCount++;
      } else if (st == 'late') {
        lateCount++;
      } else if (st == 'absent') {
        absentCount++;
      }
    }
    final unrecordedCount =
        allIncluded.length - presentCount - lateCount - absentCount;

    final halaqaNameById = {for (final h in widget.halaqat) h.id: h.name};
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
        // صف البحث + الفرز + التاريخ + عدّادات مختصرة
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AdminHeaderIconPill(
                    tooltip: 'بحث',
                    icon: Icons.search_rounded,
                    active: _searchOpen || _searchQuery.isNotEmpty,
                    onTap: _toggleSearch,
                  ),
                  if (relevantHalaqat.length > 1) ...[
                    const SizedBox(width: 8),
                    AdminHeaderIconPill(
                      tooltip: 'فرز الحلقة',
                      icon: Icons.tune_rounded,
                      active: _halaqaFilter != 'all',
                      showActiveDot: _halaqaFilter != 'all',
                      onTap: () =>
                          _showHalaqaFilterSheet(context, relevantHalaqat),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Flexible(
                    child: AdminHeaderActionPill(
                      label: displayDateStr,
                      icon: Icons.calendar_today_outlined,
                      showActiveDot: isToday,
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (d != null && mounted) {
                          setState(() => _selectedDate = d);
                        }
                      },
                    ),
                  ),
                ],
              ),
              if (_searchOpen) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'بحث باسم الطالب...',
                    prefixIcon: Icons.search_rounded,
                  ).copyWith(
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _miniStatChip(
                    isScheduledOnDate ? 'يوم مجدول' : 'خارج الجدول',
                    isScheduledOnDate ? presentColor : lateColor,
                    isDark,
                  ),
                  _miniStatChip('حاضر: $presentCount', presentColor, isDark),
                  _miniStatChip('متأخر: $lateCount', lateColor, isDark),
                  _miniStatChip('غائب: $absentCount', absentColor, isDark),
                  _miniStatChip(
                    'لم يُرصد: $unrecordedCount',
                    textSecondary,
                    isDark,
                  ),
                ],
              ),
            ],
          ),
        ),

        // قائمة كروت الطلاب بالستايل الجديد (بلا ترقيم وبلا نقاط على الكرت + 3 أزرار تحت الفاصل)
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.syncWithSupabase(),
            child: visibleStudents.isEmpty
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
                          allIncluded.isEmpty
                              ? 'لا يوجد طلاب مشمولون في هذه المبادرة بعد'
                              : 'لا يوجد طلاب مطابقون للبحث',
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
                      4,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    itemCount: visibleStudents.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) {
                      final student = visibleStudents[idx];
                      final existing = recByStudent[student.id];
                      final currentStatus = existing?.status;
                      final halaqaName = halaqaNameById[student.halaqaId] ?? '';

                      void handleTap(String status) {
                        if (currentStatus == status) {
                          data.clearInitiativeAttendance(
                            initiativeId: initiative.id,
                            studentId: student.id,
                            sessionDate: dateStr,
                            recordedBy: widget.recorderLabel,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text('أُعيد ${student.fullName} إلى «لم يُرصد»'),
                              duration: const Duration(milliseconds: 700),
                            ),
                          );
                          return;
                        }
                        data.recordInitiativeAttendance(
                          initiativeId: initiative.id,
                          studentId: student.id,
                          sessionDate: dateStr,
                          status: status,
                          recordedBy: widget.recorderLabel,
                        );
                        final pts = initiative.pointsForStatus(status);
                        final actionText = switch (status) {
                          'present' => 'حضور',
                          'late' => 'تأخر',
                          _ => 'غياب',
                        };
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              pts > 0
                                  ? 'تم رصد $actionText ${student.fullName} (+$pts نقطة)'
                                  : 'تم رصد $actionText ${student.fullName}',
                            ),
                            duration: const Duration(milliseconds: 700),
                          ),
                        );
                      }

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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        student.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 14.8,
                                          fontWeight: FontWeight.w800,
                                          color: textPrimary,
                                        ),
                                      ),
                                      if (relevantHalaqat.length > 1 &&
                                          halaqaName.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          halaqaName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.font(
                                            fontSize: 12,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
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
                            const SizedBox(height: 10),
                            Divider(
                              height: 1,
                              thickness: 0.75,
                              color: primary.withValues(
                                alpha: isDark ? 0.18 : 0.12,
                              ),
                            ),
                            const SizedBox(height: 9),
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
                                    onPressed: () => handleTap('present'),
                                    child: Text(
                                      'حاضر',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.5,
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
                                    onPressed: () => handleTap('late'),
                                    child: Text(
                                      'متأخر',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.5,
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
                                    onPressed: () => handleTap('absent'),
                                    child: Text(
                                      'غائب',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.5,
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

  Widget _buildRankingView({
    required BuildContext context,
    required DataService data,
    required Initiative initiative,
    required List<Halaqa> relevantHalaqat,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final now = DateTime.now();
    DateTime? start;
    DateTime? end;
    if (_rankRange == 'week') {
      start = now.subtract(const Duration(days: 7));
      end = now;
    } else if (_rankRange == 'month') {
      start = now.subtract(const Duration(days: 30));
      end = now;
    } else if (_rankRange == 'custom') {
      start = _rankStart;
      end = _rankEnd;
    }

    final rankings = data.getInitiativeRankings(
      initiativeId: initiative.id,
      halaqaId: _halaqaFilter == 'all' ? null : _halaqaFilter,
      startDate: start,
      endDate: end,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _rankRange,
                  dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                  decoration: adminInputDecoration(
                    context,
                    label: 'الفترة الزمنية',
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(
                        'منذ بداية المبادرة',
                        style: AppTypography.font(
                          fontSize: 13,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'week',
                      child: Text(
                        'آخر 7 أيام',
                        style: AppTypography.font(
                          fontSize: 13,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'month',
                      child: Text(
                        'آخر 30 يوماً',
                        style: AppTypography.font(
                          fontSize: 13,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'custom',
                      child: Text(
                        'فترة مخصصة',
                        style: AppTypography.font(
                          fontSize: 13,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _rankRange = v ?? 'all'),
                ),
              ),
              if (relevantHalaqat.length > 1) ...[
                const SizedBox(width: 8),
                AdminHeaderIconPill(
                  tooltip: 'فرز الحلقة',
                  icon: Icons.tune_rounded,
                  active: _halaqaFilter != 'all',
                  showActiveDot: _halaqaFilter != 'all',
                  onTap: () => _showHalaqaFilterSheet(context, relevantHalaqat),
                ),
              ],
            ],
          ),
        ),
        if (_rankRange == 'custom') ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: primary.withValues(alpha: 0.35),
                      ),
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(Icons.date_range, size: 15, color: primary),
                    label: Text(
                      _rankStart == null
                          ? 'من تاريخ'
                          : DateFormat('yyyy/MM/dd').format(_rankStart!),
                      style: AppTypography.font(
                        fontSize: 12.2,
                        color: textPrimary,
                      ),
                    ),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _rankStart ?? now,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2035),
                      );
                      if (d != null && mounted) setState(() => _rankStart = d);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: primary.withValues(alpha: 0.35),
                      ),
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(Icons.event, size: 15, color: primary),
                    label: Text(
                      _rankEnd == null
                          ? 'إلى تاريخ'
                          : DateFormat('yyyy/MM/dd').format(_rankEnd!),
                      style: AppTypography.font(
                        fontSize: 12.2,
                        color: textPrimary,
                      ),
                    ),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _rankEnd ?? now,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2035),
                      );
                      if (d != null && mounted) setState(() => _rankEnd = d);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
        Expanded(
          child: rankings.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد بيانات ترتيب في هذه الفترة بعد',
                    style: AppTypography.font(
                      fontSize: 14,
                      color: textSecondary,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    widget.bottomPadding + 20,
                  ),
                  itemCount: rankings.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final row = rankings[idx];
                    final student = row['student'] as Student;
                    final present = row['presentCount'] as int? ?? 0;
                    final late = row['lateCount'] as int? ?? 0;
                    final rank = idx + 1;

                    return AdminCalmCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: rank <= 3
                                  ? AppColors.gold.withValues(alpha: 0.22)
                                  : primary.withValues(alpha: 0.10),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$rank',
                              style: AppTypography.font(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: rank <= 3 ? AppColors.goldDark : primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ProfileImagePicker(
                            radius: 18,
                            isEditable: false,
                            initialImageUrl: student.profileImageUrl,
                            fallbackName: student.fullName,
                            onImageChanged: (_) {},
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  student.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                Text(
                                  _attendanceLabel(present, late),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 11.8,
                                    fontWeight: FontWeight.w700,
                                    color: primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _miniStatChip(String label, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.font(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _BoardModePill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _BoardModePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: BoxDecoration(
              color: selected
                  ? MihrabGlass.cardFill(context, highlighted: true)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: selected
                  ? Border.all(
                      color: MihrabGlass.glowingBorder(
                        context,
                        highlighted: true,
                      ),
                      width: 1.25,
                    )
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected
                      ? primary
                      : textPrimary.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? (isDark ? Colors.white : primary)
                          : textPrimary.withValues(alpha: 0.72),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
