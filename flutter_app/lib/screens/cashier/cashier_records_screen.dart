import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../services/data_service.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import 'cashier_full_ledger_screen.dart';
import 'widgets/cashier_history_section.dart';

/// السجلات والكشوف: الشاشة الداخلية للصراف بالستايل الزجاجي الجديد.
/// تعرض ملخص الشهر، كشف المحاسبة الكامل للإدارة، وسجل الصرف ببحثه وتصفيته.
class CashierRecordsScreen extends StatelessWidget {
  final String? initialMosqueId;

  const CashierRecordsScreen({super.key, this.initialMosqueId});

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final cashierSessions = ds.savedSessions
        .where((s) => s.role == 'cashier' || s.role == 'mosque_admin')
        .toList();

    if (cashierSessions.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminSectionHeader(
                title: 'السجلات والكشوف',
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    'لا يوجد اعتماد صراف على هذا الجهاز',
                    style: AppTypography.font(
                      fontSize: 14,
                      color: textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final ActiveSession active = cashierSessions.firstWhere(
      (s) => s.mosqueId == initialMosqueId,
      orElse: () => cashierSessions.first,
    );

    final now = DateTime.now();
    final thisMonth = ds
        .getRedemptions(mosqueId: active.mosqueId)
        .where(
          (r) =>
              r.status == 'dispensed' &&
              r.dispensedAt != null &&
              r.dispensedAt!.year == now.year &&
              r.dispensedAt!.month == now.month,
        )
        .toList();
    final monthPoints =
        thisMonth.fold<int>(0, (sum, r) => sum + r.pointsSpent);

    final authorizedMosqueIds = cashierSessions
        .map((s) => s.mosqueId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final mosqueOptions = <String, String>{
      for (final s in cashierSessions)
        if (s.mosqueId != null && s.mosqueId!.isNotEmpty)
          s.mosqueId!: s.mosqueName ?? 'جامع'
    };

    final goldAccent =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);
    final okAccent =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ترويسة التدرّج المدمج (زر الرجوع الصحيح + العنوان + زر التحديث + بيانات النقطة)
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
                            'السجلات والكشوف',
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
                      active.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'كود النقطة: ${active.code} • ${active.mosqueName ?? "نظام الصرف المعتمد"}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12,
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
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ملخص الشهر الحالي
                        AdminCalmCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '${thisMonth.length}',
                                      style: AppTypography.font(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: okAccent,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'جوائز صُرفت (هذا الشهر)',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.font(
                                        fontSize: 11.4,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 34,
                                color: primary.withValues(
                                  alpha: isDark ? 0.22 : 0.14,
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '$monthPoints',
                                      style: AppTypography.font(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: goldAccent,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'إجمالي النقاط المستبدلة',
                                      textAlign: TextAlign.center,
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
                        ),
                        const SizedBox(height: 12),

                        // بطاقة كشف المحاسبة للإدارة
                        AdminCalmCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CashierFullLedgerScreen(
                                mosqueOptions: mosqueOptions,
                                initialMosqueId: active.mosqueId,
                                cashierLabel: active.name,
                              ),
                            ),
                          ),
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: MihrabGlass.cardFill(
                                    context,
                                    tint: primary,
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(
                                    color: primary.withValues(
                                      alpha: isDark ? 0.50 : 0.36,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  Icons.fact_check_outlined,
                                  color: primary,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'السجل الكامل للإدارة',
                                      style: AppTypography.font(
                                        fontSize: 14.8,
                                        fontWeight: FontWeight.w800,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'كشف جاهز للمحاسبة حسب الجامع والفترة مع تسعيرة الجوائز وتصدير Excel.',
                                      style: AppTypography.font(
                                        fontSize: 11.8,
                                        height: 1.4,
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
                                color: primary.withValues(
                                  alpha: isDark ? 0.72 : 0.62,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // سجل الصرف والمستحقات
                        CashierHistorySection(
                          allRedemptions: ds
                              .getRedemptions()
                              .where(
                                (r) => authorizedMosqueIds.contains(r.mosqueId),
                              )
                              .toList(),
                          allRewards: ds
                              .getRewards()
                              .where(
                                (r) => authorizedMosqueIds.contains(r.mosqueId),
                              )
                              .toList(),
                          students: ds
                              .getStudents()
                              .where(
                                (st) =>
                                    authorizedMosqueIds.contains(st.mosqueId),
                              )
                              .toList(),
                          halaqat: ds
                              .getHalaqat()
                              .where(
                                (h) => authorizedMosqueIds.contains(h.mosqueId),
                              )
                              .toList(),
                          mosqueOptions: mosqueOptions,
                          activeMosqueId: active.mosqueId ?? 'all',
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
}
