import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import 'discover_lesson_card.dart';

/// نافذة الفرز الزجاجية لنوع الدرس في «مجالس العلم» (مؤقتة طوال الجلسة وتعود للكل عند إعادة فتح التطبيق).
Future<String?> showLessonsCategoryFilterSheet({
  required BuildContext context,
  required Map<String, String> categories,
  required String selectedKey,
}) {
  return showMihrabGlassSheet<String>(
    context: context,
    builder: (ctx) {
      final primary = Theme.of(ctx).colorScheme.primary;
      return MihrabGlassSheetContainer(
        title: 'فرز مجالس العلم حسب النوع',
        icon: Icons.tune_rounded,
        headerTrailing: selectedKey != 'all'
            ? TextButton(
                onPressed: () => Navigator.pop(ctx, 'all'),
                child: Text(
                  'عرض الكل',
                  style: AppTypography.font(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              )
            : null,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in categories.entries) ...[
              _FilterOptionTile(
                label: LessonCardFormatting.cleanCategoryLabel(entry.value),
                selected: entry.key == selectedKey,
                onTap: () => Navigator.pop(ctx, entry.key),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      );
    },
  );
}

/// نتيجة نافذة فرز وتصفية «الدروس المسجلة».
class ArchiveFilterSelection {
  final String mediaFilter; // 'all' | 'audio'
  final String sheikh; // 'all' | sheikh name
  final String mosqueId; // 'all' | mosque id
  final String sortType; // 'newest' | 'oldest'

  const ArchiveFilterSelection({
    required this.mediaFilter,
    required this.sheikh,
    required this.mosqueId,
    required this.sortType,
  });

  int get activeCount {
    var count = 0;
    if (mediaFilter != 'all') count++;
    if (sheikh != 'all') count++;
    if (mosqueId != 'all') count++;
    if (sortType != 'newest') count++;
    return count;
  }
}

/// نافذة فرز وتصفية «الدروس المسجلة» بالستايل الزجاجي العائم الموحّد.
Future<ArchiveFilterSelection?> showArchiveFilterSheet({
  required BuildContext context,
  required ArchiveFilterSelection current,
  required int totalCount,
  required int audioCount,
  required List<String> sheikhNames,
  required Map<String, String> mosquesById,
}) {
  String media = current.mediaFilter;
  String sheikh = current.sheikh;
  String mosqueId = current.mosqueId;
  String sort = current.sortType;

  return showMihrabGlassSheet<ArchiveFilterSelection>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

        Widget chip({
          required String label,
          required bool selected,
          required VoidCallback onTap,
        }) {
          return InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.rPill),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: selected
                    ? primary
                    : primary.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(AppRadius.rPill),
                border: Border.all(
                  color: selected ? primary : primary.withValues(alpha: 0.32),
                  width: 1.1,
                ),
              ),
              child: Text(
                label,
                style: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.90)
                          : AppColors.lightTextPrimary),
                ),
              ),
            ),
          );
        }

        return MihrabGlassSheetContainer(
          title: 'فرز الدروس المسجلة',
          icon: Icons.tune_rounded,
          maxHeightFactor: 0.86,
          headerTrailing: TextButton(
            onPressed: () {
              setSheetState(() {
                media = 'all';
                sheikh = 'all';
                mosqueId = 'all';
                sort = 'newest';
              });
            },
            child: Text(
              'إعادة الضبط',
              style: AppTypography.font(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'الترتيب الزمني',
                style: AppTypography.font(
                  fontSize: 13.2,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  chip(
                    label: 'الأحدث أولاً',
                    selected: sort == 'newest',
                    onTap: () => setSheetState(() => sort = 'newest'),
                  ),
                  chip(
                    label: 'الأقدم أولاً',
                    selected: sort == 'oldest',
                    onTap: () => setSheetState(() => sort = 'oldest'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'نوع التسجيل',
                style: AppTypography.font(
                  fontSize: 13.2,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  chip(
                    label: 'الكل ($totalCount)',
                    selected: media == 'all',
                    onTap: () => setSheetState(() => media = 'all'),
                  ),
                  chip(
                    label: 'صوت فقط ($audioCount)',
                    selected: media == 'audio',
                    onTap: () => setSheetState(() => media = 'audio'),
                  ),
                ],
              ),
              if (sheikhNames.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'المحاضر',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    chip(
                      label: 'جميع المحاضرين',
                      selected: sheikh == 'all',
                      onTap: () => setSheetState(() => sheikh = 'all'),
                    ),
                    for (final s in sheikhNames)
                      chip(
                        label: s,
                        selected: sheikh == s,
                        onTap: () => setSheetState(() => sheikh = s),
                      ),
                  ],
                ),
              ],
              if (mosquesById.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'المسجد',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    chip(
                      label: 'جميع المساجد',
                      selected: mosqueId == 'all',
                      onTap: () => setSheetState(() => mosqueId = 'all'),
                    ),
                    for (final entry in mosquesById.entries)
                      chip(
                        label: entry.value,
                        selected: mosqueId == entry.key,
                        onTap: () => setSheetState(() => mosqueId = entry.key),
                      ),
                  ],
                ),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
              ),
              onPressed: () => Navigator.pop(
                ctx,
                ArchiveFilterSelection(
                  mediaFilter: media,
                  sheikh: sheikh,
                  mosqueId: mosqueId,
                  sortType: sort,
                ),
              ),
              child: Text(
                'تطبيق الفرز',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _FilterOptionTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterOptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? primary.withValues(alpha: isDark ? 0.22 : 0.13)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected
                  ? primary
                  : primary.withValues(alpha: isDark ? 0.22 : 0.14),
              width: selected ? 1.3 : 0.9,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 13.8,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? primary : textPrimary,
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check_rounded, size: 18, color: primary),
            ],
          ),
        ),
      ),
    );
  }
}
