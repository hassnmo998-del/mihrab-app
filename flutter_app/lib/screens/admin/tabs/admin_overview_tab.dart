import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminOverviewTab extends StatefulWidget {
  final Mosque mosque;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminOverviewTab({
    super.key,
    required this.mosque,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminOverviewTab> createState() => _AdminOverviewTabState();
}

class _AdminOverviewTabState extends State<AdminOverviewTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  String _overviewSearch = '';
  String _overviewHalaqaFilter = 'all';
  String _overviewSource = 'regular'; // 'regular' أو معرّف المبادرة
  DateTime _overviewDate = DateTime.now();

  bool get _hasActiveFilter =>
      _overviewHalaqaFilter != 'all' || _overviewSource != 'regular';

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      if (_searchOpen) {
        _searchCtrl.clear();
        _overviewSearch = '';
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

  void _dismissEmptySearch() {
    if (_searchOpen && _overviewSearch.isEmpty) {
      _searchFocus.unfocus();
      setState(() => _searchOpen = false);
    }
  }

  Future<void> _pickDate(BuildContext context) async {
    final d = await showDatePicker(
      context: context,
      initialDate: _overviewDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
    );
    if (d != null && mounted) {
      setState(() => _overviewDate = d);
    }
  }

  Future<void> _showFilterSheet(
    BuildContext context,
    List<Halaqa> halaqat,
    List<Initiative> initiatives,
  ) async {
    String tempHalaqa = _overviewHalaqaFilter;
    String tempSource = _overviewSource;

    await showMihrabGlassSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final theme = Theme.of(sheetCtx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final hasTempFilter =
              tempHalaqa != 'all' || tempSource != 'regular';

          Widget optionTile({
            required String label,
            required bool selected,
            required VoidCallback onTap,
          }) {
            return InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(13),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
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
            title: 'فرز المتابعة',
            icon: Icons.tune_rounded,
            headerTrailing: hasTempFilter
                ? TextButton(
                    onPressed: () {
                      setSheetState(() {
                        tempHalaqa = 'all';
                        tempSource = 'regular';
                      });
                      setState(() {
                        _overviewHalaqaFilter = 'all';
                        _overviewSource = 'regular';
                      });
                    },
                    child: Text(
                      'إعادة تعيين',
                      style: AppTypography.font(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  )
                : null,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'الحلقة',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                optionTile(
                  label: 'جميع الحلقات',
                  selected: tempHalaqa == 'all',
                  onTap: () {
                    setSheetState(() => tempHalaqa = 'all');
                    setState(() => _overviewHalaqaFilter = 'all');
                  },
                ),
                for (final h in halaqat) ...[
                  const SizedBox(height: 6),
                  optionTile(
                    label: h.name,
                    selected: tempHalaqa == h.id,
                    onTap: () {
                      setSheetState(() => tempHalaqa = h.id);
                      setState(() => _overviewHalaqaFilter = h.id);
                    },
                  ),
                ],
                if (initiatives.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'مصدر الحضور',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  optionTile(
                    label: 'الدوام العادي (الحلقات)',
                    selected: tempSource == 'regular',
                    onTap: () {
                      setSheetState(() => tempSource = 'regular');
                      setState(() => _overviewSource = 'regular');
                    },
                  ),
                  for (final init in initiatives) ...[
                    const SizedBox(height: 6),
                    optionTile(
                      label: 'مبادرة: ${init.name}',
                      selected: tempSource == init.id,
                      onTap: () {
                        setSheetState(() => tempSource = init.id);
                        setState(() => _overviewSource = init.id);
                      },
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static (String, Color) _attendanceBadgeMeta(String status) {
    switch (status) {
      case 'present':
        return ('حاضر', AppColors.emeraldSuccess);
      case 'late':
        return ('متأخر', AppColors.goldDark);
      case 'absent':
        return ('غائب', AppColors.attendanceAbsent);
      default:
        return ('لم يُرصد', Colors.blueGrey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final halaqat = data.getHalaqat(mosqueId: widget.mosque.id);
    final initiatives = data.getInitiatives(mosqueId: widget.mosque.id);
    if (_overviewSource != 'regular' &&
        !initiatives.any((i) => i.id == _overviewSource)) {
      _overviewSource = 'regular';
    }
    final overviewItems = data.getExecutiveOverview(
      mosqueId: widget.mosque.id,
      halaqaId: _overviewHalaqaFilter == 'all' ? null : _overviewHalaqaFilter,
      searchQuery: _overviewSearch,
      date: _overviewDate,
      initiativeId: _overviewSource == 'regular' ? null : _overviewSource,
    );

    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dateStr =
        '${_overviewDate.year}/${_overviewDate.month.toString().padLeft(2, '0')}/${_overviewDate.day.toString().padLeft(2, '0')}';

    final activeHalaqaName = _overviewHalaqaFilter == 'all'
        ? null
        : halaqat
            .where((h) => h.id == _overviewHalaqaFilter)
            .map((h) => h.name)
            .firstOrNull;
    final activeInitiativeName = _overviewSource == 'regular'
        ? null
        : initiatives
            .where((i) => i.id == _overviewSource)
            .map((i) => i.name)
            .firstOrNull;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _dismissEmptySearch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: 'جدول المتابعة الشاملة',
            count: overviewItems.length,
            onBack: widget.onBack,
            bottomRow: Row(
              children: [
                AdminHeaderIconPill(
                  key: const ValueKey('adminOverviewSearchToggle'),
                  tooltip: 'بحث',
                  icon: Icons.search_rounded,
                  active: _searchOpen || _overviewSearch.isNotEmpty,
                  onTap: _toggleSearch,
                ),
                const SizedBox(width: 8),
                AdminHeaderIconPill(
                  key: const ValueKey('adminOverviewFilterButton'),
                  tooltip: 'فرز',
                  icon: Icons.tune_rounded,
                  active: _hasActiveFilter,
                  showActiveDot: _hasActiveFilter,
                  onTap: () => _showFilterSheet(context, halaqat, initiatives),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: AdminHeaderActionPill(
                    key: const ValueKey('adminOverviewDateButton'),
                    label: dateStr,
                    icon: Icons.calendar_today_outlined,
                    onTap: () => _pickDate(context),
                  ),
                ),
              ],
            ),
            extraBelow: AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _searchOpen
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextField(
                  key: const ValueKey('adminOverviewSearchField'),
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  onChanged: (v) => setState(() => _overviewSearch = v.trim()),
                  decoration: adminInputDecoration(
                    context,
                    label: 'بحث باسم الطالب أو الكود...',
                    prefixIcon: Icons.search_rounded,
                  ).copyWith(
                    suffixIcon: _overviewSearch.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _overviewSearch = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),

          if (_hasActiveFilter)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (activeHalaqaName != null)
                          'الحلقة: $activeHalaqaName',
                        if (activeInitiativeName != null)
                          'المبادرة: $activeInitiativeName',
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() {
                      _overviewHalaqaFilter = 'all';
                      _overviewSource = 'regular';
                    }),
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Text(
                        'مسح الفرز',
                        style: AppTypography.font(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w800,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () => context.read<DataService>().syncWithSupabase(),
              child: overviewItems.isEmpty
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
                            'لا توجد بيانات مطابقة للبحث أو التاريخ المحدد',
                            style: AppTypography.font(
                              fontSize: 14,
                              color: textSecondary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        // على الهاتف: بطاقات متابعة منظّمة وواضحة بلا سكرول أفقي كارثي
                        if (constraints.maxWidth < 720) {
                          return ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              16,
                              4,
                              16,
                              widget.bottomPadding + 20,
                            ),
                            itemCount: overviewItems.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, idx) =>
                                _buildMobileOverviewCard(
                              context: context,
                              item: overviewItems[idx],
                              isDark: isDark,
                              primary: primary,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                            ),
                          );
                        }

                        // على الشاشات العريضة: جدول زجاجي أنيق ومنسّق
                        return _buildDesktopGlassTable(
                          context: context,
                          constraints: constraints,
                          overviewItems: overviewItems,
                          isDark: isDark,
                          primary: primary,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileOverviewCard({
    required BuildContext context,
    required Map<String, dynamic> item,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final student = item['student'] as Student;
    final halaqa = item['halaqa'] as Halaqa;
    final sheikh = item['sheikh'] as Sheikh;
    final att = item['attendance'] as AttendanceRecord;
    final lastQuran = item['lastQuran'] as MemorizationRecord?;
    final lastHadith = item['lastHadith'] as PointsLog?;
    final completedAjza = item['completedAjza'] as int;
    final totalPoints = item['totalPoints'] as int;

    final (attLabel, attColor) = _attendanceBadgeMeta(att.status);
    final quranText = lastQuran != null
        ? 'سورة ${lastQuran.surahName} (${lastQuran.fromAyah}-${lastQuran.toAyah})'
        : 'لا يوجد';
    final hadithText = lastHadith != null
        ? lastHadith.reason.replaceAll('تسميع حديث نبوي شريف: ', '')
        : 'لا يوجد';

    return AdminCalmCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الصف العلوي: الطالب + الحلقة والشيخ + حالة الحضور بالزاوية
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileImagePicker(
                radius: 20,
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
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            student.fullName,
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
                            color: attColor.withValues(
                              alpha: isDark ? 0.20 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: attColor.withValues(
                                alpha: isDark ? 0.44 : 0.28,
                              ),
                            ),
                          ),
                          child: Text(
                            attLabel,
                            style: AppTypography.font(
                              fontSize: 11.2,
                              fontWeight: FontWeight.w800,
                              color: attColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.groups_outlined,
                          size: 14,
                          color: primary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            halaqa.name,
                            key: ValueKey('overviewCardHalaqa-${student.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 12.4,
                              fontWeight: FontWeight.w700,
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
                          Icons.person_outline_rounded,
                          size: 14,
                          color: textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            sheikh.fullName,
                            key: ValueKey('overviewCardSheikh-${student.id}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 12.4,
                              fontWeight: FontWeight.w600,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // شبكة التسميع المختصرة (القرآن والحديث)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.08 : 0.045),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.18 : 0.12),
              ),
            ),
            child: Column(
              children: [
                _OverviewInfoLine(
                  icon: Icons.menu_book_outlined,
                  label: 'آخر قرآن:',
                  value: quranText,
                  accent: primary,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
                const SizedBox(height: 6),
                _OverviewInfoLine(
                  icon: Icons.auto_stories_outlined,
                  label: 'آخر حديث:',
                  value: hadithText,
                  accent: AppColors.goldDark,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // السطر السفلي: الأجزاء المتقنة + مجموع النقاط
          Divider(
            height: 1,
            thickness: 0.75,
            color: primary.withValues(alpha: isDark ? 0.18 : 0.12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.verified_outlined, size: 15, color: primary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'المتقن: $completedAjza / 30 جزء',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: isDark ? 0.18 : 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$totalPoints نقطة',
                  style: AppTypography.font(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.goldLight : AppColors.goldDark,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopGlassTable({
    required BuildContext context,
    required BoxConstraints constraints,
    required List<Map<String, dynamic>> overviewItems,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final dividerColor = primary.withValues(alpha: isDark ? 0.18 : 0.12);
    final colStyle = AppTypography.font(
      fontSize: 13.5,
      fontWeight: FontWeight.w800,
      color: primary,
    );

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 4, 16, widget.bottomPadding + 20),
      child: AdminCalmCard(
        padding: EdgeInsets.zero,
        borderRadius: 18,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth - 34),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: dividerColor),
              child: DataTable(
                headingRowHeight: 50,
                dataRowMinHeight: 56,
                dataRowMaxHeight: 64,
                horizontalMargin: 18,
                columnSpacing: 24,
                headingRowColor: WidgetStatePropertyAll(
                  primary.withValues(alpha: isDark ? 0.14 : 0.08),
                ),
                columns: [
                  DataColumn(label: Text('الطالب', style: colStyle)),
                  DataColumn(label: Text('الحلقة', style: colStyle)),
                  DataColumn(label: Text('الشيخ', style: colStyle)),
                  DataColumn(label: Text('الحضور', style: colStyle)),
                  DataColumn(label: Text('آخر قرآن', style: colStyle)),
                  DataColumn(label: Text('آخر حديث', style: colStyle)),
                  DataColumn(label: Text('الأجزاء', style: colStyle)),
                  DataColumn(label: Text('النقاط', style: colStyle)),
                ],
                rows: overviewItems.map((item) {
                  final student = item['student'] as Student;
                  final halaqa = item['halaqa'] as Halaqa;
                  final sheikh = item['sheikh'] as Sheikh;
                  final att = item['attendance'] as AttendanceRecord;
                  final lastQuran = item['lastQuran'] as MemorizationRecord?;
                  final lastHadith = item['lastHadith'] as PointsLog?;
                  final completedAjza = item['completedAjza'] as int;
                  final totalPoints = item['totalPoints'] as int;
                  final (attLabel, attColor) = _attendanceBadgeMeta(att.status);

                  return DataRow(
                    cells: [
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ProfileImagePicker(
                              radius: 15,
                              isEditable: false,
                              initialImageUrl: student.profileImageUrl,
                              fallbackName: student.fullName,
                              onImageChanged: (_) {},
                            ),
                            const SizedBox(width: 8),
                            Text(
                              student.fullName,
                              style: AppTypography.font(
                                fontSize: 13.2,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(
                        Text(
                          halaqa.name,
                          style: AppTypography.font(
                            fontSize: 12.8,
                            color: textSecondary,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          sheikh.fullName,
                          style: AppTypography.font(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: attColor.withValues(
                              alpha: isDark ? 0.20 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            attLabel,
                            style: AppTypography.font(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w800,
                              color: attColor,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          lastQuran != null
                              ? 'سورة ${lastQuran.surahName} (${lastQuran.fromAyah}-${lastQuran.toAyah})'
                              : 'لا يوجد',
                          style: AppTypography.font(
                            fontSize: 12.5,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          lastHadith != null
                              ? lastHadith.reason
                                  .replaceAll('تسميع حديث نبوي شريف: ', '')
                              : 'لا يوجد',
                          style: AppTypography.font(
                            fontSize: 12.5,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          '$completedAjza / 30',
                          style: AppTypography.font(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          '$totalPoints نقطة',
                          style: AppTypography.font(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.goldLight
                                : AppColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverviewInfoLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final Color textPrimary;
  final Color textSecondary;

  const _OverviewInfoLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: accent),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTypography.font(
            fontSize: 11.8,
            fontWeight: FontWeight.w700,
            color: textSecondary,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: AppTypography.font(
              fontSize: 12.2,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
