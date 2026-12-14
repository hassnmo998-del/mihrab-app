import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../dialogs/sheikh_trip_form_dialog.dart';

class SheikhTripsTab extends StatefulWidget {
  final Sheikh sheikh;
  final List<Student> students;
  final List<Halaqa> halaqat;
  final List<Sheikh> allSheikhs;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const SheikhTripsTab({
    super.key,
    required this.sheikh,
    required this.students,
    required this.halaqat,
    required this.allSheikhs,
    required this.isDark,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<SheikhTripsTab> createState() => _SheikhTripsTabState();
}

class _SheikhTripsTabState extends State<SheikhTripsTab> {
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف الرحلة')),
        );
      }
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
    final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);

    final trips = data.getTrips();
    final sheikhHalaqaIds = widget.halaqat.map((h) => h.id).toSet();
    final myTrips = trips
        .where(
          (t) =>
              t.halaqaIds.isEmpty ||
              t.halaqaIds.any((hId) => sheikhHalaqaIds.contains(hId)),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'رحلات وأنشطة الحلقة',
          count: myTrips.length,
          onBack: widget.onBack,
          bottomRow: Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdminHeaderActionPill(
              label: 'إضافة رحلة',
              icon: Icons.add_rounded,
              filled: true,
              onTap: () => showSheikhTripFormDialog(
                context,
                data,
                widget.sheikh,
                widget.students,
                widget.halaqat,
                widget.allSheikhs,
                onSaved: () => setState(() {}),
              ),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: myTrips.isEmpty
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
                          'لا توجد رحلات مجدولة لحلقتك حالياً',
                          textAlign: TextAlign.center,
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
                      4,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    maxColumns: 2,
                    twoColAt: 720,
                    maxContentWidth: 1160,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: myTrips.length,
                    itemBuilder: (context, idx) {
                      final trip = myTrips[idx];
                      final targetedCount = trip.studentIds.isEmpty
                          ? widget.students.length
                          : widget.students
                              .where((s) => trip.studentIds.contains(s.id))
                              .length;
                      final statusColor =
                          trip.isUpcoming ? primary : textSecondary;

                      return AdminCalmCard(
                        padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    trip.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                      height: 1.3,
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
                                        alpha: isDark ? 0.44 : 0.28,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    trip.isUpcoming ? 'قادمة' : 'مكتملة',
                                    style: AppTypography.font(
                                      fontSize: 11.2,
                                      fontWeight: FontWeight.w800,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                _TripMetaChip(
                                  icon: Icons.place_outlined,
                                  text: trip.destination,
                                  color: textSecondary,
                                ),
                                _TripMetaChip(
                                  icon: Icons.calendar_today_outlined,
                                  text: DateFormat('yyyy/MM/dd')
                                      .format(trip.tripDate),
                                  color: textSecondary,
                                ),
                                if (trip.meetingTime.trim().isNotEmpty)
                                  _TripMetaChip(
                                    icon: Icons.access_time_rounded,
                                    text: 'التجمع: ${trip.meetingTime}',
                                    color: textSecondary,
                                  ),
                                _TripMetaChip(
                                  icon: Icons.groups_outlined,
                                  text: '$targetedCount طالب',
                                  color: AppColors.goldDark,
                                ),
                              ],
                            ),
                            if (trip.requirements.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.backpack_outlined,
                                    size: 14.5,
                                    color: textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      trip.requirements,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.2,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 10),
                            Divider(
                              height: 1,
                              thickness: 0.85,
                              color: dividerColor,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                AdminCardIconAction(
                                  icon: Icons.edit_outlined,
                                  tooltip: 'تعديل الرحلة',
                                  color: primary,
                                  onPressed: () => showSheikhTripFormDialog(
                                    context,
                                    data,
                                    widget.sheikh,
                                    widget.students,
                                    widget.halaqat,
                                    widget.allSheikhs,
                                    trip: trip,
                                    onSaved: () => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AdminCardIconAction(
                                  icon: Icons.delete_outline_rounded,
                                  tooltip: 'حذف الرحلة',
                                  color: Colors.redAccent,
                                  onPressed: () =>
                                      _confirmDeleteTrip(context, data, trip),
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

class _TripMetaChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _TripMetaChip({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.font(
              fontSize: 12.2,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
