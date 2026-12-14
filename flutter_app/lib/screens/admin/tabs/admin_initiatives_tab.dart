import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/data_service.dart';
import '../../../services/initiative_schedule.dart';
import '../../shared/initiative_attendance_board.dart';
import '../dialogs/admin_initiative_form_dialog.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

/// تبويب «المبادرات» في إدارة المسجد بالتصميم الزجاجي الموحّد:
/// - إنشاء وتعديل وأرشفة وحذف المبادرات بنوافذ سفلية زجاجية.
/// - تبديل سلس بين إدارة المبادرات ورصد الحضور والترتيب.
class AdminInitiativesTab extends StatefulWidget {
  final Mosque mosque;
  final List<Sheikh> sheikhs;
  final List<Halaqa> halaqat;
  final List<Student> allStudents;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminInitiativesTab({
    super.key,
    required this.mosque,
    required this.sheikhs,
    required this.halaqat,
    required this.allStudents,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminInitiativesTab> createState() => _AdminInitiativesTabState();
}

class _AdminInitiativesTabState extends State<AdminInitiativesTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  int _section = 0; // 0: إدارة المبادرات، 1: رصد الحضور والترتيب
  String _statusFilter = 'all'; // 'all', 'active', 'archived'
  bool _searchOpen = false;
  String _searchQuery = '';
  String? _focusedInitiativeId;

  static const Map<String, String> _statusLabels = {
    'all': 'الكل',
    'active': 'النشطة فقط',
    'archived': 'المنتهية / المؤرشفة',
  };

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

  void _dismissEmptySearch() {
    if (_searchOpen && _searchQuery.isEmpty) {
      _searchFocus.unfocus();
      setState(() => _searchOpen = false);
    }
  }

  Future<void> _showStatusFilterSheet(BuildContext context) async {
    await showMihrabGlassSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

        return MihrabGlassSheetContainer(
          title: 'فرز المبادرات',
          icon: Icons.tune_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in _statusLabels.entries) ...[
                InkWell(
                  onTap: () {
                    setState(() => _statusFilter = entry.key);
                    Navigator.of(sheetCtx).pop();
                  },
                  borderRadius: BorderRadius.circular(13),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: _statusFilter == entry.key
                          ? primary.withValues(alpha: isDark ? 0.22 : 0.13)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: _statusFilter == entry.key
                            ? primary
                            : primary.withValues(alpha: isDark ? 0.22 : 0.14),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.value,
                            style: AppTypography.font(
                              fontSize: 13.8,
                              fontWeight: _statusFilter == entry.key
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: _statusFilter == entry.key
                                  ? primary
                                  : textPrimary,
                            ),
                          ),
                        ),
                        if (_statusFilter == entry.key)
                          Icon(Icons.check_rounded, size: 18, color: primary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    DataService data,
    Initiative init,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف المبادرة',
      message:
          'هل أنت متأكد من حذف مبادرة "${init.name}" وسجل حضورها؟ للاحتفاظ بالسجل يمكنك الأرشفة بدل الحذف.',
      confirmLabel: 'حذف نهائي',
    );
    if (confirmed == true) {
      data.deleteInitiative(init.id);
      if (_focusedInitiativeId == init.id && mounted) {
        setState(() => _focusedInitiativeId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final allInitiatives = data.getInitiatives(mosqueId: widget.mosque.id);
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    var filtered = allInitiatives;
    if (_statusFilter == 'active') {
      filtered = filtered.where((i) => i.isActive).toList();
    } else if (_statusFilter == 'archived') {
      filtered = filtered.where((i) => !i.isActive).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered
          .where(
            (i) =>
                i.name.toLowerCase().contains(q) ||
                (i.description?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _dismissEmptySearch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: 'المبادرات',
            count: allInitiatives.length,
            onBack: widget.onBack,
            bottomRow: Row(
              children: [
                if (_section == 0 && allInitiatives.length > 1) ...[
                  AdminHeaderIconPill(
                    key: const ValueKey('adminInitiativesSearchToggle'),
                    tooltip: 'بحث',
                    icon: Icons.search_rounded,
                    active: _searchOpen || _searchQuery.isNotEmpty,
                    onTap: _toggleSearch,
                  ),
                  const SizedBox(width: 8),
                  AdminHeaderIconPill(
                    key: const ValueKey('adminInitiativesFilterButton'),
                    tooltip: 'فرز حسب الحالة',
                    icon: Icons.tune_rounded,
                    active: _statusFilter != 'all',
                    showActiveDot: _statusFilter != 'all',
                    onTap: () => _showStatusFilterSheet(context),
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: AdminHeaderActionPill(
                    key: const ValueKey('adminAddInitiativeButton'),
                    label: 'إضافة مبادرة',
                    icon: Icons.add_rounded,
                    filled: true,
                    onTap: () async {
                      final created = await AdminInitiativeFormDialog.show(
                        context: context,
                        mosque: widget.mosque,
                        sheikhs: widget.sheikhs,
                        halaqat: widget.halaqat,
                        allStudents: widget.allStudents,
                      );
                      if (created != null && mounted) {
                        setState(() => _focusedInitiativeId = created.id);
                      }
                    },
                  ),
                ),
              ],
            ),
            extraBelow: (_section == 0 && allInitiatives.length > 1)
                ? AnimatedCrossFade(
                    duration: const Duration(milliseconds: 200),
                    crossFadeState: _searchOpen
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox.shrink(),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: TextField(
                        controller: _searchCtrl,
                        focusNode: _searchFocus,
                        style: AppTypography.font(
                          fontSize: 13.5,
                          color: textPrimary,
                        ),
                        decoration: adminInputDecoration(
                          context,
                          label: 'بحث باسم المبادرة...',
                          prefixIcon: Icons.search_rounded,
                        ),
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                      ),
                    ),
                  )
                : null,
          ),

          // شريط تبديل زجاجي بين إدارة المبادرات ورصد الحضور
          if (allInitiatives.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.34 : 0.24),
                  ),
                ),
                child: Row(
                  children: [
                    _SegmentButton(
                      label: 'إدارة المبادرات',
                      selected: _section == 0,
                      onTap: () => setState(() => _section = 0),
                    ),
                    const SizedBox(width: 4),
                    _SegmentButton(
                      label: 'رصد الحضور والترتيب',
                      selected: _section == 1,
                      onTap: () => setState(() => _section = 1),
                    ),
                  ],
                ),
              ),
            ),

          if (_section == 1 && allInitiatives.isNotEmpty)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: widget.bottomPadding),
                child: InitiativeAttendanceBoard(
                  initiatives: allInitiatives,
                  halaqat: widget.halaqat,
                  initialInitiativeId: _focusedInitiativeId,
                  recorderLabel: 'إدارة ${widget.mosque.name}',
                  isDark: isDark,
                ),
              ),
            )
          else
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => data.syncWithSupabase(),
                child: filtered.isEmpty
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
                              allInitiatives.isEmpty
                                  ? 'لا توجد مبادرات مسجلة بعد'
                                  : 'لا توجد مبادرات مطابقة للتصفية الحالية',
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
                          2,
                          16,
                          widget.bottomPadding + 20,
                        ),
                        maxColumns: 2,
                        twoColAt: 720,
                        maxContentWidth: 1160,
                        horizontalGap: 12,
                        verticalGap: 10,
                        itemCount: filtered.length,
                        itemBuilder: (ctx, idx) {
                          final init = filtered[idx];
                          final includedCount =
                              data.getStudentsForInitiative(init).length;
                          final timing = InitiativeSchedule.formatTiming(init);
                          final period = InitiativeSchedule.formatPeriod(init);
                          final statusColor = init.isActive
                              ? AppColors.emeraldSuccess
                              : Colors.blueGrey;

                          return AdminCalmCard(
                            padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        init.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          height: 1.25,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(
                                          alpha: isDark ? 0.20 : 0.12,
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: statusColor.withValues(
                                            alpha: isDark ? 0.42 : 0.28,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        init.isActive ? 'نشطة' : 'مؤرشفة',
                                        style: AppTypography.font(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (init.description != null &&
                                    init.description!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    init.description!.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 12.2,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 7),
                                Text(
                                  '$timing • ${init.formattedDays}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 12.4,
                                    fontWeight: FontWeight.w700,
                                    color: textPrimary.withValues(alpha: 0.85),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  period,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _InitiativeTag(
                                      icon: Icons.groups_outlined,
                                      label: '$includedCount مشمول',
                                      accent: primary,
                                      isDark: isDark,
                                    ),
                                    _InitiativeTag(
                                      icon: Icons.star_outline_rounded,
                                      label: init.enableAttendancePoints
                                          ? '+${init.presentPoints} نقطة للحضور'
                                          : 'بدون نقاط',
                                      accent: init.enableAttendancePoints
                                          ? AppColors.goldDark
                                          : Colors.blueGrey,
                                      isDark: isDark,
                                    ),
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
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        setState(() {
                                          _focusedInitiativeId = init.id;
                                          _section = 1;
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        height: 34,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                        ),
                                        decoration: BoxDecoration(
                                          color: primary.withValues(
                                            alpha: isDark ? 0.18 : 0.11,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: primary.withValues(
                                              alpha: isDark ? 0.42 : 0.28,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.how_to_reg_rounded,
                                              size: 15,
                                              color: primary,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'رصد الحضور',
                                              style: AppTypography.font(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    AdminCardIconAction(
                                      icon: Icons.edit_outlined,
                                      tooltip: 'تعديل المبادرة',
                                      color: AppColors.goldDark,
                                      onPressed: () =>
                                          AdminInitiativeFormDialog.show(
                                        context: context,
                                        mosque: widget.mosque,
                                        initiative: init,
                                        sheikhs: widget.sheikhs,
                                        halaqat: widget.halaqat,
                                        allStudents: widget.allStudents,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    AdminCardIconAction(
                                      icon: init.isActive
                                          ? Icons.archive_outlined
                                          : Icons.unarchive_outlined,
                                      tooltip: init.isActive
                                          ? 'إنهاء / أرشفة'
                                          : 'إعادة تفعيل',
                                      color: init.isActive
                                          ? Colors.blueGrey
                                          : AppColors.emeraldSuccess,
                                      onPressed: () =>
                                          data.toggleInitiativeActive(
                                        init.id,
                                        !init.isActive,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    AdminCardIconAction(
                                      icon: Icons.delete_outline_rounded,
                                      tooltip: 'حذف المبادرة',
                                      color: Colors.redAccent,
                                      onPressed: () =>
                                          _confirmDelete(context, data, init),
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
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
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
          borderRadius: BorderRadius.circular(11),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              color: selected
                  ? MihrabGlass.cardFill(context, highlighted: true)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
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
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 12.6,
                fontWeight: FontWeight.w800,
                color: selected
                    ? (isDark ? Colors.white : primary)
                    : textPrimary.withValues(alpha: 0.72),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InitiativeTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final bool isDark;

  const _InitiativeTag({
    required this.icon,
    required this.label,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.085),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 0.85,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.88)
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
