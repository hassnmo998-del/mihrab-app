import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../discover/dialogs/discover_event_dialog.dart';
import '../../discover/widgets/discover_event_management_view.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminEventsTab extends StatefulWidget {
  final Mosque mosque;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminEventsTab({
    super.key,
    required this.mosque,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminEventsTab> createState() => _AdminEventsTabState();
}

class _AdminEventsTabState extends State<AdminEventsTab> {
  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final session = ActiveSession(
      role: 'mosque_admin',
      code: widget.mosque.accessCode,
      name: 'إدارة ${widget.mosque.name}',
      mosqueId: widget.mosque.id,
      mosqueName: widget.mosque.name,
      gender: widget.mosque.gender,
    );

    final mosqueEvents = data
        .getCommunityEvents()
        .where(
          (e) => e.mosqueId == widget.mosque.id && e.eventStatus != 'archived',
        )
        .toList();

    // القسم النسائي لا يعلن دروساً عامة: لا زر إضافة، وما أُعلن سابقاً يبقى قابلاً للإدارة
    final womenBranch = widget.mosque.isWomenSection;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الفعاليات العامة',
          count: mosqueEvents.length,
          onBack: widget.onBack,
          bottomRow: womenBranch
              ? null
              : Row(
                  children: [
                    AdminHeaderActionPill(
                      key: const ValueKey('adminAddPublicEventButton'),
                      label: 'إعلان مجلس عام',
                      icon: Icons.add_rounded,
                      filled: true,
                      onTap: () =>
                          DiscoverEventDialog.showAdminAddPublicEventModal(
                        context,
                        data,
                        session,
                      ),
                    ),
                  ],
                ),
        ),
        if (womenBranch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Text(
              'القسم النسائي لا يعلن دروساً عامة.',
              style: AppTypography.font(
                fontSize: 12.5,
                color: textSecondary,
              ),
            ),
          ),
        Expanded(
          child: DiscoverEventManagementView(
            session: session,
            isDark: isDark,
            bottomPadding: widget.bottomPadding,
          ),
        ),
      ],
    );
  }
}
