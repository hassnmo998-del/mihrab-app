import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../../discover/dialogs/discover_event_dialog.dart';
import '../../discover/widgets/discover_event_management_view.dart';

class SheikhEventsTab extends StatelessWidget {
  final Sheikh sheikh;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const SheikhEventsTab({
    super.key,
    required this.sheikh,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final effectiveDark = isDark || theme.brightness == Brightness.dark;
    final textPrimary =
        effectiveDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = effectiveDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final session = data.getSessionForRole('sheikh');
    final activeSheikh = data
        .getSheikhs()
        .where((s) => s.id == sheikh.id || s.code == sheikh.code)
        .firstOrNull;

    if (session == null || activeSheikh == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: 'إدارة مجالسي العامة',
            onBack: onBack,
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 56,
                      color: Colors.orange,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'تم إلغاء صلاحية الشيخ أو حذفه من المسجد',
                      textAlign: TextAlign.center,
                      style: AppTypography.font(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'لم تعد تمتلك صلاحية إدارة الدروس العامة أو إضافتها.',
                      textAlign: TextAlign.center,
                      style: AppTypography.font(
                        fontSize: 13.2,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    // يشمل الدروس الجماعية التي يشارك فيها الشيخ لا التي أعلنها فقط
    final myEvents = data
        .getCommunityEvents()
        .where(
          (e) =>
              e.involvesSheikh(sheikhId: sheikh.id, name: sheikh.fullName) &&
              e.eventStatus != 'archived',
        )
        .toList();

    // معلمة القسم النسائي لا تعلن دروساً عامة: لا زر إضافة، وما أُعلن سابقاً يبقى قابلاً للإدارة
    final womenBranch = data.branchOfSession(session) == 'female';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'إدارة مجالسي العامة',
          count: myEvents.length,
          onBack: onBack,
          bottomRow: womenBranch
              ? null
              : Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AdminHeaderActionPill(
                    label: 'إعلان درس جديد',
                    icon: Icons.add_rounded,
                    filled: true,
                    onTap: () => DiscoverEventDialog.showSheikhAddPublicEventModal(
                      context,
                      data,
                      session,
                    ),
                  ),
                ),
          extraBelow: womenBranch
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(
                        alpha: effectiveDark ? 0.14 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(
                          alpha: effectiveDark ? 0.34 : 0.22,
                        ),
                      ),
                    ),
                    child: Text(
                      'القسم النسائي لا يعلن دروساً عامة. الدروس العامة وأرشيفها متاحة للاستماع من شاشة الفعاليات.',
                      style: AppTypography.font(
                        fontSize: 12.2,
                        height: 1.45,
                        color: textSecondary,
                      ),
                    ),
                  ),
                )
              : null,
        ),
        Expanded(
          child: DiscoverEventManagementView(
            session: session,
            isDark: effectiveDark,
            bottomPadding: bottomPadding,
          ),
        ),
      ],
    );
  }
}
