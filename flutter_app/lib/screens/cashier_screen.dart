import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/models.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../services/data_service.dart';
import '../widgets/qr_dialogs.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'cashier/cashier_records_screen.dart';
import 'cashier/dialogs/cashier_dispense_dialog.dart';

class CashierScreen extends StatefulWidget {
  final double bottomPadding;

  const CashierScreen({super.key, this.bottomPadding = 20});

  @override
  State<CashierScreen> createState() => CashierScreenState();
}

class CashierScreenState extends State<CashierScreen> {
  final TextEditingController _voucherController = TextEditingController();
  String? _manualSelectedMosqueId;

  @override
  void dispose() {
    _voucherController.dispose();
    super.dispose();
  }

  /// Expose scanning for external use (AppBar QR button).
  void openScanner() {
    final ds = context.read<DataService>();
    final cashierSessions = ds.savedSessions
        .where((s) => s.role == 'cashier' || s.role == 'mosque_admin')
        .toList();
    if (cashierSessions.isNotEmpty) {
      _handleVoucherScan(ds);
    } else {
      _handleUnlockScan(ds);
    }
  }

  void _handleUnlockScan(DataService ds) {
    showDialog(
      context: context,
      builder: (ctx) => UniversalQrScannerDialog(
        title: 'فتح بوابة الصراف المعتمد',
        hintText: 'امسح كود الاعتماد الممنوح لك من مدير المسجد (CSH-)',
        onCodeScanned: (code) async {
          Navigator.pop(ctx);
          final clean = code.trim().toUpperCase();

          if (clean.startsWith('STD-')) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'عذراً، هذا كود طالب. هذه البوابة مخصصة للصراف المعتمد فقط.',
                ),
                backgroundColor: Colors.redAccent,
              ),
            );
            return;
          }

          final session = await ds.verifyCode(clean);
          if (session != null &&
              (session.role == 'cashier' || session.role == 'mosque_admin')) {
            if (mounted) setState(() {});
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('كود الاعتماد غير صحيح أو غير مصرح له بالصرف'),
                  backgroundColor: Colors.redAccent,
                ),
              );
            }
          }
        },
      ),
    );
  }

  void _handleVoucherScan(DataService ds) {
    showDialog(
      context: context,
      builder: (ctx) => UniversalQrScannerDialog(
        title: 'مسح باركود جائزة الطالب',
        hintText: 'وجّه الكاميرا نحو باركود الطالب (STD-) أو القسيمة (VCH-)',
        onCodeScanned: (code) {
          Navigator.pop(ctx);
          _voucherController.text = code;
          _verifyAndDispense(ds, code);
        },
      ),
    );
  }

  void _verifyAndDispense(DataService ds, String code) {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'يرجى إدخال أو مسح رمز الكود أولاً',
            style: AppTypography.buttonText(),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // 1. Direct Student Sale Flow (STD-XXXX أو آخر 4 أرقام)
    final student = ds.getStudents().where((s) {
      final codeMatch = s.code.toUpperCase() == clean;
      final numericMatch =
          clean.length >= 4 && s.code.toUpperCase().endsWith(clean);
      return codeMatch || numericMatch;
    }).firstOrNull;

    if (student != null) {
      final cashierSessions = ds.savedSessions
          .where((s) => s.role == 'cashier' || s.role == 'mosque_admin')
          .toList();
      final targetSession = cashierSessions
          .where((s) => s.mosqueId == student.mosqueId)
          .firstOrNull;

      if (targetSession != null &&
          targetSession.mosqueId != _manualSelectedMosqueId) {
        setState(() => _manualSelectedMosqueId = targetSession.mosqueId);
        ds.switchSession(targetSession);
      }

      _showStudentSaleMenu(ds, student);
      return;
    }

    // 2. Existing Voucher Flow (VCH-XXXX)
    final redemptions = ds.getRedemptions();
    final item = redemptions
        .where((r) => r.redemptionCode.toUpperCase() == clean)
        .firstOrNull;

    if (item == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('رمز القسيمة غير موجود أو غير صالح'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final originalReward =
        ds.getRewards().where((r) => r.id == item.rewardId).firstOrNull;
    if (originalReward != null && !originalReward.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'عذراً، هذه الجائزة موقوفة حالياً من قبل الإدارة ولا يمكن تسليمها.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (item.status == 'dispensed') {
      CashierDispenseDialog.showAlreadyDispensed(context, item);
      return;
    }

    CashierDispenseDialog.showConfirmDispense(
      context: context,
      ds: ds,
      item: item,
      voucherCode: clean,
      onSuccess: () => _voucherController.clear(),
    );
  }

  /// السجلات والكشوف والفلاتر كلها في شاشة داخلية: الشاشة الأولى للصرف فقط.
  void _openRecords(String? activeMosqueId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CashierRecordsScreen(initialMosqueId: activeMosqueId),
      ),
    );
  }

  void _showStudentSaleMenu(DataService ds, Student student) {
    final rewards = ds
        .getRewards(mosqueId: student.mosqueId)
        .where((r) => r.isActive)
        .toList();

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
        final goldAccent =
            isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
        final okColor =
            isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
        final lowColor =
            isDark ? const Color(0xFFD97E7E) : const Color(0xFFB54E4E);
        final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);

        return MihrabGlassSheetContainer(
          title: student.fullName,
          icon: Icons.person_outline_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: goldAccent.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: goldAccent.withValues(alpha: isDark ? 0.36 : 0.24),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.stars_rounded, size: 17, color: goldAccent),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'رصيد الطالب: ${student.totalPoints} نقطة',
                        style: AppTypography.font(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: goldAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'الجوائز المتاحة لهذا الطالب:',
                style: AppTypography.font(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (rewards.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'لا توجد جوائز مفعلة في مسجد الطالب حالياً',
                    textAlign: TextAlign.center,
                    style: AppTypography.font(
                      fontSize: 13.5,
                      color: textSecondary,
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rewards.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, thickness: 0.75, color: dividerColor),
                  itemBuilder: (_, i) {
                    final r = rewards[i];
                    final canAfford = student.totalPoints >= r.pointsCost;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 14.2,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${r.pointsCost} نقطة',
                                  style: AppTypography.font(
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w700,
                                    color: canAfford ? okColor : lowColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: canAfford
                                  ? MihrabGlass.cardFill(
                                      ctx,
                                      highlighted: true,
                                    )
                                  : Colors.transparent,
                              foregroundColor:
                                  canAfford ? primary : textSecondary,
                              disabledBackgroundColor:
                                  isDark ? Colors.white10 : Colors.black12,
                              disabledForegroundColor: textSecondary,
                              elevation: 0,
                              shadowColor: Colors.transparent,
                              side: BorderSide(
                                color: canAfford
                                    ? MihrabGlass.glowingBorder(
                                        ctx,
                                        highlighted: true,
                                      )
                                    : dividerColor,
                                width: canAfford ? 1.3 : 0.9,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 9,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: canAfford
                                ? () {
                                    Navigator.of(ctx).pop();
                                    CashierDispenseDialog.showConfirmDirectSale(
                                      context: context,
                                      ds: ds,
                                      student: student,
                                      reward: r,
                                      onSuccess: () =>
                                          _voucherController.clear(),
                                    );
                                  }
                                : null,
                            child: Text(
                              canAfford ? 'صرف وتسليم' : 'النقاط لا تكفي',
                              style: AppTypography.font(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w800,
                                color: canAfford
                                    ? (isDark ? Colors.white : primary)
                                    : textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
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
    final dividerColor = primary.withValues(alpha: isDark ? 0.18 : 0.12);

    final cashierSessions = ds.savedSessions
        .where((s) => s.role == 'cashier' || s.role == 'mosque_admin')
        .toList();
    final isAuthorized = cashierSessions.isNotEmpty;

    if (!isAuthorized) {
      return Material(
        color: theme.scaffoldBackgroundColor,
        child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: MihrabGlass.cardFill(context, tint: primary),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.48 : 0.34),
                      width: 1.2,
                    ),
                  ),
                  child: Icon(
                    Icons.point_of_sale_outlined,
                    size: 40,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'بوابة الصراف المعتمد فقط',
                  textAlign: TextAlign.center,
                  style: AppTypography.font(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'هذه الصفحة مخصصة لصراف المسجد لصرف الجوائز.\nامسح كود اعتماد الصراف الممنوح من إدارة المسجد للوصول.',
                  textAlign: TextAlign.center,
                  style: AppTypography.font(
                    fontSize: 13.5,
                    height: 1.55,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: () => _handleUnlockScan(ds),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                  label: Text(
                    'مسح كود اعتماد الصراف',
                    style: AppTypography.font(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 13,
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

    final ActiveSession activeCashierSession;
    if (_manualSelectedMosqueId != null &&
        cashierSessions.any((s) => s.mosqueId == _manualSelectedMosqueId)) {
      activeCashierSession = cashierSessions
          .firstWhere((s) => s.mosqueId == _manualSelectedMosqueId);
    } else if (ds.currentSession != null &&
        (ds.currentSession!.role == 'cashier' ||
            ds.currentSession!.role == 'mosque_admin')) {
      activeCashierSession = ds.currentSession!;
    } else {
      activeCashierSession = cashierSessions.first;
    }

    final now = DateTime.now();
    final thisMonthRedemptions = ds
        .getRedemptions(mosqueId: activeCashierSession.mosqueId)
        .where(
          (r) =>
              r.status == 'dispensed' &&
              r.dispensedAt != null &&
              r.dispensedAt!.year == now.year &&
              r.dispensedAt!.month == now.month,
        )
        .toList();
    final monthPoints =
        thisMonthRedemptions.fold<int>(0, (sum, r) => sum + r.pointsSpent);

    final mosqueSessions = <String, ActiveSession>{};
    for (final s in cashierSessions) {
      mosqueSessions.putIfAbsent(s.mosqueId ?? '', () => s);
    }

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ترويسة التدرّج المدمج (بلا AppBar مكرّر)
        Container(
          decoration: MihrabGlass.pageTopGradient(context),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1020),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'صراف الجوائز',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  AdminHeaderIconPill(
                    tooltip: 'تحديث البيانات',
                    icon: Icons.refresh_rounded,
                    onTap: () => ds.syncWithSupabase(),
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
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                widget.bottomPadding + 22,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final mosquesCard = _buildMosquesCard(
                    ds,
                    mosqueSessions.values.toList(),
                    activeCashierSession,
                    isDark,
                    primary,
                    textPrimary,
                    textSecondary,
                  );
                  final scanCard = _buildScanCard(
                    ds,
                    activeCashierSession,
                    isDark,
                    primary,
                    textPrimary,
                    textSecondary,
                    dividerColor,
                  );
                  final recordsTile = _buildRecordsTile(
                    isDark: isDark,
                    primary: primary,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                    activeMosqueId: activeCashierSession.mosqueId,
                    monthCount: thisMonthRedemptions.length,
                    monthPoints: monthPoints,
                  );

                  if (constraints.maxWidth >= 780) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1020),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: scanCard),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  mosquesCard,
                                  const SizedBox(height: 12),
                                  recordsTile,
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          mosquesCard,
                          const SizedBox(height: 12),
                          scanCard,
                          const SizedBox(height: 12),
                          recordsTile,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    ),
    );
  }

  /// «جامع واحد»، «جامعان»، «3 جوامع»، «11 جامعاً».
  static String mosqueCountLabel(int n) {
    if (n == 1) return 'جامع واحد';
    if (n == 2) return 'جامعان';
    if (n <= 10) return '$n جوامع';
    return '$n جامعاً';
  }

  /// 1) الجوامع المسجّلة عند الصراف، التبديل بينها، وإضافة جامع.
  Widget _buildMosquesCard(
    DataService ds,
    List<ActiveSession> mosques,
    ActiveSession active,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
  ) {
    final many = mosques.length > 1;
    return AdminCalmCard(
      padding: const EdgeInsets.all(15),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: primary),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.50 : 0.36),
                  ),
                ),
                child: Icon(Icons.mosque_outlined, color: primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مسجّل عندك: ${mosqueCountLabel(mosques.length)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      many
                          ? 'اضغط اسم الجامع الذي تصرف له الآن'
                          : (active.mosqueName ?? 'جامع'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12.2,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (many) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              children: [
                for (final s in mosques)
                  ChoiceChip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    label: Text(
                      s.mosqueName ?? 'جامع',
                      style: AppTypography.font(
                        fontSize: 12.4,
                        fontWeight: s.mosqueId == active.mosqueId
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: s.mosqueId == active.mosqueId
                            ? (isDark ? Colors.white : primary)
                            : textSecondary,
                      ),
                    ),
                    selected: s.mosqueId == active.mosqueId,
                    selectedColor:
                        MihrabGlass.cardFill(context, highlighted: true),
                    backgroundColor: MihrabGlass.cardFill(context),
                    showCheckmark: false,
                    side: BorderSide(
                      color: s.mosqueId == active.mosqueId
                          ? MihrabGlass.glowingBorder(
                              context,
                              highlighted: true,
                            )
                          : primary.withValues(alpha: isDark ? 0.24 : 0.16),
                      width: s.mosqueId == active.mosqueId ? 1.35 : 0.95,
                    ),
                    onSelected: (val) {
                      if (!val) return;
                      setState(() => _manualSelectedMosqueId = s.mosqueId);
                      ds.switchSession(s);
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdminHeaderActionPill(
              label: 'إضافة جامع',
              icon: Icons.add_business_outlined,
              filled: true,
              onTap: () => _handleUnlockScan(ds),
            ),
          ),
        ],
      ),
    );
  }

  /// 2) العمل اليومي كله: مسح باركود الطالب أو كتابة الكود.
  Widget _buildScanCard(
    DataService ds,
    ActiveSession active,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
    Color dividerColor,
  ) {
    return AdminCalmCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'صرف جائزة لطالب',
            style: AppTypography.font(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'الصرف الآن لطلاب: ${active.mosqueName ?? 'الجامع'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.font(
              fontSize: 12.5,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    MihrabGlass.cardFill(context, highlighted: true),
                foregroundColor: primary,
                elevation: 0,
                shadowColor: Colors.transparent,
                side: BorderSide(
                  color: MihrabGlass.glowingBorder(context, highlighted: true),
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              icon: Icon(Icons.qr_code_scanner_rounded,
                  size: 24, color: primary),
              label: Text(
                'مسح باركود الطالب',
                style: AppTypography.font(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : primary,
                ),
              ),
              onPressed: () => _handleVoucherScan(ds),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Divider(color: dividerColor)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'أو اكتب الكود',
                  style: AppTypography.font(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ),
              Expanded(child: Divider(color: dividerColor)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _voucherController,
                  textCapitalization: TextCapitalization.characters,
                  style: AppTypography.font(fontSize: 13.8, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'كود الطالب أو القسيمة',
                    hint: 'STD-XXXX أو VCH-XXXX',
                    prefixIcon: Icons.qr_code_2_rounded,
                  ),
                  onSubmitted: (val) => _verifyAndDispense(ds, val),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: () =>
                      _verifyAndDispense(ds, _voucherController.text),
                  child: Text(
                    'صرف',
                    style: AppTypography.font(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 3) مدخل السجلات والكشوف (الشاشة الداخلية).
  Widget _buildRecordsTile({
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
    required String? activeMosqueId,
    required int monthCount,
    required int monthPoints,
  }) {
    final goldAccent =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);

    return AdminCalmCard(
      onTap: () => _openRecords(activeMosqueId),
      padding: const EdgeInsets.all(15),
      borderRadius: 20,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(context, tint: goldAccent),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: goldAccent.withValues(alpha: isDark ? 0.50 : 0.36),
              ),
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              color: goldAccent,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'السجلات والكشوف',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  monthCount == 0
                      ? 'ما صرفته، والمستحق لك، وكشف الإدارة'
                      : 'هذا الشهر: $monthCount جائزة • $monthPoints نقطة',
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
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_left_rounded,
            size: 20,
            color: primary.withValues(alpha: isDark ? 0.72 : 0.62),
          ),
        ],
      ),
    );
  }
}
