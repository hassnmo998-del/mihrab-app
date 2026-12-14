import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../widgets/app_user_avatar.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// الترويسة العلوية لشاشة الطالب بالتدرج المدمج في خلفية الشاشة:
/// شريط الأبناء (إن وجد) + صورة واسم الطالب والمسجد والحلقة + زر الباركود + شريط 3 أرقام ملخّصة.
class StudentHeaderBanner extends StatelessWidget {
  final Student student;
  final Mosque mosque;
  final Halaqa halaqa;
  final Sheikh sheikh;
  final Widget? topBar;
  final int? myRank;
  final double? quranProgress;
  final int? completedAjza;
  final bool isDark;

  const StudentHeaderBanner({
    super.key,
    required this.student,
    required this.mosque,
    required this.halaqa,
    required this.sheikh,
    this.topBar,
    this.myRank,
    this.quranProgress,
    this.completedAjza,
    this.isDark = false,
  });

  String _formatQuranPercent(double progress) {
    final pct = (progress * 100).clamp(0.0, 100.0);
    if (pct == 0 || pct == 100) return '${pct.toInt()}%';
    return '${pct.toStringAsFixed(1)}%';
  }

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
    final hairline = primary.withValues(alpha: effectiveDark ? 0.22 : 0.14);

    final subtitleParts = <String>[
      if (mosque.name.trim().isNotEmpty) mosque.name.trim(),
      if (halaqa.name.trim().isNotEmpty) halaqa.name.trim(),
      if (sheikh.fullName.trim().isNotEmpty) sheikh.fullName.trim(),
    ];

    final quranValue =
        quranProgress != null ? _formatQuranPercent(quranProgress!) : '—';
    final rankValue = myRank != null ? '#$myRank' : '—';

    return Container(
      decoration: MihrabGlass.pageTopGradient(context),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          if (topBar != null) ...[
            topBar!,
            const SizedBox(height: 12),
          ],

          // هوية الطالب + زر الباركود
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
                  name: student.fullName,
                  imageUrl: student.profileImageUrl,
                  radius: 25,
                  role: 'student',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 19.5,
                        fontWeight: FontWeight.w800,
                        height: 1.22,
                        color: textPrimary,
                      ),
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitleParts.join(' • '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AdminHeaderActionPill(
                key: const ValueKey('studentQrButton'),
                label: 'الباركود',
                icon: Icons.qr_code_2_rounded,
                onTap: () => showMihrabQrSheet(
                  context: context,
                  title: student.gender == 'female'
                      ? 'باركود الطالبة'
                      : 'باركود الطالب',
                  name: student.fullName,
                  subtitle: '${mosque.name} • ${halaqa.name}',
                  profileImageUrl: student.profileImageUrl,
                  code: student.code,
                  icon: Icons.qr_code_2_rounded,
                  details: [
                    MihrabSheetDetailItem(
                      icon: Icons.mosque_outlined,
                      label: 'المسجد',
                      value: mosque.name,
                    ),
                    MihrabSheetDetailItem(
                      icon: Icons.menu_book_outlined,
                      label: 'الحلقة',
                      value: halaqa.name,
                    ),
                    if (sheikh.fullName.trim().isNotEmpty)
                      MihrabSheetDetailItem(
                        icon: Icons.person_outline_rounded,
                        label: 'المحفظ',
                        value: sheikh.fullName,
                      ),
                    MihrabSheetDetailItem(
                      icon: Icons.stars_rounded,
                      label: 'النقاط',
                      value: '${student.totalPoints} نقطة',
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // شريط الملخّص الزجاجي الثلاثي (النقاط • الحفظ • الترتيب)
          AdminCalmCard(
            borderRadius: 16,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _SummaryMetricCell(
                    label: 'النقاط',
                    value: '${student.totalPoints}',
                    accent: effectiveDark
                        ? const Color(0xFFE0B866)
                        : const Color(0xFFA6782A),
                    isDark: effectiveDark,
                  ),
                  VerticalDivider(width: 1, thickness: 0.9, color: hairline),
                  _SummaryMetricCell(
                    label: completedAjza != null && completedAjza! > 0
                        ? 'الحفظ ($completedAjza/30)'
                        : 'الحفظ',
                    value: quranValue,
                    accent: effectiveDark
                        ? const Color(0xFF5EB892)
                        : const Color(0xFF2D8561),
                    isDark: effectiveDark,
                  ),
                  VerticalDivider(width: 1, thickness: 0.9, color: hairline),
                  _SummaryMetricCell(
                    label: 'الترتيب',
                    value: rankValue,
                    accent: primary,
                    isDark: effectiveDark,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }
}

class _SummaryMetricCell extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;
  final bool isDark;

  const _SummaryMetricCell({
    required this.label,
    required this.value,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: AppTypography.font(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: AppTypography.font(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w600,
                  color: textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
