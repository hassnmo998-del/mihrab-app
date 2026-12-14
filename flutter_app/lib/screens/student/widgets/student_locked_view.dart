import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../widgets/code_scanner_dialog.dart';

class StudentLockedView extends StatelessWidget {
  final bool isDark;
  final VoidCallback onSessionUnlocked;

  const StudentLockedView({
    super.key,
    required this.isDark,
    required this.onSessionUnlocked,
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

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 86,
                height: 86,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: primary),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primary.withValues(alpha: effectiveDark ? 0.50 : 0.36),
                    width: 1.2,
                  ),
                ),
                child: Icon(
                  Icons.school_outlined,
                  size: 42,
                  color: primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'بوابة الطالب وولي الأمر',
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'امسح باركود الطالب أو أدخل الرمز الممنوح من محفظ الحلقة لمتابعة الحفظ والحضور والنقاط والتواصل مع الشيخ.',
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 13.5,
                  color: textSecondary,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: () => showDialog(
                  context: context,
                  builder: (ctx) => CodeScannerDialog(
                    targetRole: 'student',
                    onSessionUnlocked: (_) => onSessionUnlocked(),
                  ),
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                label: Text(
                  'مسح كود الطالب',
                  style: AppTypography.font(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 13,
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
