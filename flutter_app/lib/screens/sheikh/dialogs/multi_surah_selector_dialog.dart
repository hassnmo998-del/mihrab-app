import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/quran_data.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

void showMultiSurahSelectorDialog(
  BuildContext context,
  Set<String> selectedSurahs,
  VoidCallback onSelectionChanged,
) {
  showMihrabGlassSheet<void>(
    context: context,
    builder: (ctx) {
      String query = '';
      return StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final theme = Theme.of(sheetCtx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
          final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);

          final filtered = quranSurahsInfo
              .where((s) =>
                  s.name.contains(query) ||
                  s.number.toString().contains(query))
              .toList();

          final listHeight = (MediaQuery.sizeOf(sheetCtx).height -
                  MediaQuery.viewInsetsOf(sheetCtx).bottom -
                  260)
              .clamp(210.0, 380.0);

          return MihrabGlassSheetContainer(
            title: 'اختيار سور التسميع (تعدد)',
            icon: Icons.library_books_outlined,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    sheetCtx,
                    label: 'ابحث عن السورة',
                    hint: 'اسم السورة أو رقمها...',
                    prefixIcon: Icons.search_rounded,
                  ),
                  onChanged: (v) => setSheetState(() => query = v.trim()),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: listHeight,
                  child: filtered.isEmpty
                      ? Center(
                          child: Text(
                            'لا توجد سورة مطابقة للبحث',
                            style: AppTypography.font(
                              fontSize: 13,
                              color: textSecondary,
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            thickness: 0.8,
                            color: dividerColor,
                          ),
                          itemBuilder: (_, index) {
                            final s = filtered[index];
                            final isSelected = selectedSurahs.contains(s.name);
                            return CheckboxListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 0,
                              ),
                              value: isSelected,
                              activeColor: primary,
                              checkColor: Colors.white,
                              checkboxShape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              title: Text(
                                '${s.number}. سورة ${s.name} (${s.ayahCount} آية)',
                                style: AppTypography.font(
                                  fontSize: 13.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                'بداية الجزء ${s.startJuz}',
                                style: AppTypography.font(
                                  fontSize: 11.5,
                                  color: textSecondary,
                                ),
                              ),
                              onChanged: (checked) {
                                setSheetState(() {
                                  if (checked == true) {
                                    selectedSurahs.add(s.name);
                                  } else {
                                    selectedSurahs.remove(s.name);
                                  }
                                });
                                onSelectionChanged();
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
            actions: [
              if (selectedSurahs.isNotEmpty)
                TextButton(
                  onPressed: () {
                    setSheetState(() => selectedSurahs.clear());
                    onSelectionChanged();
                  },
                  child: Text(
                    'مسح الكل',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textSecondary,
                    ),
                  ),
                ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'تم (${selectedSurahs.length} سور مختارة)',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
