import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_time.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../services/initiative_schedule.dart';

/// نافذة إنشاء وتعديل مبادرة مسجدية (بلا قوالب جاهزة):
/// المدة (مفتوحة أو من تاريخ إلى تاريخ)، التوقيت (مربوط بصلاة فعلية من التطبيق أو
/// وقت مخصص من ساعة إلى ساعة)، أيام الأسبوع، نقاط الحضور السحابية، المشمولون،
/// والمشايخ المخوّلون بالرصد.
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
    return showDialog<Initiative>(
      context: context,
      builder: (ctx) => AdminInitiativeFormDialog(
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
    _endDate = init?.endDate ?? DateTime(now.year, now.month, now.day).add(const Duration(days: 30));
    _selectedDays = init != null ? {...init.daysOfWeek} : {...Initiative.allWeekdays};

    _timingType = init?.timingType ?? 'prayer_linked';
    _prayerName = init?.prayerName ?? 'fajr';
    _prayerRelation = init?.prayerRelation ?? 'at';
    _customStart = _parseTime(init?.customStartTime, const TimeOfDay(hour: 5, minute: 0));
    _customEnd = _parseTime(init?.customEndTime, const TimeOfDay(hour: 6, minute: 0));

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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال اسم المبادرة')),
      );
      return;
    }
    if (!_isOpenEnded && _endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تاريخ النهاية يجب أن يكون بعد تاريخ البداية')),
      );
      return;
    }

    final days = _selectedDays.isEmpty
        ? Initiative.allWeekdays
        : (Initiative.allWeekdays.where(_selectedDays.contains).toList());
    final halaqaIds = _targetMode == 'halaqat' ? _selectedHalaqaIds.toList() : const <String>[];
    final studentIds = _targetMode == 'students' ? _selectedStudentIds.toList() : const <String>[];
    final sheikhIds = _allSheikhs ? const <String>[] : _selectedSheikhIds.toList();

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
        customStartTime: _timingType == 'custom' ? _formatTime24(_customStart) : null,
        customEndTime: _timingType == 'custom' ? _formatTime24(_customEnd) : null,
        sheikhIds: sheikhIds,
        halaqaIds: halaqaIds,
        studentIds: studentIds,
        enableAttendancePoints: _enablePoints,
        presentPoints: presentPts,
        latePoints: latePts,
        absentPoints: absentPts,
      );
      Navigator.pop(context, created);
    } else {
      final updated = existing.copyWith(
        name: name,
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        isOpenEnded: _isOpenEnded,
        startDate: _startDate,
        endDate: _isOpenEnded ? null : _endDate,
        clearEndDate: _isOpenEnded,
        daysOfWeek: days,
        timingType: _timingType,
        prayerName: _timingType == 'prayer_linked' ? _prayerName : null,
        prayerRelation: _prayerRelation,
        customStartTime: _timingType == 'custom' ? _formatTime24(_customStart) : null,
        customEndTime: _timingType == 'custom' ? _formatTime24(_customEnd) : null,
        sheikhIds: sheikhIds,
        halaqaIds: halaqaIds,
        studentIds: studentIds,
        enableAttendancePoints: _enablePoints,
        presentPoints: presentPts,
        latePoints: latePts,
        absentPoints: absentPts,
      );
      data.updateInitiative(updated);
      Navigator.pop(context, updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEdit = widget.initiative != null;

    // معاينة فورية للوقت الفعلي للصلاة من جدول التطبيق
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
            .where((s) =>
                s.fullName.toLowerCase().contains(_studentSearch.toLowerCase()) ||
                s.code.toLowerCase().contains(_studentSearch.toLowerCase()))
            .toList();

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        isEdit ? 'تعديل المبادرة' : 'إنشاء مبادرة جديدة',
        style: AppTypography.dialogTitle(context),
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المبادرة *',
                  hintText: 'مثال: مبادرة صلاة الفجر',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'وصف المبادرة (اختياري)',
                  hintText: 'نبذة مختصرة عن هدف المبادرة',
                ),
              ),
              const SizedBox(height: 16),

              // 1. مدة المبادرة
              Text('مدة المبادرة:', style: AppTypography.titleBold(context, fontSize: 13.5)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('مفتوحة (مستمرة)'),
                    selected: _isOpenEnded,
                    selectedColor: AppColors.terracottaPrimary,
                    labelStyle: TextStyle(
                      color: _isOpenEnded ? Colors.white : null,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _isOpenEnded = true),
                  ),
                  ChoiceChip(
                    label: const Text('فترة مخصصة (من - إلى)'),
                    selected: !_isOpenEnded,
                    selectedColor: AppColors.terracottaPrimary,
                    labelStyle: TextStyle(
                      color: !_isOpenEnded ? Colors.white : null,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _isOpenEnded = false),
                  ),
                ],
              ),
              if (!_isOpenEnded) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.date_range, size: 16),
                        label: Text('من: ${ArabicTime.date(_startDate)}'),
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: _startDate,
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2035),
                          );
                          if (d != null) setState(() => _startDate = d);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.event, size: 16),
                        label: Text('إلى: ${ArabicTime.date(_endDate)}'),
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,
                            firstDate: DateTime(2024),
                            lastDate: DateTime(2035),
                          );
                          if (d != null) setState(() => _endDate = d);
                        },
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),

              // 2. أيام الأسبوع
              Text('أيام المبادرة في الأسبوع:', style: AppTypography.titleBold(context, fontSize: 13.5)),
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
                    selectedColor: AppColors.terracottaPrimary,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: sel ? FontWeight.bold : FontWeight.w500,
                      color: sel ? Colors.white : null,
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
              const SizedBox(height: 16),

              // 3. التوقيت اليومي (مرتبط بصلاة من التطبيق أو وقت مخصص)
              Text('توقيت المبادرة:', style: AppTypography.titleBold(context, fontSize: 13.5)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('مرتبط بوقت صلاة'),
                    selected: _timingType == 'prayer_linked',
                    selectedColor: AppColors.obsidianEspresso,
                    labelStyle: TextStyle(
                      color: _timingType == 'prayer_linked' ? Colors.white : null,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _timingType = 'prayer_linked'),
                  ),
                  ChoiceChip(
                    label: const Text('وقت مخصص (من ساعة إلى ساعة)'),
                    selected: _timingType == 'custom',
                    selectedColor: AppColors.obsidianEspresso,
                    labelStyle: TextStyle(
                      color: _timingType == 'custom' ? Colors.white : null,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) => setState(() => _timingType = 'custom'),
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
                        decoration: const InputDecoration(
                          labelText: 'الصلاة',
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: InitiativeSchedule.prayerLabels.entries
                            .map((e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value, overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _prayerName = v ?? 'fajr'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _prayerRelation,
                        decoration: const InputDecoration(
                          labelText: 'الموعد',
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: InitiativeSchedule.relationLabels.entries
                            .map((e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value, overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _prayerRelation = v ?? 'at'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text('من: ${_formatTimeArabic(_customStart)}'),
                        onPressed: () async {
                          final t = await showTimePicker(context: context, initialTime: _customStart);
                          if (t != null) setState(() => _customStart = t);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time_filled, size: 16),
                        label: Text('إلى: ${_formatTimeArabic(_customEnd)}'),
                        onPressed: () async {
                          final t = await showTimePicker(context: context, initialTime: _customEnd);
                          if (t != null) setState(() => _customEnd = t);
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
                  color: AppColors.terracottaPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 16, color: AppColors.terracottaPrimary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$timingPreview • الرصد متاح في أي وقت من اليوم',
                        style: AppTypography.bodyRegular(context, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),

              // 4. إعدادات نقاط الحضور السحابية
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'احتساب نقاط حضور المبادرة تلقائياً',
                  style: AppTypography.titleBold(context, fontSize: 13.5),
                ),
                subtitle: Text(
                  'يتزامن الإعداد سحابياً للجميع؛ وتُضاف النقاط لرصيد الطالب والترتيب العام',
                  style: AppTypography.verveSubtitle(context),
                ),
                value: _enablePoints,
                activeThumbColor: AppColors.terracottaPrimary,
                onChanged: (v) => setState(() => _enablePoints = v),
              ),
              if (_enablePoints) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _presentPtsCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(labelText: 'نقاط الحاضر'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _latePtsCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(labelText: 'نقاط المتأخر'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _absentPtsCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(labelText: 'نقاط الغائب'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              const Divider(),

              // 5. الطلاب المشمولون بالمبادرة
              Text('المشمولون بالمبادرة:', style: AppTypography.titleBold(context, fontSize: 13.5)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text('جميع طلاب المسجد (${widget.allStudents.length})'),
                    selected: _targetMode == 'all',
                    selectedColor: AppColors.terracottaPrimary,
                    labelStyle: TextStyle(
                      color: _targetMode == 'all' ? Colors.white : null,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setState(() => _targetMode = 'all'),
                  ),
                  if (widget.halaqat.isNotEmpty)
                    ChoiceChip(
                      label: const Text('حلقات محددة'),
                      selected: _targetMode == 'halaqat',
                      selectedColor: AppColors.terracottaPrimary,
                      labelStyle: TextStyle(
                        color: _targetMode == 'halaqat' ? Colors.white : null,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setState(() => _targetMode = 'halaqat'),
                    ),
                  if (widget.allStudents.isNotEmpty)
                    ChoiceChip(
                      label: const Text('طلاب محددون'),
                      selected: _targetMode == 'students',
                      selectedColor: AppColors.terracottaPrimary,
                      labelStyle: TextStyle(
                        color: _targetMode == 'students' ? Colors.white : null,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setState(() => _targetMode = 'students'),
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
                      selectedColor: AppColors.gold.withValues(alpha: 0.25),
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
                  decoration: const InputDecoration(
                    hintText: 'بحث باسم الطالب أو الكود...',
                    prefixIcon: Icon(Icons.search, size: 18),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onChanged: (v) => setState(() => _studentSearch = v.trim()),
                ),
                const SizedBox(height: 6),
                Container(
                  constraints: const BoxConstraints(maxHeight: 160),
                  decoration: BoxDecoration(
                    border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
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
                        value: sel,
                        title: Text(s.fullName, style: AppTypography.bodyRegular(context, fontSize: 13)),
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
              const SizedBox(height: 16),

              // 6. المشايخ المخوّلون برصد المبادرة
              if (widget.sheikhs.isNotEmpty) ...[
                Text('المشايخ المخوّلون برصد الحضور:', style: AppTypography.titleBold(context, fontSize: 13.5)),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text('جميع مشايخ المسجد', style: AppTypography.bodyRegular(context, fontSize: 13)),
                  value: _allSheikhs,
                  activeThumbColor: AppColors.terracottaPrimary,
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
                        selectedColor: AppColors.gold.withValues(alpha: 0.25),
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
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('إلغاء', style: AppTypography.buttonText(color: AppColors.terracottaPrimary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.terracottaPrimary,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          ),
          onPressed: _save,
          child: Text(isEdit ? 'حفظ التعديلات' : 'إنشاء المبادرة', style: AppTypography.buttonText()),
        ),
      ],
    );
  }
}
