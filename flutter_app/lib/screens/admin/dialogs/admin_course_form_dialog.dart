import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminCourseFormDialog extends StatefulWidget {
  final Mosque mosque;
  final IntensiveCourse? course;
  final List<Sheikh> sheikhs;
  final List<Halaqa> halaqat;
  final List<Student> allStudents;

  const AdminCourseFormDialog({
    super.key,
    required this.mosque,
    this.course,
    required this.sheikhs,
    required this.halaqat,
    required this.allStudents,
  });

  static Future<void> show({
    required BuildContext context,
    required Mosque mosque,
    IntensiveCourse? course,
    required List<Sheikh> sheikhs,
    required List<Halaqa> halaqat,
    required List<Student> allStudents,
  }) {
    return showMihrabGlassSheet<void>(
      context: context,
      builder: (_) => AdminCourseFormDialog(
        mosque: mosque,
        course: course,
        sheikhs: sheikhs,
        halaqat: halaqat,
        allStudents: allStudents,
      ),
    );
  }

  static String getDayName(int day) {
    switch (day) {
      case 6:
        return 'السبت';
      case 7:
        return 'الأحد';
      case 1:
        return 'الإثنين';
      case 2:
        return 'الثلاثاء';
      case 3:
        return 'الأربعاء';
      case 4:
        return 'الخميس';
      case 5:
        return 'الجمعة';
      default:
        return '';
    }
  }

  @override
  State<AdminCourseFormDialog> createState() => _AdminCourseFormDialogState();
}

class _AdminCourseFormDialogState extends State<AdminCourseFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late final Set<int> _selectedDays;
  late bool _enrollAll;
  late final Set<String> _selectedStudentIds;
  String _studentFilter = '';
  late bool _countsTowardsQuran;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final c = widget.course;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _descCtrl = TextEditingController(text: c?.description ?? '');
    _startDate = c?.startDate ?? DateTime.now();
    _endDate = c?.endDate ?? DateTime.now().add(const Duration(days: 30));

    _startTime = const TimeOfDay(hour: 16, minute: 0);
    if (c?.startTime != null && c!.startTime!.contains(':')) {
      final parts = c.startTime!.split(':');
      _startTime = TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 16,
        minute: int.tryParse(parts[1]) ?? 0,
      );
    }

    _endTime = const TimeOfDay(hour: 18, minute: 0);
    if (c?.endTime != null && c!.endTime!.contains(':')) {
      final parts = c.endTime!.split(':');
      _endTime = TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 18,
        minute: int.tryParse(parts[1]) ?? 0,
      );
    }

    _selectedDays = c != null ? <int>{...c.daysOfWeek} : <int>{6, 1, 3};
    _enrollAll = c == null ? true : c.studentIds.isEmpty;
    _selectedStudentIds = c == null ? <String>{} : <String>{...c.studentIds};
    _countsTowardsQuran = c?.countsTowardsQuranProgress ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _save(BuildContext context) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'اسم الدورة مطلوب');
      return;
    }

    final data = context.read<DataService>();
    final sTimeStr =
        '${_startTime.hour.toString().padLeft(2, '0')}:${_startTime.minute.toString().padLeft(2, '0')}';
    final eTimeStr =
        '${_endTime.hour.toString().padLeft(2, '0')}:${_endTime.minute.toString().padLeft(2, '0')}';

    if (widget.course == null) {
      data.addIntensiveCourse(
        mosqueId: widget.mosque.id,
        name: name,
        description: _descCtrl.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        studentIds: _enrollAll ? [] : _selectedStudentIds.toList(),
        daysOfWeek: _selectedDays.toList()..sort(),
        startTime: sTimeStr,
        endTime: eTimeStr,
        countsTowardsQuranProgress: _countsTowardsQuran,
      );
    } else {
      final updated = IntensiveCourse(
        id: widget.course!.id,
        mosqueId: widget.course!.mosqueId,
        name: name,
        description: _descCtrl.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        sheikhIds: widget.course!.sheikhIds,
        halaqaIds: widget.course!.halaqaIds,
        studentIds: _enrollAll ? [] : _selectedStudentIds.toList(),
        daysOfWeek: _selectedDays.toList()..sort(),
        startTime: sTimeStr,
        endTime: eTimeStr,
        countsTowardsQuranProgress: _countsTowardsQuran,
        createdAt: widget.course!.createdAt,
      );
      data.updateIntensiveCourse(updated);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.course != null;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    Widget pickerButton({
      required IconData icon,
      required String label,
      required VoidCallback onPressed,
    }) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15, color: primary),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: AppTypography.font(
              fontSize: 12.2,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: primary.withValues(alpha: isDark ? 0.34 : 0.24)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        ),
      );
    }

    return MihrabGlassSheetContainer(
      title: isEdit ? 'تعديل الدورة' : 'إضافة دورة قرآنية استثنائية',
      icon: isEdit ? Icons.edit_outlined : Icons.workspace_premium_outlined,
      maxHeightFactor: 0.90,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'اسم الدورة *',
              hint: 'مثال: مخيم الهمة القرآني',
              prefixIcon: Icons.workspace_premium_outlined,
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'وصف مختصر (اختياري)',
              prefixIcon: Icons.notes_rounded,
            ),
          ),
          const SizedBox(height: 14),

          // فترة الدورة
          Text(
            'فترة الدورة',
            style: AppTypography.font(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: pickerButton(
                  icon: Icons.calendar_today_outlined,
                  label: 'من: ${_startDate.year}/${_startDate.month}/${_startDate.day}',
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _startDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null && mounted) {
                      setState(() {
                        _startDate = picked;
                        if (_endDate.isBefore(picked)) _endDate = picked;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: pickerButton(
                  icon: Icons.event_outlined,
                  label: 'إلى: ${_endDate.year}/${_endDate.month}/${_endDate.day}',
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,
                      firstDate: _startDate,
                      lastDate: DateTime(2035),
                    );
                    if (picked != null && mounted) {
                      setState(() => _endDate = picked);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // أوقات التسميع
          Text(
            'أوقات التسميع اليومية',
            style: AppTypography.font(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: pickerButton(
                  icon: Icons.access_time_rounded,
                  label: 'البدء: ${_startTime.format(context)}',
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _startTime,
                    );
                    if (picked != null && mounted) {
                      setState(() => _startTime = picked);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: pickerButton(
                  icon: Icons.access_time_filled_rounded,
                  label: 'الانتهاء: ${_endTime.format(context)}',
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _endTime,
                    );
                    if (picked != null && mounted) {
                      setState(() => _endTime = picked);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // أيام الأسبوع
          Text(
            'أيام الجلسات',
            style: AppTypography.font(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [6, 7, 1, 2, 3, 4, 5].map((d) {
              final isSelected = _selectedDays.contains(d);
              return FilterChip(
                label: Text(AdminCourseFormDialog.getDayName(d)),
                selected: isSelected,
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: isSelected
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? Colors.white : textPrimary,
                ),
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedDays.add(d);
                    } else if (_selectedDays.length > 1) {
                      _selectedDays.remove(d);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // الطلاب المشاركون
          Text(
            'المشاركون في الدورة',
            style: AppTypography.font(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('جميع الطلاب'),
                selected: _enrollAll,
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: _enrollAll
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: _enrollAll ? FontWeight.w800 : FontWeight.w600,
                  color: _enrollAll ? Colors.white : textPrimary,
                ),
                onSelected: (_) => setState(() => _enrollAll = true),
              ),
              ChoiceChip(
                label: Text('طلاب محددون (${_selectedStudentIds.length})'),
                selected: !_enrollAll,
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: !_enrollAll
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: !_enrollAll ? FontWeight.w800 : FontWeight.w600,
                  color: !_enrollAll ? Colors.white : textPrimary,
                ),
                onSelected: (_) => setState(() => _enrollAll = false),
              ),
            ],
          ),
          if (!_enrollAll) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.26 : 0.18),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          style: AppTypography.font(fontSize: 13, color: textPrimary),
                          decoration: adminInputDecoration(
                            context,
                            label: 'بحث باسم الطالب...',
                            prefixIcon: Icons.search_rounded,
                          ).copyWith(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          onChanged: (v) => setState(
                            () => _studentFilter = v.trim().toLowerCase(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (_selectedStudentIds.length ==
                                widget.allStudents.length) {
                              _selectedStudentIds.clear();
                            } else {
                              _selectedStudentIds.addAll(
                                widget.allStudents.map((s) => s.id),
                              );
                            }
                          });
                        },
                        child: Text(
                          _selectedStudentIds.length == widget.allStudents.length
                              ? 'إلغاء الكل'
                              : 'تحديد الكل',
                          style: AppTypography.font(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 160),
                    child: ListView(
                      shrinkWrap: true,
                      children: widget.allStudents
                          .where(
                            (s) =>
                                _studentFilter.isEmpty ||
                                s.fullName.toLowerCase().contains(_studentFilter),
                          )
                          .map((s) {
                            final checked = _selectedStudentIds.contains(s.id);
                            final halaqa = widget.halaqat.firstWhere(
                              (h) => h.id == s.halaqaId,
                              orElse: () =>
                                  Halaqa(id: '', mosqueId: '', name: ''),
                            );
                            return CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                s.fullName,
                                style: AppTypography.font(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                              subtitle: halaqa.name.isNotEmpty
                                  ? Text(
                                      halaqa.name,
                                      style: AppTypography.font(
                                        fontSize: 11.5,
                                        color: textSecondary,
                                      ),
                                    )
                                  : null,
                              value: checked,
                              activeColor: primary,
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _selectedStudentIds.add(s.id);
                                  } else {
                                    _selectedStudentIds.remove(s.id);
                                  }
                                });
                              },
                            );
                          })
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                primary.withValues(alpha: isDark ? 0.08 : 0.045),
                isDark ? AppColors.darkCard : Colors.white,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.25 : 0.16),
              ),
            ),
            child: SwitchListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              title: Text(
                'احتساب التسميع ضمن الـ 30 جزء الرسمية',
                style: AppTypography.font(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              subtitle: Text(
                'عند التعطيل تُحتسب نقاط تنافسية فقط',
                style: AppTypography.font(
                  fontSize: 11.5,
                  color: textSecondary,
                ),
              ),
              value: _countsTowardsQuran,
              activeThumbColor: primary,
              onChanged: (val) => setState(() => _countsTowardsQuran = val),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'إلغاء',
            style: AppTypography.font(
              fontSize: 13.5,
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
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          ),
          onPressed: () => _save(context),
          child: Text(
            isEdit ? 'حفظ التعديلات' : 'إنشاء الدورة',
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}
