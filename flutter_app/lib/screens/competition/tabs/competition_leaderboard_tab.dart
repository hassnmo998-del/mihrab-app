import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// حالة الفرز الموحّدة للوحة الأبطال (تُمرّر من [CompetitionScreen] أو تُدار داخلياً).
class CompetitionFilterState {
  final String courseOrInitId; // 'all' أو courseId أو 'init:<id>'
  final String timeRange; // 'all', 'week', 'month', 'year', 'custom'
  final DateTime? startDate;
  final DateTime? endDate;
  final String mosqueId; // 'all' أو mosqueId
  final String halaqaId; // 'all' أو halaqaId

  const CompetitionFilterState({
    this.courseOrInitId = 'all',
    this.timeRange = 'all',
    this.startDate,
    this.endDate,
    this.mosqueId = 'all',
    this.halaqaId = 'all',
  });

  bool get hasActiveFilter =>
      courseOrInitId != 'all' ||
      timeRange != 'all' ||
      mosqueId != 'all' ||
      halaqaId != 'all';

  CompetitionFilterState copyWith({
    String? courseOrInitId,
    String? timeRange,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? mosqueId,
    String? halaqaId,
  }) {
    return CompetitionFilterState(
      courseOrInitId: courseOrInitId ?? this.courseOrInitId,
      timeRange: timeRange ?? this.timeRange,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      mosqueId: mosqueId ?? this.mosqueId,
      halaqaId: halaqaId ?? this.halaqaId,
    );
  }
}

/// نافذة فرز الأبطال الزجاجية الموحّدة (تجمع المنافسة + الفترة الزمنية + المسجد + الحلقة).
Future<CompetitionFilterState?> showCompetitionFilterSheet({
  required BuildContext context,
  required DataService data,
  required String gender,
  required CompetitionFilterState current,
}) {
  return showMihrabGlassSheet<CompetitionFilterState>(
    context: context,
    builder: (_) => _CompetitionFilterGlassSheet(
      data: data,
      gender: gender,
      initial: current,
    ),
  );
}

class _CompetitionFilterGlassSheet extends StatefulWidget {
  final DataService data;
  final String gender;
  final CompetitionFilterState initial;

  const _CompetitionFilterGlassSheet({
    required this.data,
    required this.gender,
    required this.initial,
  });

  @override
  State<_CompetitionFilterGlassSheet> createState() =>
      _CompetitionFilterGlassSheetState();
}

class _CompetitionFilterGlassSheetState
    extends State<_CompetitionFilterGlassSheet> {
  late CompetitionFilterState _state;

  @override
  void initState() {
    super.initState();
    _state = widget.initial;
  }

  String _fmtDate(DateTime d) =>
      '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final mosques = widget.data.getMosques(gender: widget.gender);
    final branchMosqueIds = mosques.map((m) => m.id).toSet();
    final courses = widget.data
        .getIntensiveCourses()
        .where((c) => branchMosqueIds.contains(c.mosqueId))
        .toList();
    final initiatives = widget.data
        .getInitiatives()
        .where(
          (i) =>
              branchMosqueIds.contains(i.mosqueId) &&
              (_state.mosqueId == 'all' || i.mosqueId == _state.mosqueId),
        )
        .toList();
    final halaqat = widget.data
        .getHalaqat(
          mosqueId: _state.mosqueId == 'all' ? null : _state.mosqueId,
        )
        .where((h) => widget.data.getMosqueById(h.mosqueId)?.gender == widget.gender)
        .toList();

    final mosqueNameById = {for (final m in mosques) m.id: m.name};
    const initPrefix = 'init:';

    // ضمان صلاحية القيم المختارة عند تغيّر المسجد
    var safeMosqueId = _state.mosqueId;
    if (safeMosqueId != 'all' && !mosques.any((m) => m.id == safeMosqueId)) {
      safeMosqueId = 'all';
    }
    var safeHalaqaId = _state.halaqaId;
    if (safeHalaqaId != 'all' && !halaqat.any((h) => h.id == safeHalaqaId)) {
      safeHalaqaId = 'all';
    }
    var safeCourseOrInitId = _state.courseOrInitId;
    if (safeCourseOrInitId != 'all') {
      if (safeCourseOrInitId.startsWith(initPrefix)) {
        final initId = safeCourseOrInitId.substring(initPrefix.length);
        if (!initiatives.any((i) => i.id == initId)) {
          safeCourseOrInitId = 'all';
        }
      } else if (!courses.any((c) => c.id == safeCourseOrInitId)) {
        safeCourseOrInitId = 'all';
      }
    }

    Widget sectionTitle(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            text,
            style: AppTypography.font(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: textSecondary,
            ),
          ),
        );

    const timeOptions = <({String id, String label})>[
      (id: 'all', label: 'منذ البداية'),
      (id: 'week', label: 'آخر أسبوع'),
      (id: 'month', label: 'آخر شهر'),
      (id: 'year', label: 'هذا العام'),
      (id: 'custom', label: 'فترة مخصصة'),
    ];

    final now = DateTime.now();

    return MihrabGlassSheetContainer(
      title: 'فرز الأبطال',
      icon: Icons.tune_rounded,
      headerTrailing: _state.hasActiveFilter
          ? TextButton(
              onPressed: () {
                setState(() => _state = const CompetitionFilterState());
              },
              child: Text(
                'إعادة ضبط',
                style: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
            )
          : null,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. المنافسة (الترتيب العام / دورة / مبادرة)
          sectionTitle('المنافسة'),
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: ValueKey('sheet_comp_$safeCourseOrInitId'),
            initialValue: safeCourseOrInitId,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'نوع الترتيب',
              prefixIcon: Icons.emoji_events_outlined,
            ),
            items: [
              DropdownMenuItem(
                value: 'all',
                child: Text(
                  'الترتيب العام الشامل (النقاط)',
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 13.4,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              ...courses.map(
                (c) => DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    'دورة: ${c.name}',
                    overflow: TextOverflow.ellipsis,
                    style:
                        AppTypography.font(fontSize: 13.4, color: textPrimary),
                  ),
                ),
              ),
              ...initiatives.map((init) {
                final mName = mosqueNameById[init.mosqueId];
                final label = mName != null && safeMosqueId == 'all'
                    ? 'مبادرة: ${init.name} ($mName)'
                    : 'مبادرة: ${init.name}';
                return DropdownMenuItem(
                  value: '$initPrefix${init.id}',
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style:
                        AppTypography.font(fontSize: 13.4, color: textPrimary),
                  ),
                );
              }),
            ],
            onChanged: (val) => setState(
              () => _state = _state.copyWith(courseOrInitId: val ?? 'all'),
            ),
          ),

          const SizedBox(height: 14),

          // 2. الفترة الزمنية
          sectionTitle('الفترة الزمنية'),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: timeOptions.map((opt) {
              final selected = _state.timeRange == opt.id;
              return InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () {
                  setState(() {
                    _state = _state.copyWith(
                      timeRange: opt.id,
                      clearStartDate: opt.id != 'custom',
                      clearEndDate: opt.id != 'custom',
                    );
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? MihrabGlass.cardFill(context, highlighted: true)
                        : MihrabGlass.cardFill(context),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected
                          ? MihrabGlass.glowingBorder(
                              context,
                              highlighted: true,
                            )
                          : primary.withValues(alpha: isDark ? 0.24 : 0.16),
                      width: selected ? 1.35 : 0.95,
                    ),
                  ),
                  child: Text(
                    opt.label,
                    style: AppTypography.font(
                      fontSize: 12.4,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected
                          ? (isDark ? Colors.white : primary)
                          : textSecondary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          if (_state.timeRange == 'custom') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(
                        color: primary.withValues(alpha: isDark ? 0.34 : 0.24),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _state.startDate ?? now,
                        firstDate: DateTime(2020),
                        lastDate: now,
                        helpText: 'تاريخ البداية',
                      );
                      if (d != null && mounted) {
                        setState(() => _state = _state.copyWith(startDate: d));
                      }
                    },
                    icon: Icon(Icons.date_range_outlined,
                        size: 16, color: primary),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _state.startDate == null
                            ? 'من تاريخ'
                            : _fmtDate(_state.startDate!),
                        style: AppTypography.font(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(
                        color: primary.withValues(alpha: isDark ? 0.34 : 0.24),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _state.endDate ?? now,
                        firstDate: DateTime(2020),
                        lastDate: now,
                        helpText: 'تاريخ النهاية',
                      );
                      if (d != null && mounted) {
                        setState(() => _state = _state.copyWith(endDate: d));
                      }
                    },
                    icon: Icon(Icons.date_range_outlined,
                        size: 16, color: primary),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _state.endDate == null
                            ? 'إلى تاريخ'
                            : _fmtDate(_state.endDate!),
                        style: AppTypography.font(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],

          // 3. المسجد والحلقة
          if (mosques.length > 1 || halaqat.isNotEmpty) ...[
            const SizedBox(height: 14),
            sectionTitle('النطاق'),
            if (mosques.length > 1) ...[
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: ValueKey('sheet_mosque_$safeMosqueId'),
                initialValue: safeMosqueId,
                style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                decoration: adminInputDecoration(
                  context,
                  label: 'المسجد',
                  prefixIcon: Icons.mosque_outlined,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text(
                      'جميع المساجد',
                      style: AppTypography.font(
                        fontSize: 13.4,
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
                          fontSize: 13.4,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() {
                  _state = _state.copyWith(
                    mosqueId: val ?? 'all',
                    halaqaId: 'all',
                  );
                }),
              ),
              if (halaqat.isNotEmpty) const SizedBox(height: 10),
            ],
            if (halaqat.isNotEmpty)
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: ValueKey('sheet_halaqa_${safeMosqueId}_$safeHalaqaId'),
                initialValue: safeHalaqaId,
                style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                decoration: adminInputDecoration(
                  context,
                  label: 'الحلقة',
                  prefixIcon: Icons.groups_outlined,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'all',
                    child: Text(
                      'جميع الحلقات',
                      style: AppTypography.font(
                        fontSize: 13.4,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  ...halaqat.map(
                    (h) => DropdownMenuItem(
                      value: h.id,
                      child: Text(
                        h.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 13.4,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) => setState(
                  () => _state = _state.copyWith(halaqaId: val ?? 'all'),
                ),
              ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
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
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          ),
          onPressed: () => Navigator.of(context).pop(
            _state.copyWith(
              mosqueId: safeMosqueId,
              halaqaId: safeHalaqaId,
              courseOrInitId: safeCourseOrInitId,
            ),
          ),
          child: Text(
            'تطبيق الفرز',
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class CompetitionLeaderboardTab extends StatefulWidget {
  final String gender;
  final bool isDark;
  final String? initialCourseId;
  final CompetitionFilterState? externalFilter;
  final String searchQuery;
  final VoidCallback? onClearFilter;
  final double bottomPadding;

  const CompetitionLeaderboardTab({
    super.key,
    required this.gender,
    this.isDark = false,
    this.initialCourseId,
    this.externalFilter,
    this.searchQuery = '',
    this.onClearFilter,
    this.bottomPadding = 20,
  });

  @override
  State<CompetitionLeaderboardTab> createState() =>
      _CompetitionLeaderboardTabState();
}

class _CompetitionLeaderboardTabState extends State<CompetitionLeaderboardTab> {
  late CompetitionFilterState _localFilter;

  @override
  void initState() {
    super.initState();
    _localFilter = CompetitionFilterState(
      courseOrInitId: widget.initialCourseId ?? 'all',
    );
  }

  CompetitionFilterState get _filter => widget.externalFilter ?? _localFilter;

  String _timeLabel(CompetitionFilterState f) {
    switch (f.timeRange) {
      case 'week':
        return 'آخر أسبوع';
      case 'month':
        return 'آخر شهر';
      case 'year':
        return 'هذا العام';
      case 'custom':
        return 'فترة مخصصة';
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

    final mosques = data.getMosques(gender: widget.gender);
    final branchMosqueIds = mosques.map((m) => m.id).toSet();
    final courses = data
        .getIntensiveCourses()
        .where((c) => branchMosqueIds.contains(c.mosqueId))
        .toList();
    final initiatives = data
        .getInitiatives()
        .where(
          (i) =>
              branchMosqueIds.contains(i.mosqueId) &&
              (_filter.mosqueId == 'all' || i.mosqueId == _filter.mosqueId),
        )
        .toList();

    const initPrefix = 'init:';
    var effectiveCourseOrInit = _filter.courseOrInitId;
    final isInitiativeRank = effectiveCourseOrInit.startsWith(initPrefix);
    final selectedInitId = isInitiativeRank
        ? effectiveCourseOrInit.substring(initPrefix.length)
        : null;
    if (isInitiativeRank && !initiatives.any((i) => i.id == selectedInitId)) {
      effectiveCourseOrInit = 'all';
    }
    final activeInit = effectiveCourseOrInit.startsWith(initPrefix)
        ? initiatives
            .where((i) => i.id == effectiveCourseOrInit.substring(initPrefix.length))
            .firstOrNull
        : null;
    final selectedCourse = (effectiveCourseOrInit != 'all' && activeInit == null)
        ? courses.where((c) => c.id == effectiveCourseOrInit).firstOrNull
        : null;

    // تواريخ التصفية الزمنية
    DateTime? filterStart;
    DateTime? filterEnd;
    final now = DateTime.now();
    if (_filter.timeRange == 'week') {
      filterStart = now.subtract(const Duration(days: 7));
      filterEnd = now;
    } else if (_filter.timeRange == 'month') {
      filterStart = now.subtract(const Duration(days: 30));
      filterEnd = now;
    } else if (_filter.timeRange == 'year') {
      filterStart = DateTime(now.year, 1, 1);
      filterEnd = now;
    } else if (_filter.timeRange == 'custom') {
      filterStart = _filter.startDate;
      filterEnd = _filter.endDate;
    }

    final rankings = activeInit != null
        ? data.getInitiativeRankings(
            initiativeId: activeInit.id,
            halaqaId: _filter.halaqaId == 'all' ? null : _filter.halaqaId,
            startDate: filterStart,
            endDate: filterEnd,
          )
        : data.getRankings(
            mosqueId: _filter.mosqueId,
            halaqaId: _filter.halaqaId,
            gender: widget.gender,
            courseId:
                effectiveCourseOrInit == 'all' ? null : effectiveCourseOrInit,
            startDate: filterStart,
            endDate: filterEnd,
          );

    // تمييز بطاقة الطالب الحالي إن كان مسجّلاً كطالب
    final currentStudentId = data.getSessionForRole('student')?.studentId;

    // تجهيز نص الفلتر النشط
    final activeParts = <String>[];
    if (activeInit != null) {
      activeParts.add('مبادرة: ${activeInit.name}');
    } else if (selectedCourse != null) {
      activeParts.add('دورة: ${selectedCourse.name}');
    }
    final tLabel = _timeLabel(_filter);
    if (tLabel.isNotEmpty) activeParts.add(tLabel);
    if (_filter.mosqueId != 'all') {
      final m = mosques.where((e) => e.id == _filter.mosqueId).firstOrNull;
      if (m != null) activeParts.add(m.name);
    }
    if (_filter.halaqaId != 'all') {
      final h = data.getHalaqaById(_filter.halaqaId);
      if (h != null) activeParts.add(h.name);
    }

    final trimmedSearch = widget.searchQuery.trim().toLowerCase();
    final isSearching = trimmedSearch.isNotEmpty;
    final filteredRankings = isSearching
        ? rankings.where((item) {
            final st = item['student'] as Student;
            final mosqueName = ((item['mosqueName'] as String?) ?? '').toLowerCase();
            final halaqaName = ((item['halaqaName'] as String?) ?? '').toLowerCase();
            return st.fullName.toLowerCase().contains(trimmedSearch) ||
                mosqueName.contains(trimmedSearch) ||
                halaqaName.contains(trimmedSearch);
          }).toList()
        : rankings;

    final restRankings =
        rankings.length > 3 ? rankings.sublist(3) : const <Map<String, dynamic>>[];

    return RefreshIndicator(
      onRefresh: () => data.syncWithSupabase(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          widget.bottomPadding + 22,
        ),
        children: [
          // شريط الفرز النشط (يظهر فقط عند تفعيل فلتر غير افتراضي)
          if (activeParts.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.16 : 0.09),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.36 : 0.24),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.filter_list_rounded, size: 15.5, color: primary),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      activeParts.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      if (widget.onClearFilter != null) {
                        widget.onClearFilter!();
                      } else {
                        setState(
                          () => _localFilter = const CompetitionFilterState(),
                        );
                      }
                    },
                    child: Text(
                      'مسح',
                      style: AppTypography.font(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (filteredRankings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 16),
              child: Column(
                children: [
                  Icon(
                    isSearching
                        ? Icons.search_off_rounded
                        : Icons.emoji_events_outlined,
                    size: 46,
                    color: primary.withValues(alpha: 0.45),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isSearching
                        ? 'لا يوجد طالب مطابق للبحث'
                        : 'لا توجد بيانات ترتيب في هذا النطاق حالياً',
                    textAlign: TextAlign.center,
                    style: AppTypography.font(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else if (isSearching) ...[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'نتائج البحث',
                          style: AppTypography.font(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: textSecondary,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${filteredRankings.length} طالب',
                          style: AppTypography.font(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    MihrabResponsiveGrid(
                      maxColumns: 2,
                      twoColAt: 680,
                      horizontalGap: 12,
                      verticalGap: 9,
                      children: [
                        for (final item in filteredRankings)
                          _ChampionListTile(
                            item: item,
                            isDark: isDark,
                            isAttendanceMode: activeInit != null,
                            isCurrentStudent:
                                currentStudentId != null &&
                                (item['student'] as Student).id ==
                                    currentStudentId,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            // منصة التتويج الاحترافية للمراكز الثلاثة الأولى (موسّطة بتناسب أنيق على الشاشات الكبيرة)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 660),
                child: _ChampionsPodium(
                  rankings: rankings,
                  isDark: isDark,
                  isAttendanceMode: activeInit != null,
                  currentStudentId: currentStudentId,
                ),
              ),
            ),

            // باقي الترتيب (من المركز الرابع فما فوق — شبكة عمودين على سطح المكتب)
            if (restRankings.isNotEmpty) ...[
              const SizedBox(height: 18),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'باقي الترتيب',
                            style: AppTypography.font(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: textSecondary,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${rankings.length} طالب',
                            style: AppTypography.font(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      MihrabResponsiveGrid(
                        maxColumns: 2,
                        twoColAt: 680,
                        horizontalGap: 12,
                        verticalGap: 9,
                        children: [
                          for (final item in restRankings)
                            _ChampionListTile(
                              item: item,
                              isDark: isDark,
                              isAttendanceMode: activeInit != null,
                              isCurrentStudent:
                                  currentStudentId != null &&
                                  (item['student'] as Student).id ==
                                      currentStudentId,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// منصة التتويج الاحترافية للمراكز الثلاثة الأولى (ذهبي / فضي / برونزي هادئ وبلا إيموجي).
class _ChampionsPodium extends StatelessWidget {
  final List<Map<String, dynamic>> rankings;
  final bool isDark;
  final bool isAttendanceMode;
  final String? currentStudentId;

  const _ChampionsPodium({
    required this.rankings,
    required this.isDark,
    required this.isAttendanceMode,
    this.currentStudentId,
  });

  @override
  Widget build(BuildContext context) {
    final top1 = rankings.isNotEmpty ? rankings[0] : null;
    final top2 = rankings.length > 1 ? rankings[1] : null;
    final top3 = rankings.length > 2 ? rankings[2] : null;

    final gold = isDark ? const Color(0xFFE9BF5B) : const Color(0xFFB8841E);
    final silver = isDark ? const Color(0xFFC2CBD6) : const Color(0xFF64748B);
    final bronze = isDark ? const Color(0xFFD6996A) : const Color(0xFF9F5B2B);

    return Padding(
      key: const ValueKey('championsPodium'),
      padding: const EdgeInsets.only(top: 18, bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // المركز الثاني
          Expanded(
            flex: 10,
            child: top2 != null
                ? _PodiumColumn(
                    item: top2,
                    rank: 2,
                    accent: silver,
                    pedestalHeight: 62,
                    avatarRadius: 24,
                    isDark: isDark,
                    isAttendanceMode: isAttendanceMode,
                    isCurrentStudent:
                        currentStudentId != null &&
                        (top2['student'] as Student).id == currentStudentId,
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 7),
          // المركز الأول (الأبرز والأعلى)
          Expanded(
            flex: 12,
            child: top1 != null
                ? _PodiumColumn(
                    item: top1,
                    rank: 1,
                    accent: gold,
                    pedestalHeight: 84,
                    avatarRadius: 30,
                    isDark: isDark,
                    isAttendanceMode: isAttendanceMode,
                    isCurrentStudent:
                        currentStudentId != null &&
                        (top1['student'] as Student).id == currentStudentId,
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 7),
          // المركز الثالث
          Expanded(
            flex: 10,
            child: top3 != null
                ? _PodiumColumn(
                    item: top3,
                    rank: 3,
                    accent: bronze,
                    pedestalHeight: 48,
                    avatarRadius: 23,
                    isDark: isDark,
                    isAttendanceMode: isAttendanceMode,
                    isCurrentStudent:
                        currentStudentId != null &&
                        (top3['student'] as Student).id == currentStudentId,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  final Map<String, dynamic> item;
  final int rank;
  final Color accent;
  final double pedestalHeight;
  final double avatarRadius;
  final bool isDark;
  final bool isAttendanceMode;
  final bool isCurrentStudent;

  const _PodiumColumn({
    required this.item,
    required this.rank,
    required this.accent,
    required this.pedestalHeight,
    required this.avatarRadius,
    required this.isDark,
    required this.isAttendanceMode,
    required this.isCurrentStudent,
  });

  @override
  Widget build(BuildContext context) {
    final st = item['student'] as Student;
    final score = item['score'] as int;
    final halaqaName = (item['halaqaName'] as String?) ?? '';
    final scoreLabel = isAttendanceMode
        ? '${(item['present'] as int?) ?? score} حضور'
        : '$score نقطة';
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final isFirst = rank == 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isFirst)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: CustomPaint(
              size: const Size(24, 16),
              painter: _CrownPainter(color: accent),
            ),
          )
        else
          const SizedBox(height: 12),

        // الصورة الشخصية بإطار معدني ووسام المركز أسفلها (وللمركز الأول هالة لهب متوهّجة بنفس لونه)
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            if (isFirst)
              Positioned(
                top: -28,
                bottom: -10,
                left: -28,
                right: -28,
                child: IgnorePointer(
                  child: _ChampionFlameAura(
                    key: const ValueKey('championRank1FlameAura'),
                    color: accent,
                    themeTint: Theme.of(context).colorScheme.primary,
                    isDark: isDark,
                  ),
                ),
              ),
            Container(
              padding: EdgeInsets.all(isFirst ? 3 : 2.2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.92 : 0.82),
                  width: isFirst ? 2.4 : 1.7,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(
                      alpha: isFirst
                          ? (isDark ? 0.46 : 0.34)
                          : (isDark ? 0.18 : 0.12),
                    ),
                    blurRadius: isFirst ? 22 : 10,
                    spreadRadius: isFirst ? 2.5 : 0,
                  ),
                ],
              ),
              child: ProfileImagePicker(
                radius: avatarRadius,
                isEditable: false,
                initialImageUrl: st.profileImageUrl,
                fallbackName: st.fullName,
                onImageChanged: (_) {},
              ),
            ),
            Positioned(
              bottom: -9,
              child: Container(
                width: isFirst ? 23 : 20,
                height: isFirst ? 23 : 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Text(
                  '$rank',
                  style: AppTypography.font(
                    fontSize: isFirst ? 11.5 : 10.5,
                    fontWeight: FontWeight.w900,
                    color: accent,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),

        // الاسم
        Text(
          st.fullName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppTypography.font(
            fontSize: isFirst ? 13 : 11.8,
            fontWeight: FontWeight.w800,
            height: 1.22,
            color: textPrimary,
          ),
        ),
        if (halaqaName.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            halaqaName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.font(
              fontSize: 10.2,
              fontWeight: FontWeight.w600,
              height: 1.25,
              color: textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 6),

        // شارة النقاط / الحضور
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.42 : 0.28),
              width: 0.9,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              isCurrentStudent ? '$scoreLabel • أنت' : scoreLabel,
              maxLines: 1,
              style: AppTypography.font(
                fontSize: isFirst ? 11.5 : 10.6,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // قاعدة المنصة الزجاجية المتدرّجة بحافة علوية مضيئة
        ClipRRect(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(isFirst ? 18 : 15),
            bottom: const Radius.circular(10),
          ),
          child: Container(
            height: pedestalHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(isFirst ? 18 : 15),
                bottom: const Radius.circular(10),
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(
                    alpha: isFirst
                        ? (isDark ? 0.28 : 0.18)
                        : (isDark ? 0.20 : 0.13),
                  ),
                  accent.withValues(alpha: isDark ? 0.08 : 0.05),
                  accent.withValues(alpha: 0.01),
                ],
              ),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.34 : 0.24),
                width: 1.0,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  top: 0,
                  left: 14,
                  right: 14,
                  child: Container(
                    height: isFirst ? 2.6 : 2.0,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.90 : 0.78),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(4),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.45),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    '$rank',
                    style: AppTypography.font(
                      fontSize: isFirst ? 28 : 22,
                      fontWeight: FontWeight.w900,
                      color: accent.withValues(alpha: isDark ? 0.42 : 0.34),
                      height: 1.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// تاج هندسي بسيط ونقي فوق المركز الأول (بلا إيموجي).
class _CrownPainter extends CustomPainter {
  final Color color;

  const _CrownPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(2, size.height - 2)
      ..lineTo(0.8, 4.5)
      ..lineTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.5, 1.2)
      ..lineTo(size.width * 0.72, size.height * 0.52)
      ..lineTo(size.width - 0.8, 4.5)
      ..lineTo(size.width - 2, size.height - 2)
      ..close();

    canvas.drawPath(path, fillPaint);

    final baseRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, size.height - 2.6, size.width - 4, 2.4),
      const Radius.circular(2),
    );
    canvas.drawRRect(baseRect, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ChampionListTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool isDark;
  final bool isAttendanceMode;
  final bool isCurrentStudent;

  const _ChampionListTile({
    required this.item,
    required this.isDark,
    required this.isAttendanceMode,
    required this.isCurrentStudent,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final st = item['student'] as Student;
    final score = item['score'] as int;
    final rank = item['rank'] as int;
    final mosqueName = (item['mosqueName'] as String?) ?? '';
    final halaqaName = (item['halaqaName'] as String?) ?? '';

    final String scoreLabel;
    if (isAttendanceMode) {
      final present = (item['present'] as int?) ?? score;
      final late = (item['late'] as int?) ?? 0;
      scoreLabel = late > 0 ? '$present حضور • $late متأخر' : '$present حضور';
    } else {
      scoreLabel = '$score نقطة';
    }

    final Color? medalAccent = switch (rank) {
      1 => isDark ? const Color(0xFFE9BF5B) : const Color(0xFFB8841E),
      2 => isDark ? const Color(0xFFC2CBD6) : const Color(0xFF64748B),
      3 => isDark ? const Color(0xFFD6996A) : const Color(0xFF9F5B2B),
      _ => null,
    };
    final rankAccent = medalAccent ?? (isCurrentStudent ? primary : textSecondary);
    final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);

    final cardContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // الصف العلوي: المركز + الصورة + الاسم الكامل (بمساحة واسعة) + شارة النقاط
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: medalAccent != null
                    ? medalAccent.withValues(alpha: isDark ? 0.22 : 0.13)
                    : (isCurrentStudent
                        ? primary.withValues(alpha: isDark ? 0.24 : 0.14)
                        : primary.withValues(alpha: isDark ? 0.10 : 0.06)),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: medalAccent != null
                      ? medalAccent.withValues(alpha: isDark ? 0.55 : 0.40)
                      : (isCurrentStudent
                          ? primary.withValues(alpha: 0.55)
                          : primary.withValues(alpha: isDark ? 0.22 : 0.14)),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$rank',
                  style: AppTypography.font(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w800,
                    color: rankAccent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            ProfileImagePicker(
              radius: 19,
              isEditable: false,
              initialImageUrl: st.profileImageUrl,
              fallbackName: st.fullName,
              onImageChanged: (_) {},
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      st.fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  if (isCurrentStudent) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.24 : 0.13),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'أنت',
                        style: AppTypography.font(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w800,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
              decoration: BoxDecoration(
                color: (medalAccent ?? primary)
                    .withValues(alpha: isDark ? 0.16 : 0.09),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (medalAccent ?? primary)
                      .withValues(alpha: isDark ? 0.34 : 0.20),
                ),
              ),
              child: Text(
                scoreLabel,
                style: AppTypography.font(
                  fontSize: 11.6,
                  fontWeight: FontWeight.w800,
                  color: medalAccent ??
                      (isDark ? Colors.white.withValues(alpha: 0.92) : primary),
                ),
              ),
            ),
          ],
        ),
        // الصف السفلي بعرض الكرت الكامل: المسجد والحلقة بلا قصّ
        if (mosqueName.isNotEmpty || halaqaName.isNotEmpty) ...[
          const SizedBox(height: 8),
          Divider(height: 1, thickness: 0.7, color: dividerColor),
          const SizedBox(height: 7),
          Row(
            children: [
              if (mosqueName.isNotEmpty) ...[
                Icon(
                  Icons.mosque_outlined,
                  size: 13.5,
                  color: textSecondary.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    mosqueName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ),
              ],
              if (mosqueName.isNotEmpty && halaqaName.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '•',
                    style: AppTypography.font(
                      fontSize: 12,
                      color: textSecondary.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ],
              if (halaqaName.isNotEmpty) ...[
                Icon(
                  Icons.groups_outlined,
                  size: 14,
                  color: primary.withValues(alpha: 0.82),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    halaqaName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                      color: textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );

    if (isCurrentStudent) {
      return Container(
        padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context, highlighted: true),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: MihrabGlass.glowingBorder(context, highlighted: true),
            width: 1.35,
          ),
        ),
        child: cardContent,
      );
    }

    return AdminCalmCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
      borderRadius: 17,
      child: cardContent,
    );
  }
}

/// هالة لهب متوهّجة ومتحرّكة خلف المركز الأول بنفس لونه ولون الثيم (بلا لون نار برتقالي/أحمر).
class _ChampionFlameAura extends StatefulWidget {
  final Color color;
  final Color themeTint;
  final bool isDark;

  const _ChampionFlameAura({
    super.key,
    required this.color,
    required this.themeTint,
    required this.isDark,
  });

  @override
  State<_ChampionFlameAura> createState() => _ChampionFlameAuraState();
}

class _ChampionFlameAuraState extends State<_ChampionFlameAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  static bool get _animationsAllowed =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    if (_animationsAllowed) {
      _ctrl.repeat();
    } else {
      _ctrl.value = 0.25;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return CustomPaint(
          painter: _ChampionFlameAuraPainter(
            phase: _ctrl.value,
            color: widget.color,
            themeTint: widget.themeTint,
            isDark: widget.isDark,
          ),
        );
      },
    );
  }
}

class _ChampionFlameAuraPainter extends CustomPainter {
  final double phase;
  final Color color;
  final Color themeTint;
  final bool isDark;

  const _ChampionFlameAuraPainter({
    required this.phase,
    required this.color,
    required this.themeTint,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final twoPi = math.pi * 2;
    final t = phase * twoPi;
    final cx = size.width / 2;
    final cy = size.height * 0.58;
    final baseRadius = math.min(size.width, size.height) * 0.34;

    final brightCore = Color.lerp(color, Colors.white, isDark ? 0.48 : 0.30) ?? color;
    final blendedOuter = Color.lerp(color, themeTint, 0.38) ?? color;

    // 1. هالة ضوئية خلفية نابضة بهدوء
    final pulse = 1.0 + 0.07 * math.sin(t);
    final haloRadius = baseRadius * 1.65 * pulse;
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          brightCore.withValues(alpha: isDark ? 0.44 : 0.30),
          color.withValues(alpha: isDark ? 0.28 : 0.18),
          blendedOuter.withValues(alpha: isDark ? 0.10 : 0.06),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 0.78, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: haloRadius));
    canvas.drawCircle(Offset(cx, cy), haloRadius, haloPaint);

    // 2. ألسنة اللهب المضيئة المتصاعدة خلف صورة البطل (بنفس اللون، بلا برتقالي ناري)
    const tongues = <({double dxFactor, double heightFactor, double widthFactor, double offset})>[
      (dxFactor: 0.0, heightFactor: 1.52, widthFactor: 0.58, offset: 0.0),
      (dxFactor: -0.44, heightFactor: 1.24, widthFactor: 0.44, offset: 1.3),
      (dxFactor: 0.44, heightFactor: 1.22, widthFactor: 0.44, offset: 2.6),
      (dxFactor: -0.78, heightFactor: 0.92, widthFactor: 0.34, offset: 3.9),
      (dxFactor: 0.78, heightFactor: 0.90, widthFactor: 0.34, offset: 5.1),
    ];

    for (final wisp in tongues) {
      final sway = math.sin(t + wisp.offset) * 4.2;
      final stretch = 1.0 + 0.10 * math.cos(t * 2 + wisp.offset);
      final baseX = cx + baseRadius * wisp.dxFactor;
      final baseY = cy + baseRadius * 0.28;
      final tipX = baseX + sway;
      final tipY = cy - baseRadius * wisp.heightFactor * stretch;
      final halfW = baseRadius * wisp.widthFactor;

      final flamePath = Path()
        ..moveTo(baseX - halfW, baseY)
        ..cubicTo(
          baseX - halfW * 1.12,
          cy - baseRadius * 0.15,
          tipX - halfW * 0.42,
          tipY + baseRadius * 0.45,
          tipX,
          tipY,
        )
        ..cubicTo(
          tipX + halfW * 0.42,
          tipY + baseRadius * 0.45,
          baseX + halfW * 1.12,
          cy - baseRadius * 0.15,
          baseX + halfW,
          baseY,
        )
        ..close();

      final outerFlamePaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            color.withValues(alpha: isDark ? 0.56 : 0.38),
            blendedOuter.withValues(alpha: isDark ? 0.28 : 0.18),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTRB(baseX - halfW, tipY, baseX + halfW, baseY))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5);
      canvas.drawPath(flamePath, outerFlamePaint);

      // نواة مضيئة داخلية أنعم للسان اللهب
      final innerPath = Path()
        ..moveTo(baseX - halfW * 0.52, baseY - 2)
        ..quadraticBezierTo(
          baseX - halfW * 0.35 + sway * 0.4,
          (baseY + tipY) * 0.52,
          tipX,
          tipY + (baseY - tipY) * 0.28,
        )
        ..quadraticBezierTo(
          baseX + halfW * 0.35 + sway * 0.4,
          (baseY + tipY) * 0.52,
          baseX + halfW * 0.52,
          baseY - 2,
        )
        ..close();

      final innerPaint = Paint()
        ..color = brightCore.withValues(alpha: isDark ? 0.42 : 0.26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
      canvas.drawPath(innerPath, innerPaint);
    }

    // 3. شرارات نور صغيرة هادئة تتصاعد وتتلاشى في الأعلى
    const sparkOffsets = [0.0, 0.28, 0.56, 0.81];
    for (int i = 0; i < sparkOffsets.length; i++) {
      final p = (phase + sparkOffsets[i]) % 1.0;
      final sx = cx + math.sin((i + 1) * 2.1 + t) * (baseRadius * 0.78);
      final sy = cy - baseRadius * (0.45 + p * 1.25);
      final alpha = math.sin(p * math.pi).clamp(0.0, 1.0) * (isDark ? 0.75 : 0.52);
      final r = (1.6 + (1.0 - p) * 1.4);
      canvas.drawCircle(
        Offset(sx, sy),
        r,
        Paint()
          ..color = brightCore.withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
      );
    }
  }

  @override
  bool shouldRepaint(_ChampionFlameAuraPainter old) =>
      old.phase != phase ||
      old.color != color ||
      old.themeTint != themeTint ||
      old.isDark != isDark;
}
