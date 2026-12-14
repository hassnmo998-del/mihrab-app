import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_time.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../services/initiative_schedule.dart';
import '../widgets/admin_glass_sheets.dart';

/// نافذة إنشاء وتعديل مبادرة مسجدية بالتصميم السفلي الزجاجي الموحّد.
class AdminInitiativeFormDialog extends StatefulWidget {
  final Mosque mosque;
  final Initiative? initiative;
  final List<Sheikh> sheikhs;
  final List<Halaqa> halaqat;
  final List<Student> allStudents;

  const AdminInitiativeFormDialog({
    super.key,
    required this.mosque,
    this.initiative,
    required this.sheikhs,
    required this.halaqat,
    required this.allStudents,
  });

  static Future<Initiative?> show({
    required BuildContext context,
    required Mosque mosque,
    Initiative? initiative,
    required List<Sheikh> sheikhs,
    required List<Halaqa> halaqat,
    required List<Student> allStudents,
  }) {
    return showMihrabGlassSheet<Initiative>(
      context: context,
      builder: (_) => AdminInitiativeFormDialog(
        mosque: mosque,
        initiative: initiative,
        sheikhs: sheikhs,
        halaqat: halaqat,
        allStudents: allStudents,
      ),
    );
  }

  @override
  State<AdminInitiativeFormDialog> createState() =>
      _AdminInitiativeFormDialogState();
}

class _AdminInitiativeFormDialogState extends State<AdminInitiativeFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _presentPtsCtrl;
  late final TextEditingController _latePtsCtrl;
  late final TextEditingController _absentPtsCtrl;

  late bool _isOpenEnded;
  late DateTime _startDate;
  late DateTime _endDate;
  late Set<int> _selectedDays;

  late String _timingType; // 'prayer_linked' | 'custom'
  late String _prayerName;
  late String _prayerRelation;
  late TimeOfDay _customStart;
  late TimeOfDay _customEnd;

  late bool _enablePoints;

  /// 'all' | 'halaqat' | 'students'
  late String _targetMode;
  late Set<String> _selectedHalaqaIds;
  late Set<String> _selectedStudentIds;
  String _studentSearch = '';

  late bool _allSheikhs;
  late Set<String> _selectedSheikhIds;
  String? _errorText;

  static const _weekdays = [
    (6, 'السبت'),
    (7, 'الأحد'),
    (1, 'الإثنين'),
    (2, 'الثلاثاء'),
    (3, 'الأربعاء'),
    (4, 'الخميس'),
    (5, 'الجمعة'),
  ];

  @override
  void initState() {
    super.initState();
    final init = widget.initiative;
    final now = DateTime.now();

    _nameCtrl = TextEditingController(text: init?.name ?? '');
    _descCtrl = TextEditingController(text: init?.description ?? '');
    _isOpenEnded = init?.isOpenEnded ?? true;
    _startDate = init?.startDate ?? DateTime(now.year, now.month, now.day);
    _endDate = init?.endDate ??
        DateTime(now.year, now.month, now.day).add(const Duration(days: 30));
    _selectedDays =
        init != null ? {...init.daysOfWeek} : {...Initiative.allWeekdays};

    _timingType = init?.timingType ?? 'prayer_linked';
    _prayerName = init?.prayerName ?? 'fajr';
    _prayerRelation = init?.prayerRelation ?? 'at';
    _customStart =
        _parseTime(init?.customStartTime, const TimeOfDay(hour: 5, minute: 0));
    _customEnd =
        _parseTime(init?.customEndTime, const TimeOfDay(hour: 6, minute: 0));

    _enablePoints = init?.enableAttendancePoints ?? false;
    _presentPtsCtrl = TextEditingController(text: '${init?.presentPoints ?? 5}');
    _latePtsCtrl = TextEditingController(text: '${init?.latePoints ?? 2}');
    _absentPtsCtrl = TextEditingController(text: '${init?.absentPoints ?? 0}');

    if (init == null || init.includesAllStudents) {
      _targetMode = 'all';
      _selectedHalaqaIds = {};
      _selectedStudentIds = {};
    } else if (init.studentIds.isNotEmpty) {
      _targetMode = 'students';
      _selectedHalaqaIds = {...init.halaqaIds};
      _selectedStudentIds = {...init.studentIds};
    } else {
      _targetMode = 'halaqat';
      _selectedHalaqaIds = {...init.halaqaIds};
      _selectedStudentIds = {};
    }

    _allSheikhs = init == null || init.sheikhIds.isEmpty;
    _selectedSheikhIds = init == null ? {} : {...init.sheikhIds};
  }

  static TimeOfDay _parseTime(String? raw, TimeOfDay fallback) {
    if (raw == null || !raw.contains(':')) return fallback;
    final parts = raw.split(':');
    final h = int.tryParse(parts[0].trim());
    final m = parts.length > 1 ? int.tryParse(parts[1].trim()) : 0;
    if (h == null || m == null) return fallback;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  static String _formatTime24(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String _formatTimeArabic(TimeOfDay t) =>
      ArabicTime.clock(DateTime(2026, 1, 1, t.hour, t.minute));

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _presentPtsCtrl.dispose();
    _latePtsCtrl.dispose();
    _absentPtsCtrl.dispose();
    super.dispose();
  }

  int _nonNegInt(String raw, int fallback) {
    final v = int.tryParse(raw.trim()) ?? fallback;
    return v < 0 ? 0 : v;
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'يرجى إدخال اسم المبادرة');
      return;
    }
    if (!_isOpenEnded && _endDate.isBefore(_startDate)) {
      setState(() => _errorText = 'تاريخ النهاية يجب أن يكون بعد تاريخ البداية');
      return;
    }

    final days = _selectedDays.isEmpty
        ? Initiative.allWeekdays
        : (Initiative.allWeekdays.where(_selectedDays.contains).toList());
    final halaqaIds =
        _targetMode == 'halaqat' ? _selectedHalaqaIds.toList() : const <String>[];
    final studentIds = _targetMode == 'students'
        ? _selectedStudentIds.toList()
        : const <String>[];
    final sheikhIds =
        _allSheikhs ? const <String>[] : _selectedSheikhIds.toList();

    final presentPts = _nonNegInt(_presentPtsCtrl.text, 5);
    final latePts = _nonNegInt(_latePtsCtrl.text, 2);
    final absentPts = _nonNegInt(_absentPtsCtrl.text, 0);

    final data = context.read<DataService>();
    final existing = widget.initiative;

    if (existing == null) {
      final created = data.addInitiative(
        mosqueId: widget.mosque.id,
        name: name,
        description: _descCtrl.text.trim(),
        isOpenEnded: _isOpenEnded,
        startDate: _startDate,
        endDate: _isOpenEnded ? null : _endDate,
        daysOfWeek: days,
        timingType: _timingType,
        prayerName: _timingType == 'prayer_linked' ? _prayerName : null,
        prayerRelation: _prayerRelation,
        customStartTime:
            _timingType == 'custom' ? _formatTime24(_customStart) : null,
        customEndTime:
            _timingType == 'custom' ? _formatTime24(_customEnd) : null,
        sheikhIds: sheikhIds,
        halaqaIds: halaqaIds,
        studentIds: studentIds,
        enableAttendancePoints: _enablePoints,
        presentPoints: presentPts,
        latePoints: latePts,
        absentPoints: absentPts,
      );
      Navigator.of(context).pop(created);
    } else {
      final updated = existing.copyWith(
        name: name,
        description:
            _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        isOpenEnded: _isOpenEnded,
        startDate: _startDate,
        endDate: _isOpenEnded ? null : _endDate,
        clearEndDate: _isOpenEnded,
        daysOfWeek: days,
        timingType: _timingType,
        prayerName: _timingType == 'prayer_linked' ? _prayerName : null,
        prayerRelation: _prayerRelation,
        customStartTime:
            _timingType == 'custom' ? _formatTime24(_customStart) : null,
        customEndTime:
            _timingType == 'custom' ? _formatTime24(_customEnd) : null,
        sheikhIds: sheikhIds,
        halaqaIds: halaqaIds,
        studentIds: studentIds,
        enableAttendancePoints: _enablePoints,
        presentPoints: presentPts,
        latePoints: latePts,
        absentPoints: absentPts,
      );
      data.updateInitiative(updated);
      Navigator.of(context).pop(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final isEdit = widget.initiative != null;

    final previewInit = Initiative(
      id: '',
      mosqueId: widget.mosque.id,
      name: '',
      timingType: _timingType,
      prayerName: _prayerName,
      prayerRelation: _prayerRelation,
      customStartTime: _formatTime24(_customStart),
      customEndTime: _formatTime24(_customEnd),
      createdAt: DateTime.now(),
    );
    final timingPreview = InitiativeSchedule.formatTiming(previewInit);

    final filteredStudents = _studentSearch.isEmpty
        ? widget.allStudents
        : widget.allStudents
            .where(
              (s) =>
                  s.fullName
                      .toLowerCase()
                      .contains(_studentSearch.toLowerCase()) ||
                  s.code.toLowerCase().contains(_studentSearch.toLowerCase()),
            )
            .toList();

    Widget sectionTitle(String text) => Text(
          text,
          style: AppTypography.font(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        );

    ChoiceChip glassChoiceChip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: primary,
        checkmarkColor: Colors.white,
        backgroundColor:
            isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
        side: BorderSide(
          color: selected
              ? primary
              : primary.withValues(alpha: isDark ? 0.30 : 0.22),
        ),
        labelStyle: AppTypography.font(
          fontSize: 12.2,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? Colors.white : textPrimary,
        ),
        onSelected: (_) => onTap(),
      );
    }

    Widget pickerBtn({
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
              fontSize: 12,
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
      title: isEdit ? 'تعديل المبادرة' : 'إضافة مبادرة',
      icon: isEdit ? Icons.edit_outlined : Icons.flag_outlined,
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
              label: 'اسم المبادرة *',
              hint: 'مثال: مبادرة صلاة الفجر',
              prefixIcon: Icons.flag_outlined,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'وصف مختصر (اختياري)',
              prefixIcon: Icons.notes_rounded,
            ),
          ),
          const SizedBox(height: 14),

          // 1. مدة المبادرة
          sectionTitle('مدة المبادرة'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              glassChoiceChip(
                label: 'مفتوحة (مستمرة)',
                selected: _isOpenEnded,
                onTap: () => setState(() => _isOpenEnded = true),
              ),
              glassChoiceChip(
                label: 'فترة مخصصة',
                selected: !_isOpenEnded,
                onTap: () => setState(() => _isOpenEnded = false),
              ),
            ],
          ),
          if (!_isOpenEnded) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: pickerBtn(
                    icon: Icons.date_range_outlined,
                    label: 'من: ${ArabicTime.date(_startDate)}',
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _startDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2035),
                      );
                      if (d != null && mounted) setState(() => _startDate = d);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: pickerBtn(
                    icon: Icons.event_outlined,
                    label: 'إلى: ${ArabicTime.date(_endDate)}',
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate:
                            _endDate.isBefore(_startDate) ? _startDate : _endDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2035),
                      );
                      if (d != null && mounted) setState(() => _endDate = d);
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),

          // 2. أيام الأسبوع
          sectionTitle('أيام المبادرة'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _weekdays.map((entry) {
              final (day, label) = entry;
              final sel = _selectedDays.contains(day);
              return FilterChip(
                label: Text(label),
                selected: sel,
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: sel
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.2,
                  fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                  color: sel ? Colors.white : textPrimary,
                ),
                onSelected: (v) {
                  setState(() {
                    if (v) {
                      _selectedDays.add(day);
                    } else if (_selectedDays.length > 1) {
                      _selectedDays.remove(day);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // 3. التوقيت اليومي
          sectionTitle('التوقيت'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              glassChoiceChip(
                label: 'مرتبط بوقت صلاة',
                selected: _timingType == 'prayer_linked',
                onTap: () => setState(() => _timingType = 'prayer_linked'),
              ),
              glassChoiceChip(
                label: 'وقت مخصص',
                selected: _timingType == 'custom',
                onTap: () => setState(() => _timingType = 'custom'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_timingType == 'prayer_linked') ...[
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _prayerName,
                    dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                    decoration: adminInputDecoration(context, label: 'الصلاة'),
                    items: InitiativeSchedule.prayerLabels.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 13,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _prayerName = v ?? 'fajr'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _prayerRelation,
                    dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                    decoration: adminInputDecoration(context, label: 'الموعد'),
                    items: InitiativeSchedule.relationLabels.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 13,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _prayerRelation = v ?? 'at'),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: pickerBtn(
                    icon: Icons.access_time_rounded,
                    label: 'من: ${_formatTimeArabic(_customStart)}',
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: _customStart,
                      );
                      if (t != null && mounted) setState(() => _customStart = t);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: pickerBtn(
                    icon: Icons.access_time_filled_rounded,
                    label: 'إلى: ${_formatTimeArabic(_customEnd)}',
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: _customEnd,
                      );
                      if (t != null && mounted) setState(() => _customEnd = t);
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 15, color: primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    timingPreview,
                    style: AppTypography.font(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. نقاط الحضور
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
                'احتساب نقاط الحضور تلقائياً',
                style: AppTypography.font(
                  fontSize: 13.2,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              value: _enablePoints,
              activeThumbColor: primary,
              onChanged: (v) => setState(() => _enablePoints = v),
            ),
          ),
          if (_enablePoints) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _presentPtsCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(context, label: 'حاضر'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _latePtsCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(context, label: 'متأخر'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _absentPtsCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(context, label: 'غائب'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),

          // 5. المشمولون بالمبادرة
          sectionTitle('المشمولون بالمبادرة'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              glassChoiceChip(
                label: 'الجميع (${widget.allStudents.length})',
                selected: _targetMode == 'all',
                onTap: () => setState(() => _targetMode = 'all'),
              ),
              if (widget.halaqat.isNotEmpty)
                glassChoiceChip(
                  label: 'حلقات محددة',
                  selected: _targetMode == 'halaqat',
                  onTap: () => setState(() => _targetMode = 'halaqat'),
                ),
              if (widget.allStudents.isNotEmpty)
                glassChoiceChip(
                  label: 'طلاب محددون',
                  selected: _targetMode == 'students',
                  onTap: () => setState(() => _targetMode = 'students'),
                ),
            ],
          ),
          if (_targetMode == 'halaqat') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.halaqat.map((h) {
                final sel = _selectedHalaqaIds.contains(h.id);
                return FilterChip(
                  label: Text(h.name),
                  selected: sel,
                  selectedColor: primary,
                  checkmarkColor: Colors.white,
                  labelStyle: AppTypography.font(
                    fontSize: 12.2,
                    fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                    color: sel ? Colors.white : textPrimary,
                  ),
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _selectedHalaqaIds.add(h.id);
                      } else {
                        _selectedHalaqaIds.remove(h.id);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ],
          if (_targetMode == 'students') ...[
            const SizedBox(height: 8),
            TextField(
              style: AppTypography.font(fontSize: 13, color: textPrimary),
              decoration: adminInputDecoration(
                context,
                label: 'بحث باسم الطالب أو الكود...',
                prefixIcon: Icons.search_rounded,
              ).copyWith(isDense: true),
              onChanged: (v) => setState(() => _studentSearch = v.trim()),
            ),
            const SizedBox(height: 6),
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
                itemCount: filteredStudents.length,
                itemBuilder: (_, idx) {
                  final s = filteredStudents[idx];
                  final sel = _selectedStudentIds.contains(s.id);
                  return CheckboxListTile(
                    dense: true,
                    activeColor: primary,
                    value: sel,
                    title: Text(
                      s.fullName,
                      style: AppTypography.font(
                        fontSize: 13,
                        color: textPrimary,
                      ),
                    ),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedStudentIds.add(s.id);
                        } else {
                          _selectedStudentIds.remove(s.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],

          // 6. المشايخ المخولون
          if (widget.sheikhs.isNotEmpty) ...[
            const SizedBox(height: 14),
            sectionTitle('المشايخ المخوّلون بالرصد'),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'جميع مشايخ المسجد',
                style: AppTypography.font(fontSize: 13, color: textPrimary),
              ),
              value: _allSheikhs,
              activeThumbColor: primary,
              onChanged: (v) => setState(() => _allSheikhs = v),
            ),
            if (!_allSheikhs)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.sheikhs.map((sh) {
                  final sel = _selectedSheikhIds.contains(sh.id);
                  return FilterChip(
                    label: Text(sh.fullName),
                    selected: sel,
                    selectedColor: primary,
                    checkmarkColor: Colors.white,
                    labelStyle: AppTypography.font(
                      fontSize: 12.2,
                      fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                      color: sel ? Colors.white : textPrimary,
                    ),
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedSheikhIds.add(sh.id);
                        } else {
                          _selectedSheikhIds.remove(sh.id);
                        }
                      });
                    },
                  );
                }).toList(),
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
          onPressed: _save,
          child: Text(
            isEdit ? 'حفظ التعديلات' : 'إنشاء المبادرة',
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
