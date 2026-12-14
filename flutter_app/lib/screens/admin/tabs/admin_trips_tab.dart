import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../sheikh/dialogs/sheikh_trip_form_dialog.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminTripsTab extends StatefulWidget {
  final Mosque mosque;
  final List<Halaqa> halaqat;
  final List<Student> students;
  final List<Sheikh> sheikhs;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminTripsTab({
    super.key,
    required this.mosque,
    required this.halaqat,
    required this.students,
    required this.sheikhs,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminTripsTab> createState() => _AdminTripsTabState();
}

class _AdminTripsTabState extends State<AdminTripsTab> {
  void _openTripDialog(BuildContext context, DataService data, [Trip? trip]) {
    if (widget.sheikhs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يجب إضافة شيخ واحد على الأقل لتنظيم رحلة'),
        ),
      );
      return;
    }

    final defaultLeader = widget.sheikhs.first;
    showSheikhTripFormDialog(
      context,
      data,
      defaultLeader,
      widget.students,
      widget.halaqat,
      widget.sheikhs,
      trip: trip,
      onSaved: () => setState(() {}),
    );
  }

  Future<void> _confirmDeleteTrip(
    BuildContext context,
    DataService data,
    Trip trip,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف الرحلة',
      message: 'هل أنت متأكد من حذف رحلة "${trip.title}"؟',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteTrip(trip.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final trips = data.getTrips(mosqueId: widget.mosque.id);
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الرحلات',
          count: trips.length,
          onBack: widget.onBack,
          bottomRow: Row(
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('adminAddTripButton'),
                label: 'إضافة رحلة',
                icon: Icons.add_rounded,
                filled: true,
                onTap: () => _openTripDialog(context, data),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: trips.isEmpty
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
                          'لا توجد رحلات مجدولة حالياً',
                          style: AppTypography.font(
                            fontSize: 14,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ],
                  )
                : MihrabResponsiveListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    maxColumns: 2,
                    twoColAt: 720,
                    maxContentWidth: 1160,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: trips.length,
                    itemBuilder: (context, idx) {
                      final t = trips[idx];
                      final tripDateStr =
                          '${t.tripDate.year}/${t.tripDate.month}/${t.tripDate.day}';
                      final statusColor =
                          t.isUpcoming ? primary : Colors.blueGrey;

                      return AdminCalmCard(
                        padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // العنوان + الحالة في الزاوية المقابلة
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    t.title,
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
                                      alpha: isDark ? 0.18 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: statusColor.withValues(
                                        alpha: isDark ? 0.40 : 0.26,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    t.isUpcoming ? 'قادمة' : 'مكتملة',
                                    style: AppTypography.font(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // الوجهة والموعد
                            Row(
                              children: [
                                Icon(
                                  Icons.place_outlined,
                                  size: 14.5,
                                  color: textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    '${t.destination} • $tripDateStr',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 12.6,
                                      fontWeight: FontWeight.w700,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // التجمع والمتطلبات
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (t.meetingTime.trim().isNotEmpty)
                                  _TripTag(
                                    icon: Icons.schedule_rounded,
                                    label: 'التجمع: ${t.meetingTime}',
                                    accent: primary,
                                    isDark: isDark,
                                  ),
                                if (t.requiredItems.trim().isNotEmpty)
                                  _TripTag(
                                    icon: Icons.backpack_outlined,
                                    label: t.requiredItems,
                                    accent: AppColors.goldDark,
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
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                AdminCardIconAction(
                                  icon: Icons.edit_outlined,
                                  tooltip: 'تعديل الرحلة',
                                  color: AppColors.goldDark,
                                  onPressed: () =>
                                      _openTripDialog(context, data, t),
                                ),
                                const SizedBox(width: 8),
                                AdminCardIconAction(
                                  icon: Icons.delete_outline_rounded,
                                  tooltip: 'حذف الرحلة',
                                  color: Colors.redAccent,
                                  onPressed: () =>
                                      _confirmDeleteTrip(context, data, t),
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
    );
  }
}

class _TripTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final bool isDark;

  const _TripTag({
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
