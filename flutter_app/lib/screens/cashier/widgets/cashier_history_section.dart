import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// سجل صرف الجوائز والمستحقات بالستايل الزجاجي الجديد.
class CashierHistorySection extends StatefulWidget {
  final List<RewardRedemption> allRedemptions;
  final List<Reward> allRewards;
  final List<Student> students;
  final List<Halaqa> halaqat;

  /// الجوامع المعتمد الصراف للصرف فيها: المعرّف -> الاسم.
  final Map<String, String> mosqueOptions;

  /// الجامع النشط حالياً في شريط التبديل بالأعلى.
  final String activeMosqueId;

  const CashierHistorySection({
    super.key,
    required this.allRedemptions,
    required this.allRewards,
    required this.students,
    required this.halaqat,
    required this.mosqueOptions,
    required this.activeMosqueId,
  });

  @override
  State<CashierHistorySection> createState() => _CashierHistorySectionState();
}

class _CashierHistorySectionState extends State<CashierHistorySection> {
  static final DateFormat _dateFmt = DateFormat('yyyy/MM/dd');
  static final DateFormat _dateTimeFmt = DateFormat('yyyy/MM/dd • hh:mm a');

  late String _mosqueFilter;
  String _halaqaFilter = 'all';
  String _statusFilter = 'all';
  String _periodFilter = 'all';
  String _sortMode = 'newest';
  String _search = '';

  bool _filtersOpen = false;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _mosqueFilter = widget.activeMosqueId;
  }

  @override
  void didUpdateWidget(covariant CashierHistorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeMosqueId != widget.activeMosqueId &&
        _mosqueFilter == oldWidget.activeMosqueId) {
      _mosqueFilter = widget.activeMosqueId;
      _halaqaFilter = 'all';
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Map<String, Student> get _studentById =>
      {for (final s in widget.students) s.id: s};

  Map<String, Halaqa> get _halaqaById =>
      {for (final h in widget.halaqat) h.id: h};

  String? _halaqaIdOf(RewardRedemption r, Map<String, Student> students) =>
      students[r.studentId]?.halaqaId;

  String _halaqaNameOf(
    RewardRedemption r,
    Map<String, Student> students,
    Map<String, Halaqa> halaqat,
  ) {
    final hId = _halaqaIdOf(r, students);
    if (hId == null || hId.isEmpty) return 'حلقة غير محددة';
    return halaqat[hId]?.name ?? 'حلقة غير محددة';
  }

  String _studentCodeOf(RewardRedemption r, Map<String, Student> students) =>
      students[r.studentId]?.code ?? '—';

  List<Halaqa> get _halaqaScope => widget.halaqat
      .where((h) => _mosqueFilter == 'all' || h.mosqueId == _mosqueFilter)
      .toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  String get _effectiveHalaqaFilter =>
      _halaqaScope.any((h) => h.id == _halaqaFilter) ? _halaqaFilter : 'all';

  DateTime _effectiveDate(RewardRedemption r) => r.dispensedAt ?? r.redeemedAt;

  bool _matchesPeriod(RewardRedemption r) {
    if (_periodFilter == 'all') return true;
    final now = DateTime.now();
    final d = _effectiveDate(r);
    switch (_periodFilter) {
      case 'today':
        return d.year == now.year && d.month == now.month && d.day == now.day;
      case 'week':
        final startOfWeek = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday % 7));
        return d.isAfter(startOfWeek);
      case 'month':
        return d.year == now.year && d.month == now.month;
      default:
        return true;
    }
  }

  int get _advancedFilterCount => [
        _statusFilter != 'all',
        _effectiveHalaqaFilter != 'all',
        _sortMode != 'newest',
        _mosqueFilter != widget.activeMosqueId,
      ].where((on) => on).length;

  bool get _anyFilterActive =>
      _advancedFilterCount > 0 ||
      _periodFilter != 'all' ||
      _search.trim().isNotEmpty;

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _mosqueFilter = widget.activeMosqueId;
      _halaqaFilter = 'all';
      _statusFilter = 'all';
      _periodFilter = 'all';
      _sortMode = 'newest';
      _search = '';
    });
  }

  String get _periodLabel {
    switch (_periodFilter) {
      case 'today':
        return 'اليوم';
      case 'week':
        return 'هذا الأسبوع';
      case 'month':
        return 'هذا الشهر';
      default:
        return 'كل الفترات';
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

    final students = _studentById;
    final halaqat = _halaqaById;

    // 1) استبعاد الطلبات المعلّقة لجوائز أوقفتها الإدارة
    final base = widget.allRedemptions.where((r) {
      if (r.status != 'pending') return true;
      final reward =
          widget.allRewards.where((rew) => rew.id == r.rewardId).firstOrNull;
      return reward?.isActive ?? true;
    }).toList();

    // 2) تطبيق الفلاتر
    final query = _search.trim().toLowerCase();
    final halaqaFilter = _effectiveHalaqaFilter;
    final filtered = base.where((r) {
      if (_mosqueFilter != 'all' && r.mosqueId != _mosqueFilter) return false;
      if (halaqaFilter != 'all' && _halaqaIdOf(r, students) != halaqaFilter) {
        return false;
      }
      if (_statusFilter != 'all' && r.status != _statusFilter) return false;
      if (!_matchesPeriod(r)) return false;
      if (query.isNotEmpty) {
        final haystack = [
          r.studentName,
          r.rewardTitle,
          r.redemptionCode,
          r.mosqueName,
          _studentCodeOf(r, students),
          _halaqaNameOf(r, students, halaqat),
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();

    // 3) الفرز
    filtered.sort((a, b) {
      switch (_sortMode) {
        case 'oldest':
          return _effectiveDate(a).compareTo(_effectiveDate(b));
        case 'points_desc':
          return b.pointsSpent.compareTo(a.pointsSpent);
        case 'points_asc':
          return a.pointsSpent.compareTo(b.pointsSpent);
        case 'student':
          return a.studentName.compareTo(b.studentName);
        case 'halaqa':
          return _halaqaNameOf(a, students, halaqat)
              .compareTo(_halaqaNameOf(b, students, halaqat));
        default:
          return _effectiveDate(b).compareTo(_effectiveDate(a));
      }
    });

    final dispensed = filtered.where((r) => r.status == 'dispensed').toList();
    final pending = filtered.where((r) => r.status == 'pending').toList();
    final dispensedPoints =
        dispensed.fold<int>(0, (sum, r) => sum + r.pointsSpent);
    final pendingPoints = pending.fold<int>(0, (sum, r) => sum + r.pointsSpent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          context,
          filtered,
          students,
          halaqat,
          primary,
          textPrimary,
          textSecondary,
        ),
        const SizedBox(height: 12),
        _buildFilters(
          context,
          isDark,
          primary,
          textPrimary,
          textSecondary,
          dividerColor,
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4),
          child: Text(
            _anyFilterActive
                ? 'النتيجة: ${filtered.length} من ${base.length} عملية'
                : 'كل العمليات: ${filtered.length}',
            style: AppTypography.font(
              fontSize: 12.2,
              fontWeight: FontWeight.w700,
              color: textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _buildSettlementSummary(
          context: context,
          isDark: isDark,
          primary: primary,
          textPrimary: textPrimary,
          textSecondary: textSecondary,
          dividerColor: dividerColor,
          dispensedCount: dispensed.length,
          dispensedPoints: dispensedPoints,
          pendingCount: pending.length,
          pendingPoints: pendingPoints,
          dispensedList: dispensed,
          students: students,
          halaqat: halaqat,
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          AdminCalmCard(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                Icon(
                  Icons.inbox_outlined,
                  size: 40,
                  color: primary.withValues(alpha: 0.45),
                ),
                const SizedBox(height: 8),
                Text(
                  _anyFilterActive
                      ? 'لا توجد عمليات مطابقة للفلاتر المختارة'
                      : 'لا توجد عمليات صرف بعد',
                  textAlign: TextAlign.center,
                  style: AppTypography.font(
                    fontSize: 13.5,
                    color: textSecondary,
                  ),
                ),
                if (_anyFilterActive) ...[
                  const SizedBox(height: 10),
                  AdminHeaderActionPill(
                    label: 'عرض كل العمليات',
                    icon: Icons.restart_alt_rounded,
                    filled: true,
                    onTap: _resetFilters,
                  ),
                ],
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _buildRecordCard(
              context,
              filtered[index],
              students,
              halaqat,
              isDark,
              primary,
              textPrimary,
              textSecondary,
              dividerColor,
            ),
          ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    List<RewardRedemption> filtered,
    Map<String, Student> students,
    Map<String, Halaqa> halaqat,
    Color primary,
    Color textPrimary,
    Color textSecondary,
  ) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_rounded, size: 19, color: primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'سجل الصرف والمستحقات',
                style: AppTypography.font(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
        if (filtered.isNotEmpty)
          AdminHeaderActionPill(
            label: 'مشاركة الكشف',
            icon: Icons.ios_share_rounded,
            filled: true,
            onTap: () => _shareStatement(filtered, students, halaqat),
          ),
      ],
    );
  }

  void _shareStatement(
    List<RewardRedemption> filtered,
    Map<String, Student> students,
    Map<String, Halaqa> halaqat,
  ) {
    final mosqueLabel = _mosqueFilter == 'all'
        ? 'كل الجوامع المعتمدة'
        : (widget.mosqueOptions[_mosqueFilter] ?? 'الجامع');
    final halaqaFilter = _effectiveHalaqaFilter;
    final halaqaLabel = halaqaFilter == 'all'
        ? 'كل الحلقات'
        : (halaqat[halaqaFilter]?.name ?? 'حلقة');

    final dispensed = filtered.where((r) => r.status == 'dispensed').toList();
    final totalPoints = dispensed.fold<int>(0, (sum, r) => sum + r.pointsSpent);

    final buffer = StringBuffer()
      ..writeln('كشف صرف الجوائز')
      ..writeln('الجامع: $mosqueLabel')
      ..writeln('الحلقة: $halaqaLabel')
      ..writeln('الفترة: $_periodLabel')
      ..writeln('تاريخ الكشف: ${_dateFmt.format(DateTime.now())}')
      ..writeln('──────────────');

    for (final r in filtered) {
      final halaqaName = _halaqaNameOf(r, students, halaqat);
      final statusLabel = r.status == 'dispensed' ? 'تم التسليم' : 'قيد الانتظار';
      buffer
        ..writeln(
          '• ${r.studentName} (${_studentCodeOf(r, students)}) - $halaqaName',
        )
        ..writeln('  الجامع: ${r.mosqueName}')
        ..writeln('  الجائزة: ${r.rewardTitle} - ${r.pointsSpent} نقطة')
        ..writeln(
          '  الحالة: $statusLabel - ${_dateTimeFmt.format(_effectiveDate(r))}',
        )
        ..writeln(
          '  القسيمة: ${r.redemptionCode}'
          '${r.cashierName != null ? ' - الصراف: ${r.cashierName}' : ''}',
        );
    }

    buffer
      ..writeln('──────────────')
      ..writeln('عدد الجوائز المسلّمة: ${dispensed.length}')
      ..writeln('إجمالي النقاط المستحقة على الجامع: $totalPoints نقطة');

    Share.share(buffer.toString());
  }

  Widget _buildFilters(
    BuildContext context,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
    Color dividerColor,
  ) {
    final halaqaItems = _halaqaScope;
    final activeCount = _advancedFilterCount;

    return AdminCalmCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  style: AppTypography.font(fontSize: 13.4, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'بحث باسم الطالب أو الجائزة',
                    prefixIcon: Icons.search_rounded,
                  ).copyWith(
                    isDense: true,
                    suffixIcon: _search.isEmpty
                        ? null
                        : IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: primary,
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _search = '');
                            },
                          ),
                  ),
                  onChanged: (val) => setState(() => _search = val),
                ),
              ),
              const SizedBox(width: 8),
              _filtersToggleButton(context, isDark, primary, activeCount),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _filterChip(
                context,
                'كل الفترات',
                _periodFilter == 'all',
                () => setState(() => _periodFilter = 'all'),
              ),
              _filterChip(
                context,
                'اليوم',
                _periodFilter == 'today',
                () => setState(() => _periodFilter = 'today'),
              ),
              _filterChip(
                context,
                'هذا الأسبوع',
                _periodFilter == 'week',
                () => setState(() => _periodFilter = 'week'),
              ),
              _filterChip(
                context,
                'هذا الشهر',
                _periodFilter == 'month',
                () => setState(() => _periodFilter = 'month'),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: !_filtersOpen
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(height: 1, thickness: 0.8, color: dividerColor),
                        const SizedBox(height: 12),
                        Text(
                          'حالة الجائزة',
                          style: AppTypography.font(
                            fontSize: 12.6,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _filterChip(
                              context,
                              'الكل',
                              _statusFilter == 'all',
                              () => setState(() => _statusFilter = 'all'),
                            ),
                            _filterChip(
                              context,
                              'تم التسليم',
                              _statusFilter == 'dispensed',
                              () => setState(() => _statusFilter = 'dispensed'),
                            ),
                            _filterChip(
                              context,
                              'قيد الانتظار',
                              _statusFilter == 'pending',
                              () => setState(() => _statusFilter = 'pending'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isNarrow = constraints.maxWidth < 520;
                            final fields = <Widget>[
                              if (widget.mosqueOptions.length > 1)
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _mosqueFilter,
                                  style: AppTypography.font(
                                    fontSize: 13.2,
                                    color: textPrimary,
                                  ),
                                  decoration: adminInputDecoration(
                                    context,
                                    label: 'الجامع',
                                    prefixIcon: Icons.mosque_outlined,
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'all',
                                      child: Text(
                                        'كل الجوامع المعتمدة',
                                        style: AppTypography.font(
                                          fontSize: 13,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    ...widget.mosqueOptions.entries.map(
                                      (e) => DropdownMenuItem(
                                        value: e.key,
                                        child: Text(
                                          e.value,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.font(
                                            fontSize: 13,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (val) => setState(() {
                                    _mosqueFilter = val ?? 'all';
                                    _halaqaFilter = 'all';
                                  }),
                                ),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: _effectiveHalaqaFilter,
                                style: AppTypography.font(
                                  fontSize: 13.2,
                                  color: textPrimary,
                                ),
                                decoration: adminInputDecoration(
                                  context,
                                  label: 'الحلقة',
                                  prefixIcon: Icons.groups_2_outlined,
                                ),
                                items: [
                                  DropdownMenuItem(
                                    value: 'all',
                                    child: Text(
                                      'كل الحلقات',
                                      style: AppTypography.font(
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  ...halaqaItems.map(
                                    (h) => DropdownMenuItem(
                                      value: h.id,
                                      child: Text(
                                        h.name,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 13,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) => setState(
                                  () => _halaqaFilter = val ?? 'all',
                                ),
                              ),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: _sortMode,
                                style: AppTypography.font(
                                  fontSize: 13.2,
                                  color: textPrimary,
                                ),
                                decoration: adminInputDecoration(
                                  context,
                                  label: 'الترتيب',
                                  prefixIcon: Icons.sort_rounded,
                                ),
                                items: [
                                  DropdownMenuItem(
                                    value: 'newest',
                                    child: Text(
                                      'الأحدث أولاً',
                                      style: AppTypography.font(
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'oldest',
                                    child: Text(
                                      'الأقدم أولاً',
                                      style: AppTypography.font(
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'points_desc',
                                    child: Text(
                                      'الأعلى نقاطاً',
                                      style: AppTypography.font(
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'points_asc',
                                    child: Text(
                                      'الأقل نقاطاً',
                                      style: AppTypography.font(
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'student',
                                    child: Text(
                                      'حسب اسم الطالب',
                                      style: AppTypography.font(
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'halaqa',
                                    child: Text(
                                      'حسب الحلقة',
                                      style: AppTypography.font(
                                        fontSize: 13,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) => setState(
                                  () => _sortMode = val ?? 'newest',
                                ),
                              ),
                            ];

                            if (isNarrow) {
                              return Column(
                                children: [
                                  for (var i = 0; i < fields.length; i++) ...[
                                    if (i > 0) const SizedBox(height: 10),
                                    fields[i],
                                  ],
                                ],
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < fields.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 10),
                                  Expanded(child: fields[i]),
                                ],
                              ],
                            );
                          },
                        ),
                        if (_anyFilterActive) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              onPressed: _resetFilters,
                              icon: Icon(
                                Icons.restart_alt_rounded,
                                size: 17,
                                color: primary,
                              ),
                              label: Text(
                                'إعادة الضبط',
                                style: AppTypography.font(
                                  fontSize: 12.6,
                                  fontWeight: FontWeight.w800,
                                  color: primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filtersToggleButton(
    BuildContext context,
    bool isDark,
    Color primary,
    int activeCount,
  ) {
    final highlighted = _filtersOpen || activeCount > 0;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Tooltip(
      message: _filtersOpen
          ? 'إخفاء التصفية'
          : 'تصفية حسب الحالة والحلقة والترتيب',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => setState(() => _filtersOpen = !_filtersOpen),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(context, highlighted: highlighted),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: MihrabGlass.glowingBorder(
                  context,
                  highlighted: highlighted,
                ),
                width: highlighted ? 1.4 : 1.1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 17,
                  color: highlighted ? primary : textSecondary,
                ),
                const SizedBox(width: 5),
                Text(
                  activeCount > 0 ? 'تصفية ($activeCount)' : 'تصفية',
                  style: AppTypography.font(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w800,
                    color: highlighted
                        ? (isDark ? Colors.white : primary)
                        : textSecondary,
                  ),
                ),
                Icon(
                  _filtersOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 17,
                  color: highlighted ? primary : textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterChip(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return ChoiceChip(
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      showCheckmark: false,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      label: Text(
        label,
        style: AppTypography.font(
          fontSize: 11.8,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? (isDark ? Colors.white : primary) : textSecondary,
        ),
      ),
      selected: selected,
      selectedColor: MihrabGlass.cardFill(context, highlighted: true),
      backgroundColor: MihrabGlass.cardFill(context),
      side: BorderSide(
        color: selected
            ? MihrabGlass.glowingBorder(context, highlighted: true)
            : primary.withValues(alpha: isDark ? 0.24 : 0.16),
        width: selected ? 1.3 : 0.9,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildSettlementSummary({
    required BuildContext context,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
    required Color dividerColor,
    required int dispensedCount,
    required int dispensedPoints,
    required int pendingCount,
    required int pendingPoints,
    required List<RewardRedemption> dispensedList,
    required Map<String, Student> students,
    required Map<String, Halaqa> halaqat,
  }) {
    final okAccent =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final goldAccent =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final warnAccent =
        isDark ? const Color(0xFFD9985A) : const Color(0xFFB46924);

    final groupByMosque = _mosqueFilter == 'all';
    final Map<String, _GroupTotals> groups = {};
    for (final r in dispensedList) {
      final key = groupByMosque
          ? (r.mosqueName.isEmpty ? 'جامع غير محدد' : r.mosqueName)
          : _halaqaNameOf(r, students, halaqat);
      final g = groups.putIfAbsent(key, () => _GroupTotals());
      g.count += 1;
      g.points += r.pointsSpent;
    }
    final sortedGroups = groups.entries.toList()
      ..sort((a, b) => b.value.points.compareTo(a.value.points));

    return AdminCalmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: goldAccent,
                size: 18,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'ملخص المستحقات ($_periodLabel)',
                  style: AppTypography.font(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _summaryTile(
                  value: '$dispensedCount',
                  label: 'جائزة مسلّمة',
                  color: okAccent,
                  textSecondary: textSecondary,
                ),
              ),
              Expanded(
                child: _summaryTile(
                  value: '$dispensedPoints',
                  label: 'نقطة مستحقة',
                  color: goldAccent,
                  textSecondary: textSecondary,
                ),
              ),
              Expanded(
                child: _summaryTile(
                  value: '$pendingCount',
                  label: 'قيد الانتظار ($pendingPoints ن)',
                  color: warnAccent,
                  textSecondary: textSecondary,
                ),
              ),
            ],
          ),
          if (sortedGroups.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 0.75, color: dividerColor),
            const SizedBox(height: 10),
            Text(
              groupByMosque ? 'التفصيل حسب الجامع:' : 'التفصيل حسب الحلقة:',
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: FontWeight.w800,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            ...sortedGroups.map(
              (e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3.5),
                child: Row(
                  children: [
                    Icon(
                      groupByMosque
                          ? Icons.mosque_outlined
                          : Icons.groups_2_outlined,
                      size: 14,
                      color: textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        e.key,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 12.4,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${e.value.count} جائزة',
                      style: AppTypography.font(
                        fontSize: 11.4,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${e.value.points} نقطة',
                      style: AppTypography.font(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.2,
                        color: goldAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryTile({
    required String value,
    required String label,
    required Color color,
    required Color textSecondary,
  }) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: AppTypography.font(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.font(
            fontSize: 10.6,
            color: textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildRecordCard(
    BuildContext context,
    RewardRedemption item,
    Map<String, Student> students,
    Map<String, Halaqa> halaqat,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
    Color dividerColor,
  ) {
    final isDispensed = item.status == 'dispensed';
    final statusColor = isDispensed
        ? (isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561))
        : (isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A));
    final goldAccent =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final halaqaName = _halaqaNameOf(item, students, halaqat);
    final studentCode = _studentCodeOf(item, students);

    return AdminCalmCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.18 : 0.11),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: statusColor.withValues(alpha: isDark ? 0.38 : 0.24),
                  ),
                ),
                child: Icon(
                  isDispensed
                      ? Icons.check_rounded
                      : Icons.hourglass_top_rounded,
                  color: statusColor,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.studentName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'كود الطالب: $studentCode',
                      style: AppTypography.font(
                        fontSize: 11.4,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: statusColor.withValues(alpha: isDark ? 0.40 : 0.26),
                  ),
                ),
                child: Text(
                  isDispensed ? 'تم التسليم' : 'قيد الانتظار',
                  style: AppTypography.font(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _infoTag(
                Icons.mosque_outlined,
                item.mosqueName.isEmpty ? 'جامع غير محدد' : item.mosqueName,
                isDark,
                primary,
                textSecondary,
              ),
              _infoTag(
                Icons.groups_2_outlined,
                halaqaName,
                isDark,
                primary,
                textSecondary,
              ),
              _infoTag(
                Icons.card_giftcard_outlined,
                item.rewardTitle,
                isDark,
                primary,
                textPrimary,
              ),
            ],
          ),
          const SizedBox(height: 9),
          Divider(height: 1, thickness: 0.75, color: dividerColor),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.stars_rounded, size: 15, color: goldAccent),
              const SizedBox(width: 4),
              Text(
                '${item.pointsSpent} نقطة',
                style: AppTypography.font(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.6,
                  color: goldAccent,
                ),
              ),
              const SizedBox(width: 12),
              Icon(Icons.event_outlined, size: 14, color: textSecondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _dateTimeFmt.format(_effectiveDate(item)),
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 11.4,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'القسيمة: ${item.redemptionCode}'
            '${item.cashierName != null ? ' • الصراف: ${item.cashierName}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.font(
              fontSize: 11,
              color: textSecondary.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTag(
    IconData icon,
    String label,
    bool isDark,
    Color primary,
    Color textColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.5),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.10 : 0.055),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: textColor.withValues(alpha: 0.85)),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupTotals {
  int count = 0;
  int points = 0;
}
