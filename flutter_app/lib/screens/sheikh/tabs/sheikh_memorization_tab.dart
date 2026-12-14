import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/profile_image.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../widgets/sheikh_quran_recitation_inputs.dart';
import '../widgets/sheikh_today_recitations_card.dart';

class SheikhMemorizationTab extends StatefulWidget {
  final Sheikh sheikh;
  final List<Student> students;
  final List<Halaqa> halaqat;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;
  final String? initialTrackId;

  const SheikhMemorizationTab({
    super.key,
    required this.sheikh,
    required this.students,
    required this.halaqat,
    required this.isDark,
    this.onBack,
    this.bottomPadding = 20,
    this.initialTrackId,
  });

  @override
  State<SheikhMemorizationTab> createState() => _SheikhMemorizationTabState();
}

class _SheikhMemorizationTabState extends State<SheikhMemorizationTab> {
  String? _selectedStudentId;
  String? _selectedCourseId;
  String? _selectedRecitationTrackId;
  bool _pendingInitialTrackInit = false;

  final TextEditingController _trackFromCtrl = TextEditingController(text: '1');
  final TextEditingController _trackToCtrl = TextEditingController(text: '1');
  final TextEditingController _trackPointsCtrl =
      TextEditingController(text: '10');
  final TextEditingController _trackNotesCtrl = TextEditingController();
  bool _trackCountsTowardsStatistics = true;

  @override
  void initState() {
    super.initState();
    if (widget.students.isNotEmpty) {
      _selectedStudentId = widget.students.first.id;
    }
    if (widget.initialTrackId != null) {
      _selectedRecitationTrackId = widget.initialTrackId;
      _pendingInitialTrackInit = true;
    }
  }

  @override
  void didUpdateWidget(covariant SheikhMemorizationTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTrackId != oldWidget.initialTrackId &&
        widget.initialTrackId != null) {
      _selectedRecitationTrackId = widget.initialTrackId;
      _pendingInitialTrackInit = true;
    }
  }

  @override
  void dispose() {
    _trackFromCtrl.dispose();
    _trackToCtrl.dispose();
    _trackPointsCtrl.dispose();
    _trackNotesCtrl.dispose();
    super.dispose();
  }

  Widget _buildStudentAvatar(
    BuildContext context,
    Student s, {
    double radius = 13,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    final provider = ProfileImage.provider(s.profileImageUrl, radius: radius);
    final firstLetter =
        s.fullName.trim().isNotEmpty ? s.fullName.trim().substring(0, 1) : 'ط';

    return CircleAvatar(
      radius: radius,
      backgroundColor: primary.withValues(alpha: 0.15),
      foregroundImage: provider,
      onForegroundImageError: provider == null ? null : (_, __) {},
      child: Text(
        firstLetter,
        style: AppTypography.font(
          fontSize: radius * 0.9,
          fontWeight: FontWeight.w800,
          color: primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (widget.students.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: 'التسميع',
            onBack: widget.onBack,
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'أضف طلاباً في الحلقة أولاً لتفعيل التسميع',
                  textAlign: TextAlign.center,
                  style: AppTypography.font(
                    fontSize: 14,
                    color: textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (_selectedStudentId == null ||
        !widget.students.any((s) => s.id == _selectedStudentId)) {
      _selectedStudentId = widget.students.first.id;
    }

    final selectedStudent =
        widget.students.where((s) => s.id == _selectedStudentId).firstOrNull ??
            widget.students.first;
    final currentHalaqaId = selectedStudent.halaqaId;
    final timingDetection = data.detectSessionTimingMode(
      halaqaId: currentHalaqaId,
      studentId: selectedStudent.id,
    );
    final isCourseTiming = timingDetection['mode'] == 'course';
    final isHalaqaTiming = timingDetection['mode'] == 'normal';
    final timingCourse = timingDetection['course'] as IntensiveCourse?;

    final todayRecitations =
        data.getTodayMemorizations(sheikhId: widget.sheikh.id);
    final intensiveCourses =
        data.getIntensiveCourses(sheikhId: widget.sheikh.id);
    if (_selectedCourseId != null &&
        !intensiveCourses.any((c) => c.id == _selectedCourseId)) {
      _selectedCourseId = null;
    }
    final selectedCourse =
        intensiveCourses.where((c) => c.id == _selectedCourseId).firstOrNull;

    final recitationTracks = data.getRecitationTracks(
      mosqueId: widget.sheikh.mosqueId,
      halaqaId: currentHalaqaId,
    );
    final customTracks =
        recitationTracks.where((t) => !t.isDefaultQuran).toList();

    if (_selectedRecitationTrackId != null) {
      final match = customTracks
          .where((t) => t.id == _selectedRecitationTrackId)
          .firstOrNull;
      if (match == null) {
        _selectedRecitationTrackId = null;
        _pendingInitialTrackInit = false;
      } else if (_pendingInitialTrackInit) {
        _pendingInitialTrackInit = false;
        _trackFromCtrl.text = '1';
        _trackToCtrl.text = '1';
        _trackPointsCtrl.text = match.pointsPerUnit.toString();
      }
    }
    final selectedTrack = customTracks
        .where((t) => t.id == _selectedRecitationTrackId)
        .firstOrNull;

    final sessionIcon = isCourseTiming
        ? Icons.stars_rounded
        : (isHalaqaTiming ? Icons.mosque_outlined : Icons.schedule_rounded);
    final sessionLabel = isCourseTiming
        ? 'جلسة دورة استثنائية'
        : (isHalaqaTiming ? 'جلسة الحلقة الاعتيادية' : 'جلسة وقت إضافي');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'التسميع',
          onBack: widget.onBack,
          bottomRow: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    sessionIcon,
                    size: 14.5,
                    color: primary.withValues(alpha: isDark ? 0.85 : 0.78),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    sessionLabel,
                    style: AppTypography.font(
                      fontSize: 12.6,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
              if (isCourseTiming &&
                  timingCourse != null &&
                  _selectedCourseId != timingCourse.id)
                AdminHeaderActionPill(
                  label: 'تفعيل الدورة',
                  icon: Icons.bolt_rounded,
                  filled: true,
                  onTap: () =>
                      setState(() => _selectedCourseId = timingCourse.id),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => data.syncWithSupabase(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                widget.bottomPadding + 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // بطاقة 1: الطالب والمنهج والمسار
                      AdminCalmCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isWide = constraints.maxWidth >= 600;
                                final studentField =
                                    DropdownButtonFormField<String>(
                                  initialValue: _selectedStudentId,
                                  isExpanded: true,
                                  decoration: adminInputDecoration(
                                    context,
                                    label: 'الطالب',
                                  ),
                                  selectedItemBuilder: (context) {
                                    return widget.students.map((s) {
                                      return Row(
                                        children: [
                                          _buildStudentAvatar(context, s),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Text(
                                              s.fullName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.font(
                                                fontSize: 13.8,
                                                fontWeight: FontWeight.w800,
                                                color: textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    }).toList();
                                  },
                                  items: widget.students
                                      .map(
                                        (s) => DropdownMenuItem(
                                          value: s.id,
                                          child: Row(
                                            children: [
                                              _buildStudentAvatar(context, s),
                                              const SizedBox(width: 9),
                                              Expanded(
                                                child: Text(
                                                  s.fullName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTypography.font(
                                                    fontSize: 13.5,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) =>
                                      setState(() => _selectedStudentId = val),
                                );

                                final trackField =
                                    DropdownButtonFormField<String?>(
                                  initialValue: _selectedRecitationTrackId,
                                  isExpanded: true,
                                  style: AppTypography.font(
                                    fontSize: 13.6,
                                    color: textPrimary,
                                  ),
                                  decoration: adminInputDecoration(
                                    context,
                                    label: 'المادة / المنهج',
                                    prefixIcon: Icons.menu_book_outlined,
                                  ),
                                  items: [
                                    DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text(
                                        'القرآن الكريم (30 جزءاً)',
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    ...customTracks.map(
                                      (t) => DropdownMenuItem<String?>(
                                        value: t.id,
                                        child: Text(
                                          '${t.title} (${t.totalUnits} ${t.unitLabel})',
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.font(
                                            fontSize: 13.5,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedRecitationTrackId = val;
                                      if (val != null) {
                                        final trk = customTracks
                                            .where((t) => t.id == val)
                                            .firstOrNull;
                                        if (trk != null) {
                                          _trackFromCtrl.text = '1';
                                          _trackToCtrl.text = '1';
                                          _trackPointsCtrl.text =
                                              trk.pointsPerUnit.toString();
                                        }
                                      }
                                    });
                                  },
                                );

                                if (isWide) {
                                  return Row(
                                    children: [
                                      Expanded(child: studentField),
                                      const SizedBox(width: 10),
                                      Expanded(child: trackField),
                                    ],
                                  );
                                }
                                return Column(
                                  children: [
                                    studentField,
                                    const SizedBox(height: 10),
                                    trackField,
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String?>(
                              initialValue: _selectedCourseId,
                              isExpanded: true,
                              style: AppTypography.font(
                                fontSize: 13.5,
                                color: textPrimary,
                              ),
                              decoration: adminInputDecoration(
                                context,
                                label: 'المسار / الدورة',
                                prefixIcon: Icons.school_outlined,
                              ),
                              items: [
                                DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text(
                                    'جلسة الحلقة الاعتيادية',
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 13.4,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                ...intensiveCourses.map(
                                  (c) => DropdownMenuItem<String?>(
                                    value: c.id,
                                    child: Text(
                                      'دورة: ${c.name}${c.countsTowardsQuranProgress ? "" : " (خارج خطة المصحف)"}',
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 13.4,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (val) =>
                                  setState(() => _selectedCourseId = val),
                            ),
                            if (selectedCourse != null &&
                                !selectedCourse.countsTowardsQuranProgress) ...[
                              const SizedBox(height: 8),
                              Text(
                                'دورة استثنائية: تُمنح نقاطها خارج تقدم ختمة المصحف',
                                style: AppTypography.font(
                                  fontSize: 11.8,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.amber.shade800,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // بطاقة 2: مدخلات القرآن أو المنهج المخصص
                      AdminCalmCard(
                        padding: const EdgeInsets.all(14),
                        child: _selectedRecitationTrackId == null
                            ? SheikhQuranRecitationInputs(
                                selectedStudent: selectedStudent,
                                sheikh: widget.sheikh,
                                selectedCourseId: _selectedCourseId,
                                onRecitationSaved: () => setState(() {}),
                              )
                            : _buildCustomTrackInputs(
                                context: context,
                                data: data,
                                selectedStudent: selectedStudent,
                                selectedTrack: selectedTrack,
                                isDark: isDark,
                                primary: primary,
                                textPrimary: textPrimary,
                              ),
                      ),
                      const SizedBox(height: 12),

                      // بطاقة 3: تسميعات اليوم
                      SheikhTodayRecitationsCard(
                        todayRecitations: todayRecitations,
                        students: widget.students,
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

  Widget _buildCustomTrackInputs({
    required BuildContext context,
    required DataService data,
    required Student selectedStudent,
    required RecitationTrack? selectedTrack,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
  }) {
    if (selectedTrack == null) return const SizedBox.shrink();

    void recalcTrackPoints() {
      final from = int.tryParse(_trackFromCtrl.text) ?? 1;
      final to = int.tryParse(_trackToCtrl.text) ?? from;
      if (to >= from) {
        _trackPointsCtrl.text =
            ((to - from + 1) * selectedTrack.pointsPerUnit).toString();
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                selectedTrack.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.font(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: isDark ? 0.18 : 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${selectedTrack.totalUnits} ${selectedTrack.unitLabel}',
                style: AppTypography.font(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w800,
                  color: AppColors.goldDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _trackFromCtrl,
                keyboardType: TextInputType.number,
                style: AppTypography.font(fontSize: 14, color: textPrimary),
                decoration: adminInputDecoration(
                  context,
                  label: 'من ${selectedTrack.unitLabel}',
                ),
                onChanged: (_) => recalcTrackPoints(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _trackToCtrl,
                keyboardType: TextInputType.number,
                style: AppTypography.font(fontSize: 14, color: textPrimary),
                decoration: adminInputDecoration(
                  context,
                  label: 'إلى ${selectedTrack.unitLabel}',
                ),
                onChanged: (_) => recalcTrackPoints(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _trackPointsCtrl,
          keyboardType: TextInputType.number,
          style: AppTypography.font(fontSize: 14, color: textPrimary),
          decoration: adminInputDecoration(
            context,
            label: 'النقاط المستحقة',
            prefixIcon: Icons.stars_rounded,
            prefixIconColor: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _trackNotesCtrl,
          style: AppTypography.font(fontSize: 13.8, color: textPrimary),
          decoration: adminInputDecoration(
            context,
            label: 'ملاحظات (اختياري)',
            hint: 'مثال: حفظ متقن ومتميز',
            prefixIcon: Icons.edit_note_rounded,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _trackCountsTowardsStatistics
                ? primary.withValues(alpha: isDark ? 0.12 : 0.06)
                : Colors.amber.withValues(alpha: isDark ? 0.12 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _trackCountsTowardsStatistics
                  ? primary.withValues(alpha: isDark ? 0.34 : 0.24)
                  : Colors.amber.shade600.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _trackCountsTowardsStatistics
                      ? 'يُحتسب في الإحصائيات والترتيب'
                      : 'سجل خاص (خارج الإحصائيات)',
                  style: AppTypography.font(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              Switch(
                value: _trackCountsTowardsStatistics,
                activeThumbColor: Colors.white,
                activeTrackColor: primary,
                inactiveThumbColor: isDark ? Colors.white70 : Colors.white,
                inactiveTrackColor: isDark
                    ? Colors.white.withValues(alpha: 0.20)
                    : Colors.black.withValues(alpha: 0.18),
                trackOutlineColor:
                    const WidgetStatePropertyAll(Colors.transparent),
                onChanged: (val) =>
                    setState(() => _trackCountsTowardsStatistics = val),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              final fromUnit =
                  (int.tryParse(_trackFromCtrl.text.trim()) ?? 1)
                      .clamp(1, selectedTrack.totalUnits);
              final toUnit =
                  (int.tryParse(_trackToCtrl.text.trim()) ?? fromUnit)
                      .clamp(fromUnit, selectedTrack.totalUnits);
              final pts = int.tryParse(_trackPointsCtrl.text.trim()) ??
                  ((toUnit - fromUnit + 1) * selectedTrack.pointsPerUnit);

              data.recordSubjectRecitation(
                trackId: selectedTrack.id,
                trackName: selectedTrack.name,
                studentId: selectedStudent.id,
                halaqaId: selectedStudent.halaqaId,
                sheikhId: widget.sheikh.id,
                fromUnit: fromUnit,
                toUnit: toUnit,
                pointsEarned: pts,
                notes: _trackNotesCtrl.text.trim(),
                countsTowardsStatistics: _trackCountsTowardsStatistics,
              );

              _trackNotesCtrl.clear();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _trackCountsTowardsStatistics
                        ? 'تم تسجيل تسميع (${selectedTrack.title}) ورصد +$pts نقطة'
                        : 'تم حفظ التسميع في السجل الخاص',
                  ),
                  backgroundColor: primary,
                ),
              );
              setState(() {});
            },
            icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
            label: Text(
              'حفظ تسميع ${selectedTrack.title} ورصد النقاط',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          ),
        ),
      ],
    );
  }
}
