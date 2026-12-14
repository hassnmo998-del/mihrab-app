import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

void showSheikhTripFormDialog(
  BuildContext context,
  DataService data,
  Sheikh currentSheikh,
  List<Student> students,
  List<Halaqa> halaqat,
  List<Sheikh> allSheikhs, {
  Trip? trip,
  VoidCallback? onSaved,
}) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    showMihrabGlassSheet<void>(
      context: context,
      builder: (_) => _TripFormSheet(
        data: data,
        currentSheikh: currentSheikh,
        students: students,
        halaqat: halaqat,
        allSheikhs: allSheikhs,
        trip: trip,
        onSaved: onSaved,
      ),
    );
  });
}

class _TripFormSheet extends StatefulWidget {
  final DataService data;
  final Sheikh currentSheikh;
  final List<Student> students;
  final List<Halaqa> halaqat;
  final List<Sheikh> allSheikhs;
  final Trip? trip;
  final VoidCallback? onSaved;

  const _TripFormSheet({
    required this.data,
    required this.currentSheikh,
    required this.students,
    required this.halaqat,
    required this.allSheikhs,
    this.trip,
    this.onSaved,
  });

  @override
  State<_TripFormSheet> createState() => _TripFormSheetState();
}

class _TripFormSheetState extends State<_TripFormSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _destinationCtrl;
  late final TextEditingController _meetingTimeCtrl;
  late final TextEditingController _requirementsCtrl;
  late final TextEditingController _leaderPhoneCtrl;
  late DateTime _tripDate;

  late final Map<String, Sheikh> _sheikhMap;
  late final List<Sheikh> _effectiveSheikhs;
  String? _selectedLeaderId;
  late String _targetMode;
  late final Set<String> _targetedStudentIds;
  late final Set<String> _targetedHalaqaIds;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final trip = widget.trip;
    _titleCtrl = TextEditingController(text: trip?.title ?? '');
    _destinationCtrl = TextEditingController(text: trip?.destination ?? '');
    _tripDate = trip?.tripDate ?? DateTime.now().add(const Duration(days: 7));
    _meetingTimeCtrl = TextEditingController(
      text: trip?.meetingTime ?? 'الساعة 8:00 صباحاً أمام المسجد',
    );
    _requirementsCtrl = TextEditingController(
      text: trip?.requiredItems ?? 'قبعة شمس، وجبة خفيفة، مطرة ماء',
    );

    _sheikhMap = {widget.currentSheikh.id: widget.currentSheikh};
    for (final s in widget.allSheikhs) {
      _sheikhMap[s.id] = s;
    }
    _effectiveSheikhs = _sheikhMap.values.toList();

    if (trip?.leaderName != null &&
        _effectiveSheikhs.any((s) => s.fullName == trip!.leaderName)) {
      _selectedLeaderId =
          _effectiveSheikhs.firstWhere((s) => s.fullName == trip!.leaderName).id;
    } else if (_sheikhMap.containsKey(widget.currentSheikh.id)) {
      _selectedLeaderId = widget.currentSheikh.id;
    } else if (_effectiveSheikhs.isNotEmpty) {
      _selectedLeaderId = _effectiveSheikhs.first.id;
    }

    _leaderPhoneCtrl = TextEditingController(
      text: trip?.leaderPhone ??
          (_selectedLeaderId != null ? _sheikhMap[_selectedLeaderId]?.phone : null) ??
          widget.currentSheikh.phone ??
          '',
    );

    _targetMode =
        (trip?.targetHalaqaIds.isNotEmpty ?? false) ? 'halaqat' : 'students';
    _targetedStudentIds = Set<String>.from(trip?.targetStudentIds ?? []);
    _targetedHalaqaIds = Set<String>.from(trip?.targetHalaqaIds ?? []);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _destinationCtrl.dispose();
    _meetingTimeCtrl.dispose();
    _requirementsCtrl.dispose();
    _leaderPhoneCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleCtrl.text.trim();
    final destination = _destinationCtrl.text.trim();
    if (title.isEmpty || destination.isEmpty) {
      setState(() => _errorText = 'يرجى كتابة عنوان ووجهة الرحلة');
      return;
    }

    final leader = widget.allSheikhs.firstWhere(
      (s) => s.id == _selectedLeaderId,
      orElse: () => widget.currentSheikh,
    );
    final description =
        'المشرف: ${leader.fullName} - هاتف: ${leader.phone ?? ""}';
    final primary = Theme.of(context).colorScheme.primary;
    final messenger = ScaffoldMessenger.of(context);

    if (widget.trip == null) {
      widget.data.addTrip(
        mosqueId: widget.currentSheikh.mosqueId,
        title: title,
        destination: destination,
        tripDate: _tripDate,
        meetingTime: _meetingTimeCtrl.text.trim(),
        deadlineDate: _tripDate,
        targetHalaqaIds:
            _targetMode == 'halaqat' ? _targetedHalaqaIds.toList() : [],
        targetStudentIds:
            _targetMode == 'students' ? _targetedStudentIds.toList() : [],
        requiredItems: _requirementsCtrl.text.trim(),
        description: description,
      );
    } else {
      widget.data.updateTrip(
        widget.trip!.copyWith(
          title: title,
          destination: destination,
          tripDate: _tripDate,
          meetingTime: _meetingTimeCtrl.text.trim(),
          deadlineDate: _tripDate,
          targetHalaqaIds:
              _targetMode == 'halaqat' ? _targetedHalaqaIds.toList() : [],
          targetStudentIds:
              _targetMode == 'students' ? _targetedStudentIds.toList() : [],
          requiredItems: _requirementsCtrl.text.trim(),
          description: description,
        ),
      );
    }

    Navigator.of(context).pop();
    widget.onSaved?.call();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          widget.trip == null ? 'تم إنشاء الرحلة بنجاح' : 'تم تعديل بيانات الرحلة',
          style: AppTypography.font(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final isEdit = widget.trip != null;

    return MihrabGlassSheetContainer(
      title: isEdit ? 'تعديل الرحلة' : 'تنظيم رحلة أو نشاط جديد',
      icon: isEdit ? Icons.edit_outlined : Icons.directions_bus_outlined,
      maxHeightFactor: 0.90,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'عنوان الرحلة أو النشاط *',
              hint: 'مثال: رحلة المسجد الترفيهية',
              prefixIcon: Icons.directions_bus_outlined,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _destinationCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'الوجهة *',
              hint: 'مثال: حديقة المسجد العامة',
              prefixIcon: Icons.place_outlined,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                primary.withValues(alpha: isDark ? 0.08 : 0.045),
                isDark ? AppColors.darkCard : Colors.white,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.28 : 0.18),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined, size: 18, color: primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تاريخ الرحلة',
                        style: AppTypography.font(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textSecondary,
                        ),
                      ),
                      Text(
                        DateFormat('yyyy/MM/dd (EEEE)', 'ar').format(_tripDate),
                        style: AppTypography.font(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _tripDate,
                      firstDate:
                          DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _tripDate = picked);
                    }
                  },
                  child: Text(
                    'تغيير',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _meetingTimeCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'وقت ومكان التجمع *',
              prefixIcon: Icons.schedule_rounded,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _requirementsCtrl,
            maxLines: 2,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'ما يلزم إحضاره مع الطالب',
              prefixIcon: Icons.backpack_outlined,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _effectiveSheikhs.any((s) => s.id == _selectedLeaderId)
                ? _selectedLeaderId
                : null,
            isExpanded: true,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(
              context,
              label: 'المشرف المسؤول *',
              prefixIcon: Icons.person_outline_rounded,
            ),
            items: _effectiveSheikhs
                .map(
                  (s) => DropdownMenuItem<String>(
                    value: s.id,
                    child: Text(
                      s.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 13.5,
                        color: textPrimary,
                      ),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) {
                final sh = _sheikhMap[val] ?? widget.currentSheikh;
                setState(() {
                  _selectedLeaderId = val;
                  _leaderPhoneCtrl.text = sh.phone ?? '';
                });
              }
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _leaderPhoneCtrl,
            readOnly: true,
            style: AppTypography.font(fontSize: 13.5, color: textSecondary),
            decoration: adminInputDecoration(
              context,
              label: 'هاتف التواصل',
              prefixIcon: Icons.phone_outlined,
            ),
          ),
          const SizedBox(height: 14),

          Text(
            'المشاركون المستهدفون',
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
                label: const Text('طلاب محددون'),
                selected: _targetMode == 'students',
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: _targetMode == 'students'
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: _targetMode == 'students'
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: _targetMode == 'students' ? Colors.white : textPrimary,
                ),
                onSelected: (_) => setState(() => _targetMode = 'students'),
              ),
              ChoiceChip(
                label: const Text('حلقات كاملة'),
                selected: _targetMode == 'halaqat',
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: _targetMode == 'halaqat'
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: _targetMode == 'halaqat'
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: _targetMode == 'halaqat' ? Colors.white : textPrimary,
                ),
                onSelected: (_) => setState(() => _targetMode = 'halaqat'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (_targetMode == 'students') ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'الطلاب (${_targetedStudentIds.length} / ${widget.students.length})',
                    style: AppTypography.font(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_targetedStudentIds.length == widget.students.length) {
                        _targetedStudentIds.clear();
                      } else {
                        _targetedStudentIds
                            .addAll(widget.students.map((s) => s.id));
                      }
                    });
                  },
                  child: Text(
                    _targetedStudentIds.length == widget.students.length
                        ? 'إلغاء الكل'
                        : 'تحديد الكل',
                    style: AppTypography.font(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              decoration: BoxDecoration(
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.25 : 0.16),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                itemCount: widget.students.length,
                itemBuilder: (ctx, i) {
                  final st = widget.students[i];
                  final isSelected = _targetedStudentIds.contains(st.id);
                  return CheckboxListTile(
                    dense: true,
                    activeColor: primary,
                    value: isSelected,
                    title: Text(
                      st.fullName,
                      style: AppTypography.font(
                        fontSize: 13,
                        color: textPrimary,
                      ),
                    ),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _targetedStudentIds.add(st.id);
                        } else {
                          _targetedStudentIds.remove(st.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'الحلقات (${_targetedHalaqaIds.length} / ${widget.halaqat.length})',
                    style: AppTypography.font(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_targetedHalaqaIds.length == widget.halaqat.length) {
                        _targetedHalaqaIds.clear();
                      } else {
                        _targetedHalaqaIds
                            .addAll(widget.halaqat.map((h) => h.id));
                      }
                    });
                  },
                  child: Text(
                    _targetedHalaqaIds.length == widget.halaqat.length
                        ? 'إلغاء الكل'
                        : 'تحديد الكل',
                    style: AppTypography.font(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              constraints: const BoxConstraints(maxHeight: 160),
              decoration: BoxDecoration(
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.25 : 0.16),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                itemCount: widget.halaqat.length,
                itemBuilder: (ctx, i) {
                  final h = widget.halaqat[i];
                  final isSelected = _targetedHalaqaIds.contains(h.id);
                  return CheckboxListTile(
                    dense: true,
                    activeColor: primary,
                    value: isSelected,
                    title: Text(
                      h.name,
                      style: AppTypography.font(
                        fontSize: 13,
                        color: textPrimary,
                      ),
                    ),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _targetedHalaqaIds.add(h.id);
                        } else {
                          _targetedHalaqaIds.remove(h.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],

          if (_errorText != null) ...[
            const SizedBox(height: 10),
            Text(
              _errorText!,
              style: AppTypography.font(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.redAccent,
              ),
            ),
          ],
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
          onPressed: _submit,
          child: Text(
            isEdit ? 'حفظ التعديلات' : 'إنشاء الرحلة',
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
