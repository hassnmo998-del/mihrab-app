import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/profile_image.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminHalaqatTab extends StatefulWidget {
  final Mosque mosque;
  final List<Halaqa> halaqat;
  final List<Sheikh> sheikhs;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminHalaqatTab({
    super.key,
    required this.mosque,
    required this.halaqat,
    required this.sheikhs,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminHalaqatTab> createState() => _AdminHalaqatTabState();
}

class _AdminHalaqatTabState extends State<AdminHalaqatTab> {
  void _showHalaqaFormSheet(
    BuildContext context,
    DataService data, {
    Halaqa? editing,
  }) {
    showMihrabGlassSheet<void>(
      context: context,
      builder: (_) => _HalaqaFormSheet(
        mosque: widget.mosque,
        sheikhs: widget.sheikhs,
        data: data,
        editing: editing,
      ),
    );
  }

  Future<void> _confirmDeleteHalaqa(
    BuildContext context,
    DataService data,
    Halaqa halaqa,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف الحلقة',
      message:
          'هل تريد حذف حلقة "${halaqa.name}"؟ سيتم إلغاء قيد الطلاب التابعين لها.',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteHalaqa(halaqa.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final isFemale = widget.mosque.isWomenSection;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'حلقات المسجد',
          count: widget.halaqat.length,
          onBack: widget.onBack,
          bottomRow: Row(
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('adminAddHalaqaButton'),
                label: 'إضافة حلقة',
                icon: Icons.add_rounded,
                filled: true,
                onTap: () => _showHalaqaFormSheet(context, data),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: widget.halaqat.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      48,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    children: [
                      Center(
                        child: Text(
                          'لا توجد حلقات مضافة في المسجد بعد',
                          style: AppTypography.font(
                            fontSize: 14,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ],
                  )
                : MihrabResponsiveListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    maxColumns: 2,
                    twoColAt: 720,
                    maxContentWidth: 1160,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: widget.halaqat.length,
                    itemBuilder: (context, idx) {
                      final h = widget.halaqat[idx];
                      final sheikh = widget.sheikhs.firstWhere(
                        (sk) => sk.id == h.sheikhId,
                        orElse: () => Sheikh(
                          id: '',
                          mosqueId: '',
                          fullName: 'غير معيّن',
                          code: '',
                        ),
                      );
                      final stCount = data.getStudents(halaqaId: h.id).length;

                      return AdminCalmCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // الصف العلوي: اسم الحلقة + عدد الطلاب المسجلين بالزاوية
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    h.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.25,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(
                                      alpha: isDark ? 0.18 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: primary.withValues(
                                        alpha: isDark ? 0.36 : 0.24,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.groups_outlined,
                                        size: 13.5,
                                        color: primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '$stCount ${isFemale ? "طالبة" : "طلاب"}',
                                        style: AppTypography.font(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // الشيخ المعتمد مع صورته الدائرية
                            Row(
                              children: [
                                ProfileImagePicker(
                                  radius: 13,
                                  isEditable: false,
                                  initialImageUrl: sheikh.profileImageUrl,
                                  fallbackName: sheikh.fullName,
                                  onImageChanged: (_) {},
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${isFemale ? "المعلمة" : "الشيخ"}: ${sheikh.fullName}',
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

                            // الدوام والفئة بمساحة كاملة واضحة
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (h.schedule.trim().isNotEmpty)
                                  _HalaqaMetaTag(
                                    icon: Icons.schedule_rounded,
                                    label: 'الدوام: ${h.schedule}',
                                    isDark: isDark,
                                    accent: primary,
                                  ),
                                _HalaqaMetaTag(
                                  icon: Icons.person_outline_rounded,
                                  label:
                                      'الفئة: ${h.ageGroupMin}-${h.ageGroupMax} سنة',
                                  isDark: isDark,
                                  accent: AppColors.goldDark,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Divider(
                              height: 1,
                              thickness: 0.75,
                              color: primary.withValues(
                                alpha: isDark ? 0.18 : 0.12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                AdminCardIconAction(
                                  icon: Icons.edit_outlined,
                                  tooltip: 'تعديل الحلقة',
                                  color: AppColors.goldDark,
                                  onPressed: () => _showHalaqaFormSheet(
                                    context,
                                    data,
                                    editing: h,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AdminCardIconAction(
                                  icon: Icons.delete_outline_rounded,
                                  tooltip: 'حذف الحلقة',
                                  color: Colors.redAccent,
                                  onPressed: () => _confirmDeleteHalaqa(
                                    context,
                                    data,
                                    h,
                                  ),
                                ),
                              ],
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

class _HalaqaMetaTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final Color accent;

  const _HalaqaMetaTag({
    required this.icon,
    required this.label,
    required this.isDark,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.085),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
          width: 0.85,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.88)
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HalaqaFormSheet extends StatefulWidget {
  final Mosque mosque;
  final List<Sheikh> sheikhs;
  final DataService data;
  final Halaqa? editing;

  const _HalaqaFormSheet({
    required this.mosque,
    required this.sheikhs,
    required this.data,
    this.editing,
  });

  @override
  State<_HalaqaFormSheet> createState() => _HalaqaFormSheetState();
}

class _HalaqaFormSheetState extends State<_HalaqaFormSheet> {
  static const List<Map<String, Object>> _weekdays = [
    {'day': 6, 'name': 'السبت'},
    {'day': 7, 'name': 'الأحد'},
    {'day': 1, 'name': 'الإثنين'},
    {'day': 2, 'name': 'الثلاثاء'},
    {'day': 3, 'name': 'الأربعاء'},
    {'day': 4, 'name': 'الخميس'},
    {'day': 5, 'name': 'الجمعة'},
  ];

  static const List<String> _prayerOptions = [
    'فجراً',
    'ظهراً',
    'عصراً',
    'مغرباً',
    'عشاءً',
    'مخصص',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _schedCtrl;
  late final TextEditingController _ageMinCtrl;
  late final TextEditingController _ageMaxCtrl;
  String? _selectedSheikhId;
  late List<int> _selectedDays;
  late String _selectedPrayer;
  String? _nameError;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final h = widget.editing;
    if (h != null) {
      _nameCtrl = TextEditingController(text: h.name);
      _schedCtrl = TextEditingController(text: h.schedule);
      _ageMinCtrl = TextEditingController(text: h.ageGroupMin.toString());
      _ageMaxCtrl = TextEditingController(text: h.ageGroupMax.toString());
      _selectedSheikhId = widget.sheikhs.any((s) => s.id == h.sheikhId)
          ? h.sheikhId
          : null;
      _selectedDays = List<int>.from(h.daysOfWeek);
      _selectedPrayer = _prayerOptions.firstWhere(
        (p) => h.schedule.contains(p),
        orElse: () => 'عصراً',
      );
    } else {
      _nameCtrl = TextEditingController();
      _schedCtrl =
          TextEditingController(text: 'السبت - الإثنين - الأربعاء (عصراً)');
      _ageMinCtrl = TextEditingController(text: '6');
      _ageMaxCtrl = TextEditingController(text: '18');
      _selectedSheikhId =
          widget.sheikhs.isNotEmpty ? widget.sheikhs.first.id : null;
      _selectedDays = [6, 1, 3];
      _selectedPrayer = 'عصراً';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _schedCtrl.dispose();
    _ageMinCtrl.dispose();
    _ageMaxCtrl.dispose();
    super.dispose();
  }

  void _updateScheduleText() {
    final daysNames = _selectedDays
        .map((d) {
          final found = _weekdays.firstWhere(
            (w) => w['day'] == d,
            orElse: () => {'name': ''},
          );
          return found['name'] as String;
        })
        .where((s) => s.isNotEmpty)
        .join(' - ');
    _schedCtrl.text = '$daysNames ($_selectedPrayer)'.trim();
  }

  Widget _buildSheikhAvatar(Sheikh s, Color primary) {
    final provider = ProfileImage.provider(s.profileImageUrl, radius: 13);
    final firstLetter = s.fullName.trim().isNotEmpty
        ? s.fullName.trim().substring(0, 1)
        : 'ش';
    return CircleAvatar(
      radius: 13,
      backgroundColor: primary.withValues(alpha: 0.16),
      foregroundImage: provider,
      onForegroundImageError: provider == null ? null : (_, __) {},
      child: Text(
        firstLetter,
        style: AppTypography.font(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: primary,
        ),
      ),
    );
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'اسم الحلقة مطلوب');
      return;
    }

    final primary = Theme.of(context).colorScheme.primary;
    final messenger = ScaffoldMessenger.of(context);
    if (_isEditing) {
      final h = widget.editing!;
      widget.data.updateHalaqa(
        id: h.id,
        name: name,
        sheikhId: _selectedSheikhId,
        schedule: _schedCtrl.text.trim(),
        daysOfWeek: _selectedDays,
        ageGroupMin: int.tryParse(_ageMinCtrl.text) ?? h.ageGroupMin,
        ageGroupMax: int.tryParse(_ageMaxCtrl.text) ?? h.ageGroupMax,
      );
      Navigator.of(context).pop();
    } else {
      final created = widget.data.addHalaqa(
        mosqueId: widget.mosque.id,
        sheikhId: _selectedSheikhId,
        name: name,
        schedule: _schedCtrl.text.trim(),
        daysOfWeek: _selectedDays,
        ageGroupMin: int.tryParse(_ageMinCtrl.text) ?? 6,
        ageGroupMax: int.tryParse(_ageMaxCtrl.text) ?? 18,
      );
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'تم إنشاء حلقة (${created.name})',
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
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final isFemale = widget.mosque.isWomenSection;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return MihrabGlassSheetContainer(
      title: _isEditing ? 'تعديل الحلقة' : 'إضافة حلقة',
      icon: _isEditing ? Icons.edit_outlined : Icons.menu_book_rounded,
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
              label: 'اسم الحلقة *',
              hint: 'مثال: حلقة الإمام الشاطبي',
              prefixIcon: Icons.menu_book_outlined,
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedSheikhId,
            isExpanded: true,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(
              context,
              label: isFemale ? 'المعلمة المشرفة' : 'الشيخ المشرف',
            ),
            selectedItemBuilder: (context) {
              return widget.sheikhs.map((s) {
                return Row(
                  children: [
                    _buildSheikhAvatar(s, primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList();
            },
            items: widget.sheikhs
                .map(
                  (s) => DropdownMenuItem<String>(
                    value: s.id,
                    child: Row(
                      children: [
                        _buildSheikhAvatar(s, primary),
                        const SizedBox(width: 8),
                        Expanded(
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
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _selectedSheikhId = val),
          ),
          const SizedBox(height: 14),
          Text(
            'أيام الدوام',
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
            children: _weekdays.map((w) {
              final d = w['day'] as int;
              final isSel = _selectedDays.contains(d);
              return FilterChip(
                label: Text(w['name'] as String),
                selected: isSel,
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: isSel
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                  color: isSel ? Colors.white : textPrimary,
                ),
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedDays.add(d);
                      _selectedDays.sort();
                    } else {
                      _selectedDays.remove(d);
                    }
                    _updateScheduleText();
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'التوقيت بالنسبة للصلاة',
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
            children: _prayerOptions.map((p) {
              final isSel = _selectedPrayer == p;
              return ChoiceChip(
                label: Text(p),
                selected: isSel,
                selectedColor: primary,
                checkmarkColor: Colors.white,
                backgroundColor:
                    isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
                side: BorderSide(
                  color: isSel
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
                labelStyle: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                  color: isSel ? Colors.white : textPrimary,
                ),
                onSelected: (selected) {
                  if (selected) {
                    setState(() {
                      _selectedPrayer = p;
                      _updateScheduleText();
                    });
                  }
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _schedCtrl,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'الدوام (قابل للتعديل)',
              prefixIcon: Icons.schedule_rounded,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ageMinCtrl,
                  keyboardType: TextInputType.number,
                  style: AppTypography.font(fontSize: 14, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'من عمر (سنة)',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _ageMaxCtrl,
                  keyboardType: TextInputType.number,
                  style: AppTypography.font(fontSize: 14, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'إلى عمر (سنة)',
                  ),
                ),
              ),
            ],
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
          onPressed: _submit,
          child: Text(
            _isEditing ? 'حفظ التعديلات' : 'إنشاء الحلقة',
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
