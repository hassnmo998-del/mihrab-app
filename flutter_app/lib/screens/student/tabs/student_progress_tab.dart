import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/quran_data.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../dialogs/student_juz_modal.dart';

/// قسم «الحفظ والمناهج» للطالب وولي الأمر:
/// - ملخص عام هادئ للقرآن الكريم.
/// - شبكة الأجزاء الثلاثين المدمجة (6×5 على الهاتف) قابلة للنقر لعرض تفاصيل كل جزء من الأسفل.
/// - المناهج والمتون الإضافية (إن وجدت) ثم آخر جلسات التسميع.
class StudentProgressTab extends StatelessWidget {
  final Student student;
  final List<PointsLog> logs;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const StudentProgressTab({
    super.key,
    required this.student,
    required this.logs,
    required this.isDark,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final effectiveDark = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        effectiveDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = effectiveDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final completedColor = effectiveDark
        ? const Color(0xFF5EB892)
        : const Color(0xFF2D8561);
    final inProgressColor = effectiveDark
        ? const Color(0xFFD8AE62)
        : const Color(0xFFA6782A);

    final overallProg = data.getStudentOverallQuranProgress(student.id);
    final completedAjzaCount = (overallProg['completedAjza'] as int?) ?? 0;
    final totalMemorizedAyahs = (overallProg['memorizedAyahs'] as int?) ?? 0;
    final totalAyahs = (overallProg['totalAyahs'] as int?) ?? 6236;
    final overallProgressVal =
        ((overallProg['progress'] as double?) ?? 0.0).clamp(0.0, 1.0);
    final overallPct = (overallProgressVal * 100).toStringAsFixed(
      overallProgressVal == 0 || overallProgressVal == 1 ? 0 : 1,
    );

    final subjectProgresses = data.getAllStudentSubjectProgresses(student.id);
    final recentRecitations =
        logs.where((l) => l.category == 'memorization').take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'الحفظ والمناهج',
          onBack: onBack,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.syncWithSupabase(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 6, 16, bottomPadding + 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  // 1. بطاقة ملخص القرآن الكريم الهادئة
                  AdminCalmCard(
                    borderRadius: 18,
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'القرآن الكريم',
                                style: AppTypography.font(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: completedColor.withValues(
                                  alpha: effectiveDark ? 0.18 : 0.11,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: completedColor.withValues(
                                    alpha: effectiveDark ? 0.42 : 0.28,
                                  ),
                                ),
                              ),
                              child: Text(
                                '$overallPct%',
                                style: AppTypography.font(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: completedColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: overallProgressVal,
                            minHeight: 8,
                            backgroundColor: effectiveDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.07),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              completedColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            Text(
                              '$totalMemorizedAyahs من أصل $totalAyahs آية',
                              style: AppTypography.font(
                                fontSize: 12.4,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                            Text(
                              '$completedAjzaCount من 30 جزءاً',
                              style: AppTypography.font(
                                fontSize: 12.4,
                                fontWeight: FontWeight.w800,
                                color: completedColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 2. شبكة الأجزاء الثلاثين المدمجة
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      Text(
                        'الأجزاء الثلاثون',
                        style: AppTypography.font(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _LegendDot(
                            color: completedColor,
                            label: 'متقن',
                            textColor: textSecondary,
                          ),
                          const SizedBox(width: 10),
                          _LegendDot(
                            color: inProgressColor,
                            label: 'قيد الحفظ',
                            textColor: textSecondary,
                          ),
                          const SizedBox(width: 10),
                          _LegendDot(
                            color: textSecondary.withValues(alpha: 0.35),
                            label: 'لم يبدأ',
                            textColor: textSecondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final crossAxisCount =
                          constraints.maxWidth >= 560 ? 10 : 6;
                      return GridView.builder(
                        key: const ValueKey('studentAjzaGrid'),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 30,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.96,
                        ),
                        itemBuilder: (context, idx) {
                          final juzNumber = idx + 1;
                          final juzInfo = quranAjzaInfo[idx];
                          final juzProg = data.getStudentJuzProgress(
                            student.id,
                            juzNumber,
                          );
                          final count = (juzProg['memorizedAyahs'] as int?) ?? 0;
                          final prog =
                              ((juzProg['progress'] as double?) ?? 0.0)
                                  .clamp(0.0, 1.0);
                          final isComp =
                              (juzProg['isCompleted'] as bool?) ?? false;
                          final inProg = !isComp && count > 0;

                          final baseSurface =
                              effectiveDark ? AppColors.darkCard : Colors.white;
                          final Color tileFill;
                          final Color tileBorder;
                          final Color numberColor;

                          if (isComp) {
                            tileFill = Color.alphaBlend(
                              completedColor.withValues(
                                alpha: effectiveDark ? 0.22 : 0.14,
                              ),
                              baseSurface,
                            );
                            tileBorder = completedColor.withValues(
                              alpha: effectiveDark ? 0.55 : 0.42,
                            );
                            numberColor = completedColor;
                          } else if (inProg) {
                            tileFill = Color.alphaBlend(
                              inProgressColor.withValues(
                                alpha: effectiveDark ? 0.20 : 0.13,
                              ),
                              baseSurface,
                            );
                            tileBorder = inProgressColor.withValues(
                              alpha: effectiveDark ? 0.52 : 0.40,
                            );
                            numberColor = inProgressColor;
                          } else {
                            tileFill = Color.alphaBlend(
                              primary.withValues(
                                alpha: effectiveDark ? 0.05 : 0.03,
                              ),
                              baseSurface,
                            );
                            tileBorder = primary.withValues(
                              alpha: effectiveDark ? 0.20 : 0.14,
                            );
                            numberColor = textSecondary;
                          }

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              key: ValueKey('studentJuzTile_$juzNumber'),
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => showStudentJuzModal(
                                context,
                                juzNumber,
                                juzInfo,
                                juzProg,
                                effectiveDark,
                              ),
                              child: Ink(
                                decoration: BoxDecoration(
                                  color: tileFill,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: tileBorder,
                                    width: isComp || inProg ? 1.2 : 0.9,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 5,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '$juzNumber',
                                          style: AppTypography.font(
                                            fontSize: 14.5,
                                            fontWeight: isComp || inProg
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: numberColor,
                                          ),
                                        ),
                                      ),
                                      if (isComp) ...[
                                        const SizedBox(height: 2),
                                        Icon(
                                          Icons.check_rounded,
                                          size: 12,
                                          color: completedColor,
                                        ),
                                      ] else if (inProg) ...[
                                        const SizedBox(height: 4),
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(3),
                                          child: LinearProgressIndicator(
                                            value: prog,
                                            minHeight: 3.5,
                                            backgroundColor: inProgressColor
                                                .withValues(alpha: 0.18),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              inProgressColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),

                  // 3. المناهج والمتون الإضافية (إن وجدت)
                  if (subjectProgresses.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      'المناهج والمتون',
                      style: AppTypography.font(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (int i = 0; i < subjectProgresses.length; i++) ...[
                      if (i > 0) const SizedBox(height: 9),
                      _SubjectTrackCard(
                        sp: subjectProgresses[i],
                        isDark: effectiveDark,
                        completedColor: completedColor,
                        inProgressColor: inProgressColor,
                      ),
                    ],
                  ],

                  // 4. آخر جلسات التسميع
                  const SizedBox(height: 22),
                  Text(
                    'آخر جلسات التسميع',
                    style: AppTypography.font(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (recentRecitations.isEmpty)
                    AdminCalmCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 22,
                      ),
                      child: Center(
                        child: Text(
                          'لم يُسجَّل تسميع بعد',
                          style: AppTypography.font(
                            fontSize: 13.2,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    MihrabResponsiveGrid(
                      maxColumns: 2,
                      twoColAt: 680,
                      horizontalGap: 10,
                      verticalGap: 8,
                      children: [
                        for (final log in recentRecitations)
                          _RecitationLogCard(
                            log: log,
                            isDark: effectiveDark,
                            accent: inProgressColor,
                          ),
                      ],
                    ),
                ],
              ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final Color textColor;

  const _LegendDot({
    required this.color,
    required this.label,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTypography.font(
            fontSize: 11.2,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

class _SubjectTrackCard extends StatelessWidget {
  final Map<String, dynamic> sp;
  final bool isDark;
  final Color completedColor;
  final Color inProgressColor;

  const _SubjectTrackCard({
    required this.sp,
    required this.isDark,
    required this.completedColor,
    required this.inProgressColor,
  });

  @override
  Widget build(BuildContext context) {
    final track = sp['track'] as RecitationTrack;
    final uniqueUnits = (sp['uniqueUnitsCount'] as int?) ?? 0;
    final totalUnits = (sp['totalUnits'] as int?) ?? 1;
    final unitLabel = (sp['unitLabel'] as String?) ?? '';
    final progress = ((sp['progress'] as double?) ?? 0.0).clamp(0.0, 1.0);
    final isCompleted = (sp['isCompleted'] as bool?) ?? false;
    final pct = (progress * 100)
        .toStringAsFixed(progress == 0 || progress == 1 ? 0 : 1);

    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final accent = isCompleted ? completedColor : inProgressColor;

    return AdminCalmCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  track.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.11),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isCompleted ? 'مكتمل' : '$pct%',
                  style: AppTypography.font(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'أنجز $uniqueUnits من $totalUnits $unitLabel',
            style: AppTypography.font(
              fontSize: 12.2,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.07),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecitationLogCard extends StatelessWidget {
  final PointsLog log;
  final bool isDark;
  final Color accent;

  const _RecitationLogCard({
    required this.log,
    required this.isDark,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dateFormatted = DateFormat('yyyy/MM/dd • hh:mm a').format(log.createdAt);

    return AdminCalmCard(
      borderRadius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.reason,
                  style: AppTypography.font(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  dateFormatted,
                  style: AppTypography.font(
                    fontSize: 11.5,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '+${log.points} نقطة',
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
