import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/mihrab_icons.dart';
import '../../../services/data_service.dart';
import 'admin_glass_sheets.dart';
import 'mosque_info_edit_dialog.dart';
import 'women_branch_provision_dialog.dart';

/// الترويسة العلوية لشاشة إدارة المسجد بالتدرج المدمج في خلفية الشاشة:
/// اسم المسجد فقط + أزرار (إعداد التبرع، التعديل، القسم النسائي، باركود الإدارة، باركود الصراف)
/// بلا كرت منفصل وبلا شارات أو سطر موقع زائد.
class AdminHeaderBanner extends StatelessWidget {
  final Mosque mosque;
  final int sheikhsCount;
  final int halaqatCount;
  final int studentsCount;
  final int coursesCount;
  final int tripsCount;
  final int tracksCount;
  final int rewardsCount;
  final int eventsCount;
  final bool isDark;

  const AdminHeaderBanner({
    super.key,
    required this.mosque,
    this.sheikhsCount = 0,
    this.halaqatCount = 0,
    this.studentsCount = 0,
    this.coursesCount = 0,
    this.tripsCount = 0,
    this.tracksCount = 0,
    this.rewardsCount = 0,
    this.eventsCount = 0,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final effectiveDark = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = effectiveDark ? Colors.white : AppColors.lightTextPrimary;

    return Container(
      decoration: MihrabGlass.pageTopGradient(context),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Text(
            mosque.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.font(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1.25,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('adminDonationSettingsButton'),
                label: 'إعداد التبرع',
                icon: Icons.volunteer_activism_outlined,
                showActiveDot: mosque.isDonationEnabled,
                onTap: () => showMihrabDonationSettingsSheet(
                  context: context,
                  data: data,
                  mosque: mosque,
                ),
              ),
              AdminHeaderIconPill(
                key: const ValueKey('adminEditMosqueButton'),
                tooltip: 'تعديل معلومات المسجد',
                icon: Icons.edit_outlined,
                onTap: () => MosqueInfoEditDialog.show(context, mosque),
              ),
              if (!mosque.isWomenSection)
                AdminHeaderIconPill(
                  key: const ValueKey('adminWomenBranchButton'),
                  tooltip: 'القسم النسائي',
                  iconWidget: MihrabHijabIcon(size: 20, color: primary),
                  showActiveDot: mosque.hasWomenBranch,
                  onTap: () => WomenBranchProvisionDialog.show(context, mosque.id),
                ),
              AdminHeaderIconPill(
                key: const ValueKey('adminDirectorQrButton'),
                tooltip: 'باركود الإدارة',
                icon: Icons.qr_code_2_rounded,
                onTap: () => showMihrabQrSheet(
                  context: context,
                  title: 'باركود الإدارة',
                  name: mosque.name,
                  subtitle: mosque.isWomenSection ? 'مديرة القسم النسائي' : 'مدير المسجد',
                  code: mosque.accessCode,
                  icon: Icons.qr_code_2_rounded,
                ),
              ),
              AdminHeaderIconPill(
                key: const ValueKey('adminCashierQrButton'),
                tooltip: 'باركود الصراف',
                icon: Icons.point_of_sale_rounded,
                onTap: () => showMihrabQrSheet(
                  context: context,
                  title: 'باركود الصراف',
                  name: mosque.name,
                  subtitle: 'صراف المسجد',
                  code: mosque.effectiveCashierCode,
                  icon: Icons.point_of_sale_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }
}
