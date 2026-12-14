import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../services/data_service.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import 'models/cashier_ledger_report.dart';
import 'services/cashier_ledger_export.dart';
import 'services/reward_price_store.dart';

/// السجل الكامل لصرف الجوائز — الكشف الرسمي لمحاسبة الصراف مع إدارة الجامع بالستايل الزجاجي الجديد.
class CashierFullLedgerScreen extends StatefulWidget {
  final Map<String, String> mosqueOptions;
  final String? initialMosqueId;
  final String cashierLabel;

  const CashierFullLedgerScreen({
    super.key,
    required this.mosqueOptions,
    required this.cashierLabel,
    this.initialMosqueId,
  });

  @override
  State<CashierFullLedgerScreen> createState() =>
      _CashierFullLedgerScreenState();
}

class _CashierFullLedgerScreenState extends State<CashierFullLedgerScreen> {
  static const String _allMosques = 'all';

  late String _mosqueFilter;
  String _halaqaFilter = 'all';
  LedgerPeriod _period = LedgerPeriod.thisMonth();
  String _periodKey = 'month';
  bool _includePending = true;
  bool _showDetails = true;

  Map<String, double> _prices = {};
  String _currency = RewardPriceStore.defaultCurrency;
  bool _loadingPrices = true;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialMosqueId;
    _mosqueFilter = (initial != null && widget.mosqueOptions.containsKey(initial))
        ? initial
        : (widget.mosqueOptions.length == 1
            ? widget.mosqueOptions.keys.first
            : _allMosques);
    _loadPricing();
  }

  Future<void> _loadPricing() async {
    setState(() => _loadingPrices = true);
    final currency = await RewardPriceStore.loadCurrency();
    final ids = _mosqueFilter == _allMosques
        ? widget.mosqueOptions.keys.toList()
        : [_mosqueFilter];
    final merged = <String, double>{};
    for (final id in ids) {
      merged.addAll(await RewardPriceStore.loadPrices(id));
    }
    if (!mounted) return;
    setState(() {
      _prices = merged;
      _currency = currency;
      _loadingPrices = false;
    });
  }

  CashierLedgerReport _buildReport(DataService ds) {
    final authorizedIds = widget.mosqueOptions.keys.toSet();
    final scopedIds =
        _mosqueFilter == _allMosques ? authorizedIds : {_mosqueFilter};

    final redemptions = ds
        .getRedemptions()
        .where((r) => scopedIds.contains(r.mosqueId))
        .toList();
    final rewards =
        ds.getRewards().where((r) => scopedIds.contains(r.mosqueId)).toList();
    final students =
        ds.getStudents().where((s) => scopedIds.contains(s.mosqueId)).toList();
    final halaqat =
        ds.getHalaqat().where((h) => scopedIds.contains(h.mosqueId)).toList();

    return CashierLedgerReport.build(
      redemptions: redemptions,
      rewards: rewards,
      students: students,
      halaqat: halaqat,
      mosqueLabel: _mosqueFilter == _allMosques
          ? 'كل الجوامع المعتمدة (${widget.mosqueOptions.length})'
          : (widget.mosqueOptions[_mosqueFilter] ?? 'الجامع'),
      period: _period,
      cashierLabel: widget.cashierLabel,
      mosqueId: _mosqueFilter == _allMosques ? null : _mosqueFilter,
      halaqaId: _halaqaFilter == 'all' ? null : _halaqaFilter,
      unitPrices: _prices,
      currency: _currency,
      includePending: _includePending,
    );
  }

  List<Halaqa> _halaqaScope(DataService ds) {
    final ids = _mosqueFilter == _allMosques
        ? widget.mosqueOptions.keys.toSet()
        : {_mosqueFilter};
    return ds.getHalaqat().where((h) => ids.contains(h.mosqueId)).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  void _setPeriod(String key) {
    setState(() {
      _periodKey = key;
      switch (key) {
        case 'today':
          _period = LedgerPeriod.today();
          break;
        case 'week':
          _period = LedgerPeriod.thisWeek();
          break;
        case 'month':
          _period = LedgerPeriod.thisMonth();
          break;
        case 'last_month':
          _period = LedgerPeriod.lastMonth();
          break;
        default:
          _period = const LedgerPeriod.all();
      }
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initial = (_period.from != null && _period.to != null)
        ? DateTimeRange(start: _period.from!, end: _period.to!)
        : DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          );

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: initial,
      helpText: 'اختر فترة الكشف',
      saveText: 'اعتماد',
      builder: (ctx, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null) return;
    setState(() {
      _periodKey = 'custom';
      _period = LedgerPeriod.custom(picked.start, picked.end);
    });
  }

  void _showToast(String message, {Color? color}) {
    if (!mounted) return;
    final primary = Theme.of(context).colorScheme.primary;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: AppTypography.font(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: color ?? primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _shareStatement(CashierLedgerReport report) async {
    await CashierLedgerExport.shareText(
      report.toPlainText(includeDetails: _showDetails),
    );
  }

  Future<void> _copyStatement(CashierLedgerReport report) async {
    await CashierLedgerExport.copyToClipboard(
      report.toPlainText(includeDetails: _showDetails),
    );
    _showToast('تم نسخ الكشف الكامل إلى الحافظة');
  }

  Future<void> _exportCsv(CashierLedgerReport report) async {
    final path = await CashierLedgerExport.shareCsv(
      csv: report.toCsv(),
      fileNamePrefix: report.fileNamePrefix(),
    );
    if (path == null) {
      _showToast('تعذّر حفظ الملف على هذا الجهاز', color: Colors.redAccent);
      return;
    }
    _showToast('تم حفظ نسخة Excel في: $path');
  }

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);
    final report = _buildReport(ds);

    return Scaffold(
      bottomNavigationBar: _buildActionBar(context, report, isDark, primary),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ترويسة التدرّج المدمج
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AdminHeaderIconPill(
                          tooltip: 'رجوع',
                          icon: Icons.arrow_back_rounded,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'السجل الكامل للجوائز',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AdminHeaderIconPill(
                          tooltip: 'تحديث البيانات',
                          icon: Icons.refresh_rounded,
                          onTap: () => ds.syncWithSupabase(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${report.mosqueLabel} • ${report.period.label} • ${report.cashierLabel}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12.2,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ds.syncWithSupabase(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildFilters(
                          context,
                          ds,
                          isDark,
                          primary,
                          textPrimary,
                          textSecondary,
                        ),
                        const SizedBox(height: 12),
                        _buildSummary(
                          context,
                          report,
                          isDark,
                          primary,
                          textPrimary,
                          textSecondary,
                        ),
                        const SizedBox(height: 12),
                        _buildPricingSection(
                          context,
                          report,
                          isDark,
                          primary,
                          textPrimary,
                          textSecondary,
                        ),
                        const SizedBox(height: 12),
                        _buildBreakdown(
                          context: context,
                          isDark: isDark,
                          primary: primary,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          dividerColor: dividerColor,
                          title: 'التفصيل حسب الجائزة',
                          subtitle: 'أساس محاسبة الصراف بالمال',
                          icon: Icons.card_giftcard_outlined,
                          groups: report.byReward,
                          report: report,
                          unitLabel: 'قطعة',
                          showMoney: true,
                        ),
                        const SizedBox(height: 12),
                        _buildBreakdown(
                          context: context,
                          isDark: isDark,
                          primary: primary,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          dividerColor: dividerColor,
                          title: 'التفصيل حسب الحلقة',
                          subtitle: 'من أي حلقة انسحبت النقاط',
                          icon: Icons.groups_2_outlined,
                          groups: report.byHalaqa,
                          report: report,
                          unitLabel: 'جائزة',
                        ),
                        const SizedBox(height: 12),
                        _buildBreakdown(
                          context: context,
                          isDark: isDark,
                          primary: primary,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          dividerColor: dividerColor,
                          title: 'التفصيل حسب الطالب',
                          subtitle: 'الطلاب المستفيدون خلال الفترة',
                          icon: Icons.person_outline_rounded,
                          groups: report.byStudent,
                          report: report,
                          unitLabel: 'جائزة',
                          collapsible: true,
                        ),
                        const SizedBox(height: 12),
                        _buildBreakdown(
                          context: context,
                          isDark: isDark,
                          primary: primary,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          dividerColor: dividerColor,
                          title: 'التفصيل حسب اليوم',
                          subtitle: 'حركة الصرف يوماً بيوم',
                          icon: Icons.calendar_month_outlined,
                          groups: report.byDay,
                          report: report,
                          unitLabel: 'جائزة',
                          collapsible: true,
                        ),
                        const SizedBox(height: 16),
                        _buildDetailedList(
                          context,
                          report,
                          isDark,
                          primary,
                          textPrimary,
                          textSecondary,
                          dividerColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(
    BuildContext context,
    DataService ds,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
  ) {
    final halaqaItems = _halaqaScope(ds);
    final effectiveHalaqa =
        halaqaItems.any((h) => h.id == _halaqaFilter) ? _halaqaFilter : 'all';

    return AdminCalmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 17, color: primary),
              const SizedBox(width: 7),
              Text(
                'نطاق الكشف',
                style: AppTypography.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 520;
              final mosqueField = DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _mosqueFilter,
                style: AppTypography.font(fontSize: 13.4, color: textPrimary),
                decoration: adminInputDecoration(
                  context,
                  label: 'الجامع',
                  prefixIcon: Icons.mosque_outlined,
                ),
                items: [
                  if (widget.mosqueOptions.length > 1)
                    DropdownMenuItem(
                      value: _allMosques,
                      child: Text(
                        'كل الجوامع المعتمدة',
                        style: AppTypography.font(
                          fontSize: 13.2,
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
                          fontSize: 13.2,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) {
                  setState(() {
                    _mosqueFilter = val ?? _allMosques;
                    _halaqaFilter = 'all';
                  });
                  _loadPricing();
                },
              );

              final halaqaField = DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: effectiveHalaqa,
                style: AppTypography.font(fontSize: 13.4, color: textPrimary),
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
                        fontSize: 13.2,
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
                          fontSize: 13.2,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
                onChanged: (val) =>
                    setState(() => _halaqaFilter = val ?? 'all'),
              );

              if (isNarrow) {
                return Column(
                  children: [
                    mosqueField,
                    const SizedBox(height: 10),
                    halaqaField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: mosqueField),
                  const SizedBox(width: 10),
                  Expanded(child: halaqaField),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'الفترة',
            style: AppTypography.font(
              fontSize: 12.2,
              fontWeight: FontWeight.w800,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _periodChip(context, 'اليوم', 'today'),
              _periodChip(context, 'هذا الأسبوع', 'week'),
              _periodChip(context, 'هذا الشهر', 'month'),
              _periodChip(context, 'الشهر الماضي', 'last_month'),
              _periodChip(context, 'كل الفترات', 'all'),
              ActionChip(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                avatar: Icon(
                  Icons.edit_calendar_outlined,
                  size: 14,
                  color: primary,
                ),
                label: Text(
                  _periodKey == 'custom' ? _period.label : 'فترة مخصصة',
                  style: AppTypography.font(
                    fontSize: 11.8,
                    fontWeight: _periodKey == 'custom'
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: _periodKey == 'custom'
                        ? (isDark ? Colors.white : primary)
                        : textSecondary,
                  ),
                ),
                backgroundColor: MihrabGlass.cardFill(
                  context,
                  highlighted: _periodKey == 'custom',
                ),
                side: BorderSide(
                  color: _periodKey == 'custom'
                      ? MihrabGlass.glowingBorder(context, highlighted: true)
                      : primary.withValues(alpha: isDark ? 0.24 : 0.16),
                ),
                onPressed: _pickCustomRange,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _cleanSwitchRow(
            title: 'تضمين القسائم المعلّقة (غير المسلّمة)',
            value: _includePending,
            isDark: isDark,
            primary: primary,
            textPrimary: textPrimary,
            onChanged: (val) => setState(() => _includePending = val),
          ),
          const SizedBox(height: 4),
          _cleanSwitchRow(
            title: 'إظهار تفصيل كل عملية في الكشف المُصدَّر',
            value: _showDetails,
            isDark: isDark,
            primary: primary,
            textPrimary: textPrimary,
            onChanged: (val) => setState(() => _showDetails = val),
          ),
        ],
      ),
    );
  }

  Widget _cleanSwitchRow({
    required String title,
    required bool value,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTypography.font(
              fontSize: 12.6,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: Colors.white,
          activeTrackColor: primary,
          inactiveThumbColor: isDark ? Colors.white70 : Colors.white,
          inactiveTrackColor: isDark
              ? Colors.white.withValues(alpha: 0.20)
              : Colors.black.withValues(alpha: 0.18),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _periodChip(BuildContext context, String label, String key) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final selected = _periodKey == key;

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
      onSelected: (_) => _setPeriod(key),
    );
  }

  Widget _buildSummary(
    BuildContext context,
    CashierLedgerReport report,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
  ) {
    final okAccent =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final goldAccent =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final warnAccent =
        isDark ? const Color(0xFFD9985A) : const Color(0xFFB46924);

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
                  'خلاصة المحاسبة (${report.period.label})',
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
          LayoutBuilder(
            builder: (context, constraints) {
              final tiles = <Widget>[
                _statTile(
                  value: CashierLedgerReport.fmtInt(report.dispensedCount),
                  label: 'جائزة مسلّمة',
                  color: okAccent,
                  textSecondary: textSecondary,
                ),
                _statTile(
                  value: CashierLedgerReport.fmtInt(report.dispensedPoints),
                  label: 'نقطة انسحبت',
                  color: goldAccent,
                  textSecondary: textSecondary,
                ),
                _statTile(
                  value: CashierLedgerReport.fmtInt(report.beneficiaries),
                  label: 'طالب مستفيد',
                  color: primary,
                  textSecondary: textSecondary,
                ),
                if (report.hasPricing)
                  _statTile(
                    value: CashierLedgerReport.fmtMoney(report.dispensedMoney),
                    label: 'المستحق (${report.currency})',
                    color: okAccent,
                    textSecondary: textSecondary,
                  ),
                if (report.pendingCount > 0)
                  _statTile(
                    value: CashierLedgerReport.fmtInt(report.pendingCount),
                    label:
                        'قيد الانتظار (${CashierLedgerReport.fmtInt(report.pendingPoints)} ن)',
                    color: warnAccent,
                    textSecondary: textSecondary,
                  ),
              ];
              final columns = constraints.maxWidth < 420 ? 2 : 3;
              return Wrap(
                spacing: 8,
                runSpacing: 12,
                children: tiles
                    .map(
                      (t) => SizedBox(
                        width:
                            (constraints.maxWidth - (columns - 1) * 8) / columns,
                        child: t,
                      ),
                    )
                    .toList(),
              );
            },
          ),
          if (!report.hasPricing && report.dispensedCount > 0) ...[
            const SizedBox(height: 10),
            Text(
              'أدخل تسعيرة الجوائز بالأسفل ليُحسب المبلغ المستحق بالمال.',
              style: AppTypography.font(fontSize: 11.4, color: textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statTile({
    required String value,
    required String label,
    required Color color,
    required Color textSecondary,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: AppTypography.font(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.font(fontSize: 10.8, color: textSecondary),
        ),
      ],
    );
  }

  Widget _buildPricingSection(
    BuildContext context,
    CashierLedgerReport report,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
  ) {
    if (_loadingPrices) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (report.byReward.isEmpty) return const SizedBox.shrink();

    final pricedCount = report.byReward.where((g) => g.hasPrice).length;

    return AdminCalmCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: pricedCount == 0,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: Icon(Icons.price_change_outlined, color: primary, size: 20),
          title: Text(
            'تسعيرة الجوائز بالمال',
            style: AppTypography.font(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          subtitle: Text(
            pricedCount == 0
                ? 'أدخل ثمن القطعة ليُحسب المبلغ المستحق'
                : 'مُسعَّرة $pricedCount من ${report.byReward.length} جائزة',
            style: AppTypography.font(fontSize: 11.4, color: textSecondary),
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'الأسعار تُحفظ محلياً على جهازك لكل جامع.',
                    style: AppTypography.font(
                      fontSize: 11,
                      color: textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: TextFormField(
                    initialValue: _currency,
                    textAlign: TextAlign.center,
                    style:
                        AppTypography.font(fontSize: 12.6, color: textPrimary),
                    decoration: adminInputDecoration(context, label: 'العملة')
                        .copyWith(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (val) {
                      _currency = val.trim().isEmpty
                          ? RewardPriceStore.defaultCurrency
                          : val.trim();
                      RewardPriceStore.saveCurrency(_currency);
                    },
                    onFieldSubmitted: (_) => setState(() {}),
                    onTapOutside: (_) {
                      FocusScope.of(context).unfocus();
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...report.byReward.map(
              (g) => _priceRow(context, g, report, textPrimary, textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priceRow(
    BuildContext context,
    LedgerGroup group,
    CashierLedgerReport report,
    Color textPrimary,
    Color textSecondary,
  ) {
    final current = _prices[group.key];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                Text(
                  '${CashierLedgerReport.fmtInt(group.count)} قطعة'
                  '${group.hasPrice ? ' = ${report.moneyText(group.money)}' : ''}',
                  style: AppTypography.font(
                    fontSize: 11,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: TextFormField(
              key: ValueKey('price_${group.key}'),
              initialValue:
                  current != null ? CashierLedgerReport.fmtMoney(current) : '',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: AppTypography.font(fontSize: 13, color: textPrimary),
              decoration: adminInputDecoration(
                context,
                label: 'ثمن القطعة',
              ).copyWith(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              ),
              onChanged: (val) {
                final parsed = double.tryParse(val.trim().replaceAll(',', ''));
                if (parsed == null || parsed <= 0) {
                  _prices.remove(group.key);
                } else {
                  _prices[group.key] = parsed;
                }
              },
              onFieldSubmitted: (_) => _persistPrices(),
              onTapOutside: (_) {
                FocusScope.of(context).unfocus();
                _persistPrices();
              },
            ),
          ),
        ],
      ),
    );
  }

  void _persistPrices() {
    final ds = context.read<DataService>();
    final rewardMosque = <String, String>{};
    for (final r in ds.getRewards()) {
      rewardMosque[r.id] = r.mosqueId;
      rewardMosque.putIfAbsent(r.title, () => r.mosqueId);
    }
    final targets = _mosqueFilter == _allMosques
        ? widget.mosqueOptions.keys.toList()
        : [_mosqueFilter];

    for (final mosqueId in targets) {
      final forMosque = <String, double>{
        for (final e in _prices.entries)
          if (targets.length == 1 || rewardMosque[e.key] == mosqueId)
            e.key: e.value,
      };
      RewardPriceStore.savePrices(mosqueId, forMosque);
    }
    setState(() {});
  }

  Widget _buildBreakdown({
    required BuildContext context,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
    required Color dividerColor,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<LedgerGroup> groups,
    required CashierLedgerReport report,
    required String unitLabel,
    bool showMoney = false,
    bool collapsible = false,
  }) {
    if (groups.isEmpty) return const SizedBox.shrink();

    final okAccent =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final goldAccent =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final warnAccent =
        isDark ? const Color(0xFFD9985A) : const Color(0xFFB46924);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...groups.map(
          (g) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(icon, size: 14, color: textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.label,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 12.6,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      if (g.subtitle != null && g.subtitle!.isNotEmpty)
                        Text(
                          g.subtitle!,
                          style: AppTypography.font(
                            fontSize: 10.6,
                            color: textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  '${CashierLedgerReport.fmtInt(g.count)} $unitLabel',
                  style: AppTypography.font(
                    fontSize: 11.4,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${CashierLedgerReport.fmtInt(g.points)} ن',
                  style: AppTypography.font(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.2,
                    color: goldAccent,
                  ),
                ),
                if (showMoney && g.hasPrice) ...[
                  const SizedBox(width: 8),
                  Text(
                    report.moneyText(g.money),
                    style: AppTypography.font(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.2,
                      color: okAccent,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (showMoney && report.hasPricing) ...[
          const SizedBox(height: 8),
          Divider(height: 1, thickness: 0.75, color: dividerColor),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'الإجمالي المستحق بالمال',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Text(
                report.moneyText(report.dispensedMoney),
                style: AppTypography.font(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: okAccent,
                ),
              ),
            ],
          ),
          if (report.unpricedRewards.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'لم تُسعَّر بعد: ${report.unpricedRewards.map((g) => g.label).join('، ')}',
                style: AppTypography.font(fontSize: 11, color: warnAccent),
              ),
            ),
        ],
      ],
    );

    if (collapsible) {
      return AdminCalmCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            leading: Icon(icon, size: 19, color: primary),
            title: Text(
              title,
              style: AppTypography.font(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            subtitle: Text(
              subtitle,
              style: AppTypography.font(fontSize: 11.4, color: textSecondary),
            ),
            children: [content],
          ),
        ),
      );
    }

    return AdminCalmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.font(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTypography.font(
                        fontSize: 11.4,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          content,
        ],
      ),
    );
  }

  Widget _buildDetailedList(
    BuildContext context,
    CashierLedgerReport report,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
    Color dividerColor,
  ) {
    if (report.entries.isEmpty) {
      return AdminCalmCard(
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
              'لا توجد عمليات ضمن هذا النطاق',
              style: AppTypography.font(fontSize: 13.8, color: textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.list_alt_rounded, size: 19, color: primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'تفصيل العمليات (${CashierLedgerReport.fmtInt(report.entries.length)})',
                style: AppTypography.font(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: report.entries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) => _entryRow(
            report,
            report.entries[index],
            isDark,
            textPrimary,
            textSecondary,
            dividerColor,
          ),
        ),
      ],
    );
  }

  Widget _entryRow(
    CashierLedgerReport report,
    LedgerEntry entry,
    bool isDark,
    Color textPrimary,
    Color textSecondary,
    Color dividerColor,
  ) {
    final r = entry.redemption;
    final okAccent =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final goldAccent =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final statusColor = entry.isDispensed ? okAccent : goldAccent;

    return AdminCalmCard(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.studentName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      '${entry.studentCode} • ${entry.halaqaName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 11.2,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: statusColor.withValues(alpha: isDark ? 0.40 : 0.26),
                  ),
                ),
                child: Text(
                  entry.isDispensed ? 'تم التسليم' : 'قيد الانتظار',
                  style: AppTypography.font(
                    fontSize: 10.6,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(height: 1, thickness: 0.7, color: dividerColor),
          const SizedBox(height: 7),
          Row(
            children: [
              Icon(Icons.card_giftcard_outlined, size: 14, color: textSecondary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  r.rewardTitle,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              Text(
                '${CashierLedgerReport.fmtInt(r.pointsSpent)} نقطة',
                style: AppTypography.font(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.2,
                  color: goldAccent,
                ),
              ),
              if (entry.isDispensed && entry.unitPrice != null) ...[
                const SizedBox(width: 8),
                Text(
                  report.moneyText(entry.unitPrice!),
                  style: AppTypography.font(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.2,
                    color: okAccent,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${CashierLedgerReport.dateTimeFmt.format(entry.date)} • '
            '${r.mosqueName} • القسيمة: ${r.redemptionCode}'
            '${r.cashierName != null ? ' • الصراف: ${r.cashierName}' : ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.font(
              fontSize: 10.8,
              color: textSecondary.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar(
    BuildContext context,
    CashierLedgerReport report,
    bool isDark,
    Color primary,
  ) {
    final enabled = report.entries.isNotEmpty;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context),
          border: Border(
            top: BorderSide(
              color: primary.withValues(alpha: isDark ? 0.24 : 0.16),
            ),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      isDark ? Colors.white12 : Colors.black12,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.ios_share_rounded, size: 17),
                label: Text(
                  'مشاركة الكشف',
                  style: AppTypography.font(
                    fontSize: 13.4,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                onPressed: enabled ? () => _shareStatement(report) : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: MihrabGlass.cardFill(
                    context,
                    highlighted: enabled,
                  ),
                  foregroundColor: primary,
                  side: BorderSide(
                    color: enabled
                        ? MihrabGlass.glowingBorder(context, highlighted: true)
                        : primary.withValues(alpha: 0.2),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: Icon(Icons.table_view_outlined, size: 17, color: primary),
                label: Text(
                  'Excel',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : primary,
                  ),
                ),
                onPressed: enabled ? () => _exportCsv(report) : null,
              ),
            ),
            const SizedBox(width: 8),
            AdminHeaderIconPill(
              tooltip: 'نسخ الكشف',
              icon: Icons.copy_rounded,
              onTap: enabled ? () => _copyStatement(report) : () {},
            ),
          ],
        ),
      ),
    );
  }
}
