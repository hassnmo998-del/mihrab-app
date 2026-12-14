import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// قسم «الرحلات والأنشطة» للطالب وولي الأمر بالتصميم الزجاجي الموحّد وبلا ترقيم أو إيموجيات.
class StudentTripsTab extends StatelessWidget {
  final Student student;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const StudentTripsTab({
    super.key,
    required this.student,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final myTrips = data.getTrips(studentId: student.id);
    final theme = Theme.of(context);
    final isDarkTheme = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        isDarkTheme ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final upcomingColor =
        isDarkTheme ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final hairline = primary.withValues(alpha: isDarkTheme ? 0.20 : 0.13);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الرحلات والأنشطة',
          count: myTrips.length,
          onBack: onBack,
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
                      bottomPadding + 20,
                    ),
                    children: [
                      Center(
                        child: Text(
                          'لا توجد رحلات مجدولة حالياً',
                          style: AppTypography.font(
                            fontSize: 13.8,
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
                      bottomPadding + 20,
                    ),
                    maxColumns: 2,
                    twoColAt: 700,
                    maxContentWidth: 1120,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: myTrips.length,
                    itemBuilder: (context, idx) {
                      final trip = myTrips[idx];
                      final tripDateStr =
                          DateFormat('yyyy/MM/dd').format(trip.tripDate);
                      final deadlineStr = DateFormat('yyyy/MM/dd')
                          .format(trip.registrationDeadline);
                      final statusColor =
                          trip.isUpcoming ? upcomingColor : textSecondary;

                      return AdminCalmCard(
                        borderRadius: 17,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    trip.title,
                                    style: AppTypography.font(
                                      fontSize: 15.2,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(
                                      alpha: isDarkTheme ? 0.16 : 0.10,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: statusColor.withValues(
                                        alpha: isDarkTheme ? 0.36 : 0.24,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    trip.isUpcoming ? 'قادمة' : 'مكتملة',
                                    style: AppTypography.font(
                                      fontSize: 11.6,
                                      fontWeight: FontWeight.w800,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            _TripInfoLine(
                              icon: Icons.place_outlined,
                              text: '${trip.destination} • $tripDateStr',
                              iconColor: primary,
                              textColor: textSecondary,
                            ),
                            const SizedBox(height: 5),
                            _TripInfoLine(
                              icon: Icons.schedule_rounded,
                              text:
                                  'التجمع: ${trip.meetingTime} • آخر موعد: $deadlineStr',
                              iconColor: primary,
                              textColor: textSecondary,
                            ),
                            if (trip.leaderName != null &&
                                trip.leaderName!.trim().isNotEmpty) ...[
                              const SizedBox(height: 5),
                              _TripInfoLine(
                                icon: Icons.person_outline_rounded,
                                text:
                                    'المشرف: ${trip.leaderName!.trim()}${trip.leaderPhone != null && trip.leaderPhone!.trim().isNotEmpty ? " (${trip.leaderPhone!.trim()})" : ""}',
                                iconColor: primary,
                                textColor: textSecondary,
                              ),
                            ],
                            if (trip.requiredItems.trim().isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Divider(
                                height: 1,
                                thickness: 0.9,
                                color: hairline,
                              ),
                              const SizedBox(height: 9),
                              _TripInfoLine(
                                icon: Icons.backpack_outlined,
                                text: 'المطلوب: ${trip.requiredItems.trim()}',
                                iconColor: primary,
                                textColor: textPrimary,
                              ),
                            ],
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

class _TripInfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color iconColor;
  final Color textColor;

  const _TripInfoLine({
    required this.icon,
    required this.text,
    required this.iconColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: iconColor.withValues(alpha: 0.80)),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: AppTypography.font(
              fontSize: 12.6,
              height: 1.4,
              color: textColor,
            ),
          ),
        ),
      ],
    );
  }
}
