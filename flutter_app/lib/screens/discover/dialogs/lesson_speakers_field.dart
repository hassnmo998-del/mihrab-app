import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../widgets/app_user_avatar.dart';

/// "فردي / جماعي" picker for a public lesson.
///
/// Single mode shows [singleChild] (the existing one-lecturer inputs). Group mode lists
/// the mosque's sheikhs with checkboxes; [lockedSheikhId] (the announcing sheikh) stays
/// checked and can't be removed.
class LessonSpeakersField extends StatelessWidget {
  final bool isGroup;
  final ValueChanged<bool> onFormatChanged;
  final List<Sheikh> sheikhs;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onSelectionChanged;
  final String? lockedSheikhId;
  final Widget? singleChild;

  const LessonSpeakersField({
    super.key,
    required this.isGroup,
    required this.onFormatChanged,
    required this.sheikhs,
    required this.selectedIds,
    required this.onSelectionChanged,
    this.lockedSheikhId,
    this.singleChild,
  });

  /// A group lesson needs at least two sheikhs.
  static const int minGroupSize = 2;

  /// Display line for several lecturers, in the order given.
  static String joinNames(Iterable<String> names) =>
      names.map((n) => n.trim()).where((n) => n.isNotEmpty).join('، ');

  /// Selected ids that belong to [sheikhs], in list order (so the order is stable
  /// and a sheikh from a previously chosen mosque never leaks in).
  static List<String> orderedSelection(List<Sheikh> sheikhs, Set<String> selectedIds) =>
      [for (final s in sheikhs) if (selectedIds.contains(s.id)) s.id];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return primary.withValues(alpha: isDark ? 0.28 : 0.16);
              }
              return isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : Colors.white.withValues(alpha: 0.72);
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return primary;
              }
              return textPrimary.withValues(alpha: 0.8);
            }),
            side: WidgetStatePropertyAll(
              BorderSide(color: primary.withValues(alpha: isDark ? 0.34 : 0.24)),
            ),
            textStyle: WidgetStatePropertyAll(
              AppTypography.font(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.person_outline, size: 17),
              label: Text('فردي'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.groups_outlined, size: 17),
              label: Text('جماعي'),
            ),
          ],
          selected: {isGroup},
          onSelectionChanged: (s) => onFormatChanged(s.first),
        ),
        const SizedBox(height: 12),
        if (!isGroup && singleChild != null) singleChild!,
        if (isGroup) _buildGroupList(isDark, primary, textPrimary),
      ],
    );
  }

  Widget _buildGroupList(bool isDark, Color primary, Color textPrimary) {
    final selectedCount = orderedSelection(sheikhs, selectedIds).length;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.08 : 0.045),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primary.withValues(alpha: isDark ? 0.30 : 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'الشيوخ المشاركون',
                    style: AppTypography.font(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: textPrimary,
                    ),
                  ),
                ),
                Text(
                  '$selectedCount',
                  style: AppTypography.font(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: selectedCount >= minGroupSize ? primary : Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
          if (sheikhs.length < minGroupSize)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Text(
                'لا يوجد شيوخ آخرون معتمدون في هذا المسجد',
                style: AppTypography.font(fontSize: 12, color: textSecondary),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 6),
                children: [
                  for (final s in sheikhs)
                    CheckboxListTile(
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: primary,
                      checkColor: Colors.white,
                      value: selectedIds.contains(s.id),
                      // The announcing sheikh is always part of their own lesson.
                      onChanged: s.id == lockedSheikhId
                          ? null
                          : (checked) {
                              final next = {...selectedIds};
                              checked == true ? next.add(s.id) : next.remove(s.id);
                              onSelectionChanged(next);
                            },
                      title: Text(
                        s.fullName,
                        style: AppTypography.font(
                          fontSize: 13.2,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      secondary: AppUserAvatar(
                        name: s.fullName,
                        imageUrl: s.profileImageUrl,
                        role: 'sheikh',
                        radius: 14,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Small "درس جماعي" badge for lesson cards.
class GroupLessonBadge extends StatelessWidget {
  const GroupLessonBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.groups_rounded, size: 14, color: primary),
          const SizedBox(width: 4),
          Text(
            'درس جماعي',
            style: AppTypography.font(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
        ],
      ),
    );
  }
}
