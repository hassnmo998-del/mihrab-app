import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/widgets.dart';
import '../../../services/data_service.dart';

/// تبويب «ترتيب الطالب» في شاشة الطالب/الأب:
/// - يعرض الترتيب العام للمسجد بالنقاط (وتدخل فيه نقاط المبادرات إن كانت مفعّلة).
/// - عند وجود مبادرات في المسجد، يتيح الفلترة لعرض تصنيف كل مبادرة بحسب الحضور.
class StudentRankingsTab extends StatefulWidget {
  final Student student;
  final bool isDark;

  const StudentRankingsTab({
    super.key,
    required this.student,
    this.isDark = false,
  });

  @override
  State<StudentRankingsTab> createState() => _StudentRankingsTabState();
}

class _StudentRankingsTabState extends State<StudentRankingsTab> {
  String _selectedScope = 'general'; // 'general' أو معرّف المبادرة

  @override
  void didUpdateWidget(covariant StudentRankingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.student.id != widget.student.id) {
      _selectedScope = 'general';
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final initiatives = data.getInitiatives(mosqueId: widget.student.mosqueId);
    if (_selectedScope != 'general' &&
        !initiatives.any((i) => i.id == _selectedScope)) {
      _selectedScope = 'general';
    }
    final selectedInitiative = _selectedScope == 'general'
        ? null
        : initiatives.where((i) => i.id == _selectedScope).firstOrNull;

    // فرع المسجد هو المرجع: طالبة سُجّلت سابقاً بقيمة 'male' كانت سترى ترتيب الرجال
    final rankings = selectedInitiative == null
        ? data.getRankings(
            mosqueId: widget.student.mosqueId,
            gender: data.branchOfMosque(widget.student.mosqueId),
          )
        : data.getInitiativeRankings(initiativeId: selectedInitiative.id);

    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDarkTheme ? Colors.white12 : Colors.black12;

    final myRankIndex = rankings.indexWhere((item) {
      final st = item['student'] as Student;
      return st.id == widget.student.id;
    });
    final myRankNumber = myRankIndex != -1 ? (myRankIndex + 1) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (initiatives.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              key: ValueKey('std_rank_scope_${widget.student.id}_$_selectedScope'),
              initialValue: _selectedScope,
              decoration: InputDecoration(
                labelText: 'نوع الترتيب',
                prefixIcon: Icon(
                  selectedInitiative == null
                      ? Icons.emoji_events_outlined
                      : Icons.flag_rounded,
                  size: 20,
                  color: AppColors.goldDark,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              items: [
                DropdownMenuItem(
                  value: 'general',
                  child: Text(
                    '⭐ الترتيب العام للمسجد (بالنقاط)',
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleBold(context, fontSize: 13),
                  ),
                ),
                ...initiatives.map((init) => DropdownMenuItem(
                      value: init.id,
                      child: Text(
                        '🚩 مبادرة: ${init.name} (بالحضور)',
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyRegular(context, fontSize: 13),
                      ),
                    )),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _selectedScope = v);
              },
            ),
          ),
          const SizedBox(height: 6),
        ],

        // Header Row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                selectedInitiative == null
                    ? 'لوحة الشرف وترتيب الطلاب (${rankings.length})'
                    : 'ترتيب مبادرة: ${selectedInitiative.name} (${rankings.length})',
                style: AppTypography.verveHeaderTitle(context),
              ),
              if (myRankNumber != null)
                UnifiedBadge(
                  label: 'ترتيبك الحالي: المركز #$myRankNumber 🌟',
                  backgroundColor: AppColors.gold.withValues(alpha: 0.15),
                  textColor: AppColors.goldDark,
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),

        // Verve Minimal Note
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            selectedInitiative == null
                ? 'سلم الترتيب التنافسي المعتمد في المسجد وفق مجموع ما اكتسبه الطالب من نقاط التسميع والالتزام والمبادرات. استبدال النقاط بجائزة لا يُنقص الترتيب.'
                : 'تصنيف خاص بهذه المبادرة يعتمد على عدد أيام الحضور فيها (الحضور الكامل = 1 والمتأخر = 0.5).',
            style: AppTypography.verveSubtitle(context),
          ),
        ),
        const SizedBox(height: 12),

        // Verve Open Rankings List
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: rankings.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.2,
                      ),
                      Center(
                        child: Text(
                          'لا توجد تصنيفات مسجلة حالياً',
                          style: AppTypography.verveSubtitle(context),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: rankings.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, thickness: 0.8, color: dividerColor),
                    itemBuilder: (context, idx) {
                      final item = rankings[idx];
                      final st = item['student'] as Student;
                      final rank = item['rank'] as int;
                      final isCurrent = st.id == widget.student.id;

                      final String badgeLabel;
                      if (selectedInitiative == null) {
                        final score = item['score'] as int;
                        badgeLabel = '$score نقطة 🪙';
                      } else {
                        final present = item['present'] as int;
                        final late = item['late'] as int;
                        badgeLabel =
                            late > 0 ? '$present حضور • $late متأخر' : '$present حضور';
                      }

                      Color? rankColor;
                      if (rank == 1) {
                        rankColor = const Color(0xFFD97706);
                      } else if (rank == 2) {
                        rankColor = const Color(0xFF64748B);
                      } else if (rank == 3) {
                        rankColor = const Color(0xFFB45309);
                      }

                      final rankStr = rank.toString().padLeft(2, '0');

                      return Container(
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? AppColors.terracottaPrimary.withValues(
                                  alpha: isDarkTheme ? 0.12 : 0.06,
                                )
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 12,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 48,
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      rankStr,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.clip,
                                      style: AppTypography.verveNumber(context)
                                          .copyWith(
                                            color: rankColor ??
                                                (isCurrent
                                                    ? AppColors.terracottaPrimary
                                                    : null),
                                            fontWeight: rank <= 3
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                          ),
                                    ),
                                  ),
                                  if (rank <= 3) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.emoji_events_rounded,
                                      size: 14,
                                      color: rankColor,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 6,
                                    runSpacing: 2,
                                    children: [
                                      Text(
                                        st.fullName,
                                        style: AppTypography.verveTitle(context)
                                            .copyWith(
                                              fontWeight: isCurrent
                                                  ? FontWeight.bold
                                                  : FontWeight.w600,
                                              color: isCurrent
                                                  ? AppColors.terracottaPrimary
                                                  : null,
                                            ),
                                      ),
                                      if (isCurrent)
                                        UnifiedBadge(
                                          label: 'أنت ✨',
                                          backgroundColor: AppColors
                                              .terracottaPrimary
                                              .withValues(alpha: 0.15),
                                          textColor: AppColors.terracottaPrimary,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${item['mosqueName']} • ${item['halaqaName']}',
                                    style: AppTypography.verveSubtitle(context),
                                  ),
                                ],
                              ),
                            ),
                            UnifiedBadge(
                              label: badgeLabel,
                              backgroundColor: rank <= 3
                                  ? AppColors.gold.withValues(alpha: 0.15)
                                  : (isDarkTheme
                                      ? Colors.white10
                                      : const Color(0xFFF1F5F9)),
                              textColor: rank <= 3
                                  ? AppColors.goldDark
                                  : (isDarkTheme
                                      ? Colors.white70
                                      : AppColors.obsidianEspresso),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
