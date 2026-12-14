import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/quran_data.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../dialogs/multi_surah_selector_dialog.dart';

class SheikhQuranRecitationInputs extends StatefulWidget {
  final Student? selectedStudent;
  final Sheikh sheikh;
  final String? selectedCourseId;
  final VoidCallback onRecitationSaved;

  const SheikhQuranRecitationInputs({
    super.key,
    required this.selectedStudent,
    required this.sheikh,
    required this.selectedCourseId,
    required this.onRecitationSaved,
  });

  @override
  State<SheikhQuranRecitationInputs> createState() =>
      _SheikhQuranRecitationInputsState();
}

class _SheikhQuranRecitationInputsState
    extends State<SheikhQuranRecitationInputs> {
  String _recitationMode = 'surah_passage';
  final Set<String> _selectedSurahs = {'النبأ'};
  String _singleSurah = 'النبأ';
  final TextEditingController _fromAyahCtrl = TextEditingController(text: '1');
  final TextEditingController _toAyahCtrl = TextEditingController(text: '40');
  final Set<int> _selectedAjza = {30};
  final TextEditingController _memPointsCtrl =
      TextEditingController(text: '20');
  final TextEditingController _memNotesCtrl = TextEditingController();
  String _sessionType = 'new_memorization';
  bool _memCountsTowardsStatistics = true;

  @override
  void dispose() {
    _fromAyahCtrl.dispose();
    _toAyahCtrl.dispose();
    _memPointsCtrl.dispose();
    _memNotesCtrl.dispose();
    super.dispose();
  }

  void _calculateDefaultPoints() {
    final int base;
    if (_sessionType == 'new_memorization') {
      base = 20;
    } else if (_sessionType == 'review') {
      base = 15;
    } else {
      base = 40;
    }
    _memPointsCtrl.text = base.toString();
  }

  void _handleSave(BuildContext context, DataService data) {
    final primary = Theme.of(context).colorScheme.primary;
    if (widget.selectedStudent == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار الطالب أولاً')),
      );
      return;
    }

    final points = int.tryParse(_memPointsCtrl.text.trim()) ?? 20;
    final student = widget.selectedStudent!;
    final items = <Map<String, dynamic>>[];

    if (_recitationMode == 'surah_passage') {
      final s = getSurahByName(_singleSurah);
      final maxAyahs = s?.ayahCount ?? 286;
      final fromAyah =
          (int.tryParse(_fromAyahCtrl.text) ?? 1).clamp(1, maxAyahs);
      final toAyah =
          (int.tryParse(_toAyahCtrl.text) ?? maxAyahs).clamp(fromAyah, maxAyahs);
      final juz = getJuzForSurahAndAyah(s?.number ?? 1, fromAyah);
      items.add({
        'surahName': s?.name ?? _singleSurah,
        'fromAyah': fromAyah,
        'toAyah': toAyah,
        'juzNumber': juz,
      });
    } else if (_recitationMode == 'multi_surah') {
      if (_selectedSurahs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى اختيار سورة واحدة على الأقل')),
        );
        return;
      }
      for (final surah in _selectedSurahs) {
        final s = getSurahByName(surah);
        if (s != null) {
          items.add({
            'surahName': s.name,
            'fromAyah': 1,
            'toAyah': s.ayahCount,
            'juzNumber': s.startJuz,
          });
        }
      }
    } else if (_recitationMode == 'multi_juz') {
      if (_selectedAjza.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى اختيار جزء واحد على الأقل')),
        );
        return;
      }
      for (final juz in _selectedAjza) {
        final boundaries =
            quranJuzBoundaries.where((b) => b.juzNumber == juz);
        for (final b in boundaries) {
          final s = getSurahByNumber(b.surahNumber);
          if (s != null) {
            items.add({
              'surahName': s.name,
              'fromAyah': b.fromAyah,
              'toAyah': b.toAyah,
              'juzNumber': juz,
            });
          }
        }
      }
    }

    data.recordRecitationBatch(
      studentId: student.id,
      halaqaId: student.halaqaId,
      sheikhId: widget.sheikh.id,
      courseId: widget.selectedCourseId,
      items: items,
      sessionType: _sessionType,
      points: points,
      notes: _memNotesCtrl.text.trim(),
      countsTowardsStatistics: _memCountsTowardsStatistics,
    );

    _memNotesCtrl.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _memCountsTowardsStatistics
              ? 'تم تسجيل التسميع (${items.length} مقطع) ورصد +$points نقطة'
              : 'تم حفظ التسميع في السجل الخاص',
        ),
        backgroundColor: primary,
      ),
    );

    widget.onRecitationSaved();
  }

  Widget _buildModeBar(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    const modes = <({String id, String label})>[
      (id: 'surah_passage', label: 'مقطع من سورة'),
      (id: 'multi_surah', label: 'سور كاملة'),
      (id: 'multi_juz', label: 'أجزاء كاملة'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: primary.withValues(alpha: isDark ? 0.24 : 0.16),
        ),
      ),
      child: Row(
        children: modes.map((mode) {
          final selected = _recitationMode == mode.id;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _recitationMode = mode.id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                decoration: BoxDecoration(
                  color: selected
                      ? MihrabGlass.cardFill(context, highlighted: true)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: selected
                      ? Border.all(
                          color: MihrabGlass.glowingBorder(
                            context,
                            highlighted: true,
                          ),
                          width: 1.25,
                        )
                      : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    mode.label,
                    maxLines: 1,
                    style: AppTypography.font(
                      fontSize: 12.6,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? (isDark ? Colors.white : primary)
                          : textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSessionTypeBar(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    const types = <({String id, String label})>[
      (id: 'new_memorization', label: 'حفظ جديد'),
      (id: 'review', label: 'مراجعة وتثبيت'),
      (id: 'test', label: 'اختبار جزء'),
    ];

    return Row(
      children: [
        for (int i = 0; i < types.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() {
                  _sessionType = types[i].id;
                  _calculateDefaultPoints();
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 9,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _sessionType == types[i].id
                        ? primary.withValues(alpha: isDark ? 0.24 : 0.14)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.04)
                            : Colors.white.withValues(alpha: 0.72)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _sessionType == types[i].id
                          ? primary
                          : primary.withValues(alpha: isDark ? 0.24 : 0.16),
                      width: _sessionType == types[i].id ? 1.3 : 1.0,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      types[i].label,
                      maxLines: 1,
                      style: AppTypography.font(
                        fontSize: 12.4,
                        fontWeight: FontWeight.w800,
                        color: _sessionType == types[i].id
                            ? primary
                            : textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.read<DataService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final borderColor = primary.withValues(alpha: isDark ? 0.24 : 0.16);
    final innerFill = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : Colors.white.withValues(alpha: 0.72);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildModeBar(context),
        const SizedBox(height: 14),

        // 1. مقطع من سورة
        if (_recitationMode == 'surah_passage') ...[
          DropdownButtonFormField<String>(
            initialValue: _singleSurah,
            isExpanded: true,
            style: AppTypography.font(fontSize: 13.8, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'السورة الكريمة',
              prefixIcon: Icons.auto_stories_outlined,
            ),
            items: quranSurahsInfo
                .map(
                  (s) => DropdownMenuItem(
                    value: s.name,
                    child: Text(
                      '${s.number}. سورة ${s.name} (${s.ayahCount} آية)',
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
                setState(() {
                  _singleSurah = val;
                  final s = getSurahByName(val);
                  if (s != null) {
                    _fromAyahCtrl.text = '1';
                    _toAyahCtrl.text = s.ayahCount.toString();
                  }
                });
              }
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _fromAyahCtrl,
                  keyboardType: TextInputType.number,
                  style: AppTypography.font(fontSize: 14, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'من آية',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _toAyahCtrl,
                  keyboardType: TextInputType.number,
                  style: AppTypography.font(fontSize: 14, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'إلى آية',
                  ),
                ),
              ),
            ],
          ),
        ],

        // 2. سور كاملة
        if (_recitationMode == 'multi_surah') ...[
          Row(
            children: [
              AdminHeaderActionPill(
                label: 'اختيار السور',
                icon: Icons.library_add_check_outlined,
                filled: true,
                onTap: () => showMultiSurahSelectorDialog(
                  context,
                  _selectedSurahs,
                  () => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'تم اختيار ${_selectedSurahs.length} سورة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_selectedSurahs.isEmpty)
            Text(
              'اختر سورة واحدة على الأقل',
              style: AppTypography.font(
                fontSize: 12.2,
                color: Colors.redAccent,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: innerFill,
                border: Border.all(color: borderColor),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _selectedSurahs.map((surah) {
                  final sInfo = getSurahByName(surah);
                  return Chip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    shape: const StadiumBorder(),
                    backgroundColor:
                        primary.withValues(alpha: isDark ? 0.16 : 0.10),
                    side: BorderSide(
                      color: primary.withValues(alpha: isDark ? 0.36 : 0.24),
                    ),
                    label: Text(
                      '$surah (${sInfo?.ayahCount ?? 0})',
                      style: AppTypography.font(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    deleteIcon: Icon(Icons.close, size: 15, color: primary),
                    onDeleted: () =>
                        setState(() => _selectedSurahs.remove(surah)),
                  );
                }).toList(),
              ),
            ),
        ],

        // 3. أجزاء كاملة
        if (_recitationMode == 'multi_juz') ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'الأجزاء المسمّعة',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${_selectedAjza.length} جزء',
                  style: AppTypography.font(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 170),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: innerFill,
              border: Border.all(color: borderColor),
              borderRadius: BorderRadius.circular(14),
            ),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(30, (i) => i + 1).map((juz) {
                  final isSel = _selectedAjza.contains(juz);
                  return FilterChip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    shape: const StadiumBorder(),
                    selected: isSel,
                    label: Text(
                      'جزء $juz',
                      style: AppTypography.font(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSel ? primary : textSecondary,
                      ),
                    ),
                    selectedColor:
                        primary.withValues(alpha: isDark ? 0.24 : 0.15),
                    checkmarkColor: primary,
                    side: BorderSide(
                      color: isSel ? primary : borderColor,
                    ),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedAjza.add(juz);
                        } else {
                          _selectedAjza.remove(juz);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),
        _buildSessionTypeBar(context),
        const SizedBox(height: 12),

        // النقاط والملاحظات
        TextField(
          controller: _memPointsCtrl,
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
          controller: _memNotesCtrl,
          style: AppTypography.font(fontSize: 13.8, color: textPrimary),
          decoration: adminInputDecoration(
            context,
            label: 'ملاحظات (اختياري)',
            hint: 'مثال: إتقان أحكام الغنن والمد',
            prefixIcon: Icons.edit_note_rounded,
          ),
        ),
        const SizedBox(height: 12),

        // احتساب في الإحصائيات (سويتش واضح وأنيق)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _memCountsTowardsStatistics
                ? primary.withValues(alpha: isDark ? 0.12 : 0.06)
                : Colors.amber.withValues(alpha: isDark ? 0.12 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _memCountsTowardsStatistics
                  ? primary.withValues(alpha: isDark ? 0.34 : 0.24)
                  : Colors.amber.shade600.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _memCountsTowardsStatistics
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
                value: _memCountsTowardsStatistics,
                activeThumbColor: Colors.white,
                activeTrackColor: primary,
                inactiveThumbColor: isDark ? Colors.white70 : Colors.white,
                inactiveTrackColor: isDark
                    ? Colors.white.withValues(alpha: 0.20)
                    : Colors.black.withValues(alpha: 0.18),
                trackOutlineColor:
                    const WidgetStatePropertyAll(Colors.transparent),
                onChanged: (val) =>
                    setState(() => _memCountsTowardsStatistics = val),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _handleSave(context, data),
            icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
            label: Text(
              'حفظ تسميع القرآن ورصد النقاط',
              style: AppTypography.font(
                fontSize: 14,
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
