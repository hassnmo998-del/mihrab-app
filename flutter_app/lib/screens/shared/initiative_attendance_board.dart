import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../presentation/widgets/profile_image_picker.dart';
import '../../presentation/widgets/widgets.dart';
import '../../services/data_service.dart';
import '../../services/initiative_schedule.dart';

/// شاشة موحّدة لرصد حضور المبادرة وعرض ترتيبها بالحضور؛ تُستخدم في كلٍّ من
/// تبويب المبادرات لدى الإدارة وتبويب المبادرات لدى الشيخ (بنفس تجربة الحضور).
class InitiativeAttendanceBoard extends StatefulWidget {
  final List<Initiative> initiatives;
  final List<Halaqa> halaqat;
  final String? initialInitiativeId;
  final String? recorderLabel;
  final bool isDark;

  const InitiativeAttendanceBoard({
    super.key,
    required this.initiatives,
    required this.halaqat,
    this.initialInitiativeId,
    this.recorderLabel,
    this.isDark = false,
  });

  @override
  State<InitiativeAttendanceBoard> createState() =>
      _InitiativeAttendanceBoardState();
}

class _InitiativeAttendanceBoardState extends State<InitiativeAttendanceBoard> {
  String? _selectedInitiativeId;
  int _subMode = 0; // 0: رصد الحضور، 1: ترتيب المبادرة (بالحضور)
  DateTime _selectedDate = DateTime.now();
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

  static String _attendanceLabel(int present, int late) {
    if (late > 0) return '$present حضور • $late متأخر';
    return '$present حضور';
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? Colors.white12 : Colors.black12;

    if (widget.initiatives.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لا توجد مبادرات متاحة حالياً',
            style: AppTypography.verveSubtitle(context),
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
    final timingText = InitiativeSchedule.formatTiming(current, forDate: _selectedDate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. اختيار المبادرة (فلترة سلسة عند وجود أكثر من مبادرة) + تبديل الرصد/الترتيب
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.initiatives.length > 1) ...[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  key: ValueKey('init_sel_${current.id}'),
                  initialValue: current.id,
                  decoration: InputDecoration(
                    labelText: 'اختر المبادرة (${widget.initiatives.length})',
                    prefixIcon: Icon(Icons.flag_rounded, size: 20, color: AppColors.terracottaPrimary),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  items: widget.initiatives.map((init) {
                    final suffix = init.isActive ? '' : ' (منتهية)';
                    return DropdownMenuItem(
                      value: init.id,
                      child: Text(
                        '${init.name}$suffix',
                        style: AppTypography.titleBold(context, fontSize: 13.5),
                        overflow: TextOverflow.ellipsis,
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

              // بطاقة معلومات المبادرة المختارة
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFFAF7F2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(current.name, style: AppTypography.verveTitle(context)),
                        UnifiedBadge(
                          label: current.isActive ? 'نشطة' : 'منتهية',
                          backgroundColor: current.isActive
                              ? Colors.green.withValues(alpha: 0.12)
                              : Colors.grey.withValues(alpha: 0.18),
                          textColor: current.isActive ? Colors.green.shade800 : Colors.grey.shade700,
                        ),
                        UnifiedBadge(
                          label: current.enableAttendancePoints
                              ? 'النقاط: +${current.presentPoints} حاضر / +${current.latePoints} متأخر'
                              : 'بدون نقاط (حضور فقط)',
                          backgroundColor: current.enableAttendancePoints
                              ? AppColors.gold.withValues(alpha: 0.15)
                              : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
                          textColor: current.enableAttendancePoints
                              ? AppColors.goldDark
                              : (isDark ? Colors.white70 : AppColors.obsidianEspresso),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$timingText • ${current.formattedDays} • ${InitiativeSchedule.formatPeriod(current)}',
                      style: AppTypography.verveSubtitle(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // التبديل بين رصد الحضور وترتيب المبادرة
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: Icon(
                          Icons.check_circle_outline,
                          size: 16,
                          color: _subMode == 0 ? Colors.white : AppColors.terracottaPrimary,
                        ),
                        label: const Text('رصد الحضور'),
                        selected: _subMode == 0,
                        selectedColor: AppColors.terracottaPrimary,
                        labelStyle: TextStyle(
                          color: _subMode == 0 ? Colors.white : null,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                        onSelected: (_) => setState(() => _subMode = 0),
                      ),
                      ChoiceChip(
                        avatar: Icon(
                          Icons.leaderboard_outlined,
                          size: 16,
                          color: _subMode == 1 ? Colors.white : AppColors.goldDark,
                        ),
                        label: const Text('ترتيب المبادرة (بالحضور)'),
                        selected: _subMode == 1,
                        selectedColor: AppColors.obsidianEspresso,
                        labelStyle: TextStyle(
                          color: _subMode == 1 ? Colors.white : null,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                        onSelected: (_) => setState(() => _subMode = 1),
                      ),
                    ],
                  ),
                  if (_subMode == 0)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2035),
                        );
                        if (d != null) setState(() => _selectedDate = d);
                      },
                      icon: const Icon(Icons.calendar_today, size: 15),
                      label: Text(
                        isToday ? 'اليوم ($displayDateStr)' : displayDateStr,
                        style: AppTypography.bodyRegular(context, fontSize: 12.5),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // 2. المحتوى: رصد الحضور أو ترتيب المبادرة
        if (_subMode == 0)
          Expanded(
            child: _buildRecordingView(
              context: context,
              data: data,
              initiative: current,
              allIncluded: allIncluded,
              relevantHalaqat: relevantHalaqat,
              dateStr: dateStr,
              isScheduledOnDate: isScheduledOnDate,
              isDark: isDark,
              dividerColor: dividerColor,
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
              dividerColor: dividerColor,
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
    required bool isScheduledOnDate,
    required bool isDark,
    required Color dividerColor,
  }) {
    final dayRecords = data.getInitiativeAttendanceForDate(initiative.id, dateStr);
    final recByStudent = {for (final r in dayRecords) r.studentId: r};

    var visibleStudents = allIncluded;
    if (_halaqaFilter != 'all') {
      visibleStudents =
          visibleStudents.where((s) => s.halaqaId == _halaqaFilter).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      visibleStudents = visibleStudents
          .where((s) =>
              s.fullName.toLowerCase().contains(q) ||
              s.code.toLowerCase().contains(q))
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // شريط الإحصاء الفوري لليوم المختار + شارة الجدولة
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              UnifiedBadge(
                label: isScheduledOnDate
                    ? 'يوم مجدول للمبادرة'
                    : 'خارج أيام الجدول (الرصد متاح)',
                backgroundColor: isScheduledOnDate
                    ? Colors.green.withValues(alpha: 0.12)
                    : Colors.amber.withValues(alpha: 0.14),
                textColor: isScheduledOnDate
                    ? Colors.green.shade800
                    : Colors.amber.shade900,
              ),
              UnifiedBadge(
                label: 'حاضر: $presentCount',
                backgroundColor: Colors.green.withValues(alpha: 0.1),
                textColor: Colors.green.shade800,
              ),
              UnifiedBadge(
                label: 'متأخر: $lateCount',
                backgroundColor: AppColors.gold.withValues(alpha: 0.15),
                textColor: AppColors.goldDark,
              ),
              UnifiedBadge(
                label: 'غائب: $absentCount',
                backgroundColor: Colors.redAccent.withValues(alpha: 0.1),
                textColor: Colors.redAccent,
              ),
              UnifiedBadge(
                label: 'لم يرصد: $unrecordedCount',
                backgroundColor: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                textColor: isDark ? Colors.white70 : AppColors.obsidianEspresso,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // البحث وفلتر الحلقة
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: LayoutBuilder(
            builder: (ctx, c) {
              final narrow = c.maxWidth < 520;
              final search = TextField(
                decoration: const InputDecoration(
                  hintText: 'بحث باسم الطالب...',
                  prefixIcon: Icon(Icons.search, size: 18),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
              );
              final halaqaDrop = DropdownButtonFormField<String>(
                isExpanded: true,
                key: ValueKey('init_hfilter_$_halaqaFilter'),
                initialValue: _halaqaFilter,
                decoration: const InputDecoration(
                  labelText: 'الحلقة',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text('كل الحلقات (${allIncluded.length})',
                        style: AppTypography.bodyRegular(context, fontSize: 12.5)),
                  ),
                  ...relevantHalaqat.map((h) => DropdownMenuItem(
                        value: h.id,
                        child: Text(h.name,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyRegular(context, fontSize: 12.5)),
                      )),
                ],
                onChanged: (v) => setState(() => _halaqaFilter = v ?? 'all'),
              );
              if (narrow) {
                return Column(
                  children: [
                    search,
                    if (relevantHalaqat.length > 1) ...[
                      const SizedBox(height: 8),
                      halaqaDrop,
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 3, child: search),
                  if (relevantHalaqat.length > 1) ...[
                    const SizedBox(width: 8),
                    Expanded(flex: 2, child: halaqaDrop),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // قائمة الطلاب بنفس نظام الحضور العادي + الضغط مجدداً لإلغاء الرصد
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.syncWithSupabase(),
            child: visibleStudents.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 60),
                      Center(
                        child: Text(
                          allIncluded.isEmpty
                              ? 'لا يوجد طلاب مشمولون في هذه المبادرة بعد'
                              : 'لا يوجد طلاب مطابقون للبحث',
                          style: AppTypography.verveSubtitle(context),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: visibleStudents.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, thickness: 0.8, color: dividerColor),
                    itemBuilder: (ctx, idx) {
                      final student = visibleStudents[idx];
                      final existing = recByStudent[student.id];
                      final currentStatus = existing?.status;
                      final serialNumber = (idx + 1).toString().padLeft(2, '0');
                      final halaqaName = halaqaNameById[student.halaqaId] ?? '';

                      final statusLabel = switch (currentStatus) {
                        'present' => 'حاضر ✅',
                        'late' => 'متأخر ⏳',
                        'absent' => 'غائب ❌',
                        _ => 'لم يرصد',
                      };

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
                              content: Text('أُعيد ${student.fullName} إلى «لم يرصد»'),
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

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final isNarrow = constraints.maxWidth < 600;
                          final serialWidget = SizedBox(
                            width: isNarrow ? 34 : 48,
                            child: Text(
                              serialNumber,
                              maxLines: 1,
                              softWrap: false,
                              style: AppTypography.verveNumber(context),
                            ),
                          );
                          final avatarWidget = ProfileImagePicker(
                            radius: isNarrow ? 18 : 20,
                            isEditable: false,
                            initialImageUrl: student.profileImageUrl,
                            fallbackName: student.fullName,
                            onImageChanged: (_) {},
                          );
                          final nameWidget = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(student.fullName, style: AppTypography.verveTitle(context)),
                              const SizedBox(height: 3),
                              Text(
                                '${halaqaName.isNotEmpty ? "$halaqaName • " : ""}الحالة: $statusLabel',
                                style: AppTypography.verveSubtitle(context),
                              ),
                            ],
                          );
                          final buttonsWidget = Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: currentStatus == 'present'
                                      ? AppColors.terracottaPrimary
                                      : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
                                  foregroundColor: currentStatus == 'present'
                                      ? Colors.white
                                      : (isDark ? Colors.white70 : AppColors.obsidianEspresso),
                                  elevation: 0,
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                ),
                                onPressed: () => handleTap('present'),
                                child: Text(
                                  'حاضر',
                                  style: AppTypography.buttonText(
                                    color: currentStatus == 'present'
                                        ? Colors.white
                                        : (isDark ? Colors.white70 : AppColors.obsidianEspresso),
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: currentStatus == 'late'
                                      ? AppColors.gold.withValues(alpha: 0.2)
                                      : Colors.transparent,
                                  side: BorderSide(
                                    color: currentStatus == 'late'
                                        ? AppColors.gold
                                        : (isDark ? Colors.white24 : Colors.black26),
                                  ),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                onPressed: () => handleTap('late'),
                                child: Text(
                                  'متأخر',
                                  style: AppTypography.bodyRegular(
                                    context,
                                    color: currentStatus == 'late' ? AppColors.goldDark : null,
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: currentStatus == 'absent'
                                      ? Colors.redAccent.withValues(alpha: 0.15)
                                      : Colors.transparent,
                                  side: BorderSide(
                                    color: currentStatus == 'absent'
                                        ? Colors.redAccent
                                        : (isDark ? Colors.white24 : Colors.black26),
                                  ),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                onPressed: () => handleTap('absent'),
                                child: Text(
                                  'غائب',
                                  style: AppTypography.bodyRegular(
                                    context,
                                    color: currentStatus == 'absent' ? Colors.redAccent : null,
                                  ),
                                ),
                              ),
                            ],
                          );

                          if (isNarrow) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      serialWidget,
                                      const SizedBox(width: 6),
                                      avatarWidget,
                                      const SizedBox(width: 10),
                                      Expanded(child: nameWidget),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(start: 40),
                                    child: buttonsWidget,
                                  ),
                                ],
                              ),
                            );
                          }

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                serialWidget,
                                const SizedBox(width: 8),
                                avatarWidget,
                                const SizedBox(width: 12),
                                Expanded(flex: 4, child: nameWidget),
                                buttonsWidget,
                              ],
                            ),
                          );
                        },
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
    required Color dividerColor,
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
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _rankRange,
                  decoration: const InputDecoration(
                    labelText: 'الفترة الزمنية',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('منذ بداية المبادرة')),
                    DropdownMenuItem(value: 'week', child: Text('آخر 7 أيام')),
                    DropdownMenuItem(value: 'month', child: Text('آخر 30 يوماً')),
                    DropdownMenuItem(value: 'custom', child: Text('فترة مخصصة')),
                  ],
                  onChanged: (v) => setState(() => _rankRange = v ?? 'all'),
                ),
              ),
              if (relevantHalaqat.length > 1) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: ValueKey('init_rhfilter_$_halaqaFilter'),
                    initialValue: _halaqaFilter,
                    decoration: const InputDecoration(
                      labelText: 'الحلقة',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: [
                      const DropdownMenuItem(value: 'all', child: Text('كل الحلقات')),
                      ...relevantHalaqat.map((h) => DropdownMenuItem(
                            value: h.id,
                            child: Text(h.name, overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) => setState(() => _halaqaFilter = v ?? 'all'),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_rankRange == 'custom') ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.date_range, size: 16),
                    label: Text(_rankStart == null
                        ? 'من تاريخ'
                        : DateFormat('yyyy/MM/dd').format(_rankStart!)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _rankStart ?? now,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2035),
                      );
                      if (d != null) setState(() => _rankStart = d);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.event, size: 16),
                    label: Text(_rankEnd == null
                        ? 'إلى تاريخ'
                        : DateFormat('yyyy/MM/dd').format(_rankEnd!)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _rankEnd ?? now,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2035),
                      );
                      if (d != null) setState(() => _rankEnd = d);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: rankings.isEmpty
              ? Center(
                  child: Text(
                    'لا يوجد طلاب في هذه المبادرة حالياً',
                    style: AppTypography.verveSubtitle(context),
                  ),
                )
              : ListView.separated(
                  itemCount: rankings.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, thickness: 0.8, color: dividerColor),
                  itemBuilder: (ctx, idx) {
                    final row = rankings[idx];
                    final st = row['student'] as Student;
                    final rank = row['rank'] as int;
                    final present = row['present'] as int;
                    final late = row['late'] as int;
                    final absent = row['absent'] as int;
                    final unrecorded = row['unrecorded'] as int;

                    Color? rankColor;
                    if (rank == 1) {
                      rankColor = const Color(0xFFD97706);
                    } else if (rank == 2) {
                      rankColor = const Color(0xFF64748B);
                    } else if (rank == 3) {
                      rankColor = const Color(0xFFB45309);
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    rank.toString().padLeft(2, '0'),
                                    maxLines: 1,
                                    softWrap: false,
                                    style: AppTypography.verveNumber(context).copyWith(
                                      color: rankColor,
                                      fontWeight: rank <= 3 ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ),
                                if (rank <= 3) ...[
                                  const SizedBox(width: 3),
                                  Icon(Icons.emoji_events_rounded, size: 14, color: rankColor),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(st.fullName, style: AppTypography.verveTitle(context)),
                                const SizedBox(height: 2),
                                Text(
                                  '${row['halaqaName']} • غائب: $absent • لم يرصد: $unrecorded',
                                  style: AppTypography.verveSubtitle(context),
                                ),
                              ],
                            ),
                          ),
                          UnifiedBadge(
                            label: _attendanceLabel(present, late),
                            backgroundColor: rank <= 3
                                ? AppColors.terracottaPrimary.withValues(alpha: 0.12)
                                : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
                            textColor: rank <= 3
                                ? AppColors.terracottaPrimary
                                : (isDark ? Colors.white70 : AppColors.obsidianEspresso),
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
}
