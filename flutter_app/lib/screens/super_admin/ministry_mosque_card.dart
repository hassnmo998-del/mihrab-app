import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../data/datasources/ministry_remote.dart';
import '../../models/models.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import 'dialogs/delete_mosque_confirm_dialog.dart';

/// بطاقة جامع في لوحة المشرف العام بالتصميم الزجاجي الهادئ:
/// تعرض الكود اللازم وحده (كود باركود إدارة الجامع، بلا تكرار لكود التسجيل المنتهي).
class MinistryMosqueCard extends StatelessWidget {
  final MinistryMosqueRow row;
  final String? regDate;

  /// محفوظ لتوافق المناداة فقط؛ لا يُعرض في البطاقة منعاً لتكرار الأكواد.
  final String usedToken;
  final VoidCallback? onDeleted;

  const MinistryMosqueCard({
    super.key,
    required this.row,
    this.regDate,
    this.usedToken = '',
    this.onDeleted,
  });

  static String? _day(DateTime? t) {
    if (t == null) return null;
    final l = t.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  Mosque _asMosque() => Mosque(
        id: row.id,
        name: row.name,
        city: row.city,
        address: row.address,
        gender: row.gender,
        accessCode: row.accessCode ?? '',
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);
    final dangerColor =
        isDark ? const Color(0xFFD97E7E) : const Color(0xFFC53B3B);

    final women = row.isWomenSection;
    final accent = women
        ? (isDark ? const Color(0xFFC98BA8) : const Color(0xFF9B5B78))
        : primary;
    final last = _day(row.lastActivity);
    final code = (row.accessCode ?? '').trim();

    return AdminCalmCard(
      borderRadius: 17,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الهوية والفرع
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: accent),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: accent.withValues(alpha: isDark ? 0.52 : 0.36),
                  ),
                ),
                child: Icon(
                  women ? Icons.female_rounded : Icons.mosque_outlined,
                  size: 20,
                  color: accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.name,
                      style: AppTypography.font(
                        fontSize: 15.2,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: textPrimary,
                      ),
                    ),
                    if (row.city.isNotEmpty ||
                        (row.address?.isNotEmpty ?? false)) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${row.city}${(row.address?.isNotEmpty ?? false) ? ' • ${row.address}' : ''}',
                        style: AppTypography.font(
                          fontSize: 12,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: accent.withValues(alpha: isDark ? 0.36 : 0.24),
                  ),
                ),
                child: Text(
                  women ? 'فرع نسائي' : 'جامع عام',
                  style: AppTypography.font(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 9),

          // تاريخ التسجيل وآخر نشاط
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (regDate != null && regDate!.isNotEmpty)
                _metaChip(
                  'سُجّل في $regDate',
                  icon: Icons.calendar_today_outlined,
                  isDark: isDark,
                  textSecondary: textSecondary,
                ),
              _metaChip(
                last == null ? 'لا نشاط بعد' : 'آخر نشاط: $last',
                icon: Icons.bolt_outlined,
                isDark: isDark,
                textSecondary: textSecondary,
              ),
            ],
          ),

          const SizedBox(height: 11),

          // الكود اللازم وحده (كود إدارة الجامع، أو خصوصية القسم النسائي)
          if (women)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.12 : 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.32 : 0.22),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 16, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'كود هذا القسم عند إدارته وحدها، ولا يُعرض هنا.',
                      style: AppTypography.font(
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (code.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(8, 7, 11, 7),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.10 : 0.055),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.28 : 0.18),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.qr_code_2_rounded, size: 18, color: primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'كود الإدارة',
                          style: AppTypography.font(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            code,
                            maxLines: 1,
                            textDirection: TextDirection.ltr,
                            style: AppTypography.font(
                              fontSize: 13.8,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AdminCardIconAction(
                    icon: Icons.qr_code_rounded,
                    tooltip: 'عرض الباركود',
                    color: primary,
                    onPressed: () => showMihrabQrSheet(
                      context: context,
                      title: 'باركود إدارة المسجد',
                      name: row.name,
                      subtitle: row.city,
                      code: code,
                      icon: Icons.mosque_outlined,
                    ),
                  ),
                  const SizedBox(width: 6),
                  AdminCardIconAction(
                    icon: Icons.copy_rounded,
                    tooltip: 'نسخ الكود',
                    color: primary,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('تم نسخ كود (${row.name}): $code'),
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

          const SizedBox(height: 11),
          Divider(height: 1, thickness: 0.9, color: hairline),
          const SizedBox(height: 10),

          // الأرقام وزر الحذف
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _metaChip(
                    '${row.halaqatCount} حلقات',
                    icon: Icons.menu_book_outlined,
                    isDark: isDark,
                    textSecondary: textSecondary,
                  ),
                  _metaChip(
                    '${row.sheikhsCount} مشايخ',
                    icon: Icons.person_outline_rounded,
                    isDark: isDark,
                    textSecondary: textSecondary,
                  ),
                  _metaChip(
                    '${row.studentsCount} طلاب',
                    icon: Icons.groups_outlined,
                    isDark: isDark,
                    textSecondary: textSecondary,
                  ),
                ],
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () async {
                    final deleted = await DeleteMosqueConfirmDialog.show(
                      context,
                      _asMosque(),
                    );
                    if (deleted == true) onDeleted?.call();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: dangerColor.withValues(
                        alpha: isDark ? 0.14 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: dangerColor.withValues(
                          alpha: isDark ? 0.38 : 0.28,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.delete_forever_outlined,
                          size: 15,
                          color: dangerColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'حذف الجامع بالكامل',
                          style: AppTypography.font(
                            fontSize: 11.4,
                            fontWeight: FontWeight.w800,
                            color: dangerColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metaChip(
    String text, {
    required IconData icon,
    required bool isDark,
    required Color textSecondary,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: textSecondary),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTypography.font(
              fontSize: 11.2,
              fontWeight: FontWeight.w600,
              color: textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
