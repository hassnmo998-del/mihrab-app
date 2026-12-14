import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../widgets/app_user_avatar.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// الترويسة العلوية لشاشة إدارة الحلقة بالتدرج المدمج في خلفية الشاشة
/// (مطابقة لترويسة إدارة المسجد: صورة الشيخ واسمه وملخصه السريع + زر باركود المحفظ).
class SheikhHeaderBanner extends StatelessWidget {
  final Sheikh sheikh;
  final String mosqueName;
  final int halaqatCount;
  final int studentsCount;
  final bool isDark;

  const SheikhHeaderBanner({
    super.key,
    required this.sheikh,
    required this.mosqueName,
    required this.halaqatCount,
    required this.studentsCount,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveDark = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        effectiveDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = effectiveDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Container(
      decoration: MihrabGlass.pageTopGradient(context),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primary.withValues(alpha: effectiveDark ? 0.55 : 0.40),
                    width: 1.4,
                  ),
                ),
                child: AppUserAvatar(
                  name: sheikh.fullName,
                  imageUrl: sheikh.profileImageUrl,
                  radius: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sheikh.fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.22,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$mosqueName • $halaqatCount حلقة • $studentsCount طالب',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('sheikhQrButton'),
                label: 'باركود المحفظ',
                icon: Icons.qr_code_2_rounded,
                onTap: () => showMihrabQrSheet(
                  context: context,
                  title: 'باركود المحفظ',
                  name: sheikh.fullName,
                  subtitle: mosqueName,
                  profileImageUrl: sheikh.profileImageUrl,
                  code: sheikh.code,
                  icon: Icons.qr_code_2_rounded,
                  details: [
                    MihrabSheetDetailItem(
                      icon: Icons.menu_book_outlined,
                      label: 'الحلقات',
                      value: '$halaqatCount',
                    ),
                    MihrabSheetDetailItem(
                      icon: Icons.groups_outlined,
                      label: 'الطلاب',
                      value: '$studentsCount',
                    ),
                    if (sheikh.phone != null && sheikh.phone!.trim().isNotEmpty)
                      MihrabSheetDetailItem(
                        icon: Icons.phone_outlined,
                        label: 'الهاتف',
                        value: sheikh.phone!.trim(),
                      ),
                  ],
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
