import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../shared/initiative_attendance_board.dart';

/// تبويب «المبادرات» في شاشة الشيخ/المحفّظ (منفصل عن رصد الحضور اليومي للحلقة
/// منعاً لأي تداخل). يعرض كل المبادرات التي خوّلته الإدارة بها مع جميع طلابها
/// المشمولين في المسجد، وبنفس تجربة رصد الحضور + ترتيب المبادرة بالحضور.
class SheikhInitiativesTab extends StatefulWidget {
  final Sheikh sheikh;
  final bool isDark;

  const SheikhInitiativesTab({
    super.key,
    required this.sheikh,
    this.isDark = false,
  });

  @override
  State<SheikhInitiativesTab> createState() => _SheikhInitiativesTabState();
}

class _SheikhInitiativesTabState extends State<SheikhInitiativesTab> {
  bool _includeArchived = false;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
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

    if (allAuthorized.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => data.syncWithSupabase(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.18),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'لا توجد مبادرات مفعّلة لك حالياً من إدارة المسجد.',
                  style: AppTypography.verveSubtitle(context),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'مبادرات المسجد (${visibleInitiatives.length})',
                style: AppTypography.verveHeaderTitle(context),
              ),
              if (hasArchived)
                FilterChip(
                  label: const Text('إظهار المنتهية'),
                  selected: _includeArchived,
                  selectedColor: AppColors.terracottaPrimary.withValues(alpha: 0.15),
                  onSelected: (v) => setState(() => _includeArchived = v),
                ),
            ],
          ),
        ),
        Expanded(
          child: visibleInitiatives.isEmpty
              ? Center(
                  child: Text(
                    'كل المبادرات الحالية منتهية؛ فعّل «إظهار المنتهية» لاستعراض سجلها وترتيبها.',
                    style: AppTypography.verveSubtitle(context),
                    textAlign: TextAlign.center,
                  ),
                )
              : InitiativeAttendanceBoard(
                  initiatives: visibleInitiatives,
                  halaqat: allMosqueHalaqat,
                  recorderLabel: widget.sheikh.fullName,
                  isDark: widget.isDark,
                ),
        ),
      ],
    );
  }
}
