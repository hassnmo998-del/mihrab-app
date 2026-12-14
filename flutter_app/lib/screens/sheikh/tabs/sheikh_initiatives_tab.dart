import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../../shared/initiative_attendance_board.dart';

/// تبويب «المبادرات» في شاشة الشيخ/المحفّظ بالستايل الزجاجي الجديد.
class SheikhInitiativesTab extends StatefulWidget {
  final Sheikh sheikh;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const SheikhInitiativesTab({
    super.key,
    required this.sheikh,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<SheikhInitiativesTab> createState() => _SheikhInitiativesTabState();
}

class _SheikhInitiativesTabState extends State<SheikhInitiativesTab> {
  bool _includeArchived = false;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final allMosqueHalaqat = data.getHalaqat(mosqueId: widget.sheikh.mosqueId);
    final allAuthorized = data.getInitiatives(
      mosqueId: widget.sheikh.mosqueId,
      sheikhId: widget.sheikh.id,
      activeOnly: false,
    );
    final hasArchived = allAuthorized.any((i) => !i.isActive);
    final visibleInitiatives = _includeArchived
        ? allAuthorized
        : allAuthorized.where((i) => i.isActive).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'المبادرات',
          count: visibleInitiatives.length,
          onBack: widget.onBack,
          bottomRow: hasArchived
              ? Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AdminHeaderActionPill(
                    label: _includeArchived ? 'إخفاء المنتهية' : 'إظهار المنتهية',
                    icon: _includeArchived
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    filled: _includeArchived,
                    onTap: () =>
                        setState(() => _includeArchived = !_includeArchived),
                  ),
                )
              : null,
        ),
        Expanded(
          child: allAuthorized.isEmpty
              ? RefreshIndicator(
                  onRefresh: () => data.syncWithSupabase(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      20,
                      48,
                      20,
                      widget.bottomPadding + 20,
                    ),
                    children: [
                      Center(
                        child: Text(
                          'لا توجد مبادرات مفعّلة لك حالياً من إدارة المسجد.',
                          style: AppTypography.font(
                            fontSize: 14,
                            color: textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                )
              : visibleInitiatives.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'كل المبادرات الحالية منتهية؛ فعّل «إظهار المنتهية» لاستعراض سجلها وترتيبها.',
                          style: AppTypography.font(
                            fontSize: 13.5,
                            color: textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : InitiativeAttendanceBoard(
                      initiatives: visibleInitiatives,
                      halaqat: allMosqueHalaqat,
                      recorderLabel: widget.sheikh.fullName,
                      isDark: isDark,
                      bottomPadding: widget.bottomPadding,
                    ),
        ),
      ],
    );
  }
}
