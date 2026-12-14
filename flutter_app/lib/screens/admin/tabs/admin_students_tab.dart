import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../../../widgets/manual_points_dialog.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminStudentsTab extends StatefulWidget {
  final Mosque mosque;
  final List<Student> students;
  final List<Halaqa> halaqat;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminStudentsTab({
    super.key,
    required this.mosque,
    required this.students,
    required this.halaqat,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminStudentsTab> createState() => _AdminStudentsTabState();
}

class _AdminStudentsTabState extends State<AdminStudentsTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  String _studentSearchQuery = '';
  String _selectedHalaqaFilter = 'all';
  String _sortBy = 'name_asc';

  static const Map<String, String> _sortLabels = {
    'name_asc': 'الاسم (أ-ي)',
    'points_desc': 'النقاط (الأكثر)',
    'progress_desc': 'الإتقان (الأكثر أجزاءً)',
    'code_asc': 'الكود',
  };

  bool get _hasActiveFilter =>
      _selectedHalaqaFilter != 'all' || _sortBy != 'name_asc';

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      if (_searchOpen && _studentSearchQuery.isEmpty) {
        _searchOpen = false;
        _searchFocus.unfocus();
      } else if (_searchOpen) {
        _searchCtrl.clear();
        _studentSearchQuery = '';
        _searchOpen = false;
        _searchFocus.unfocus();
      } else {
        _searchOpen = true;
      }
    });
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _dismissEmptySearch() {
    if (_searchOpen && _studentSearchQuery.isEmpty) {
      _searchFocus.unfocus();
      setState(() => _searchOpen = false);
    }
  }

  Future<void> _showStudentFormSheet(
    BuildContext context,
    DataService data, {
    Student? editing,
  }) async {
    if (editing == null && widget.halaqat.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إنشاء حلقة قرآنية أولاً لتسجيل الطالب فيها'),
        ),
      );
      return;
    }

    final created = await showMihrabGlassSheet<Student>(
      context: context,
      builder: (_) => _StudentFormSheet(
        mosque: widget.mosque,
        halaqat: widget.halaqat,
        data: data,
        editing: editing,
      ),
    );
    if (created != null && context.mounted) {
      _showStudentQr(context, created);
    }
  }

  void _showStudentQr(BuildContext context, Student st) {
    final isFemale = st.gender == 'female' || widget.mosque.isWomenSection;
    showMihrabQrSheet(
      context: context,
      title: isFemale ? 'باركود الطالبة' : 'باركود الطالب',
      name: st.fullName,
      subtitle: '${isFemale ? "طالبة" : "طالب"} • ${widget.mosque.name}',
      profileImageUrl: st.profileImageUrl,
      code: st.code,
      icon: Icons.qr_code_2_rounded,
    );
  }

  void _showStudentDetails(
    BuildContext context,
    Student st,
    Halaqa halaqa,
    int completedAjza,
  ) {
    final isFemale = st.gender == 'female' || widget.mosque.isWomenSection;
    showMihrabQrSheet(
      context: context,
      title: isFemale ? 'تفاصيل الطالبة' : 'تفاصيل الطالب',
      name: st.fullName,
      subtitle: '${halaqa.name} • ${widget.mosque.name}',
      profileImageUrl: st.profileImageUrl,
      code: st.code,
      icon: Icons.school_outlined,
      details: [
        MihrabSheetDetailItem(
          icon: Icons.menu_book_outlined,
          label: 'الحلقة',
          value: halaqa.name,
        ),
        MihrabSheetDetailItem(
          icon: Icons.star_outline_rounded,
          label: 'النقاط',
          value: '${st.totalPoints} نقطة',
          iconColor: AppColors.goldDark,
        ),
        MihrabSheetDetailItem(
          icon: Icons.auto_stories_outlined,
          label: 'الأجزاء المتممة',
          value: '$completedAjza / 30 جزء',
        ),
        MihrabSheetDetailItem(
          icon: Icons.phone_outlined,
          label: 'رقم الهاتف',
          value: st.phone.trim().isNotEmpty ? st.phone.trim() : 'غير مسجّل',
        ),
        if (st.birthDate != null && st.birthDate!.trim().isNotEmpty)
          MihrabSheetDetailItem(
            icon: Icons.cake_outlined,
            label: 'العمر',
            value: '${st.birthDate!.trim()} سنة',
          ),
        if (st.notes != null && st.notes!.trim().isNotEmpty)
          MihrabSheetDetailItem(
            icon: Icons.notes_rounded,
            label: 'ملاحظات',
            value: st.notes!.trim(),
          ),
      ],
    );
  }

  Future<void> _confirmDeleteStudent(
    BuildContext context,
    DataService data,
    Student student,
  ) async {
    final isFemale = student.gender == 'female' || widget.mosque.isWomenSection;
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: isFemale ? 'حذف الطالبة' : 'حذف الطالب',
      message:
          'هل تريد حذف سجل "${student.fullName}" نهائياً من المسجد؟',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteStudent(student.id);
    }
  }

  Future<void> _showFilterSheet(BuildContext context) async {
    String tempHalaqa = _selectedHalaqaFilter;
    String tempSort = _sortBy;

    await showMihrabGlassSheet<void>(
      context: context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final theme = Theme.of(sheetCtx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final hasTempFilter = tempHalaqa != 'all' || tempSort != 'name_asc';

          Widget optionTile({
            required String label,
            required bool selected,
            required VoidCallback onTap,
          }) {
            return InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(13),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                decoration: BoxDecoration(
                  color: selected
                      ? primary.withValues(alpha: isDark ? 0.22 : 0.13)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: selected
                        ? primary
                        : primary.withValues(alpha: isDark ? 0.22 : 0.14),
                    width: selected ? 1.3 : 0.9,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected ? primary : textPrimary,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_rounded, size: 18, color: primary),
                  ],
                ),
              ),
            );
          }

          return MihrabGlassSheetContainer(
            title: 'الفرز والترتيب',
            icon: Icons.tune_rounded,
            headerTrailing: hasTempFilter
                ? TextButton(
                    onPressed: () {
                      setSheetState(() {
                        tempHalaqa = 'all';
                        tempSort = 'name_asc';
                      });
                      setState(() {
                        _selectedHalaqaFilter = 'all';
                        _sortBy = 'name_asc';
                      });
                    },
                    child: Text(
                      'إعادة تعيين',
                      style: AppTypography.font(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  )
                : null,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'تصفية حسب الحلقة',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                optionTile(
                  label: 'جميع الحلقات',
                  selected: tempHalaqa == 'all',
                  onTap: () {
                    setSheetState(() => tempHalaqa = 'all');
                    setState(() => _selectedHalaqaFilter = 'all');
                  },
                ),
                for (final h in widget.halaqat) ...[
                  const SizedBox(height: 6),
                  optionTile(
                    label: h.name,
                    selected: tempHalaqa == h.id,
                    onTap: () {
                      setSheetState(() => tempHalaqa = h.id);
                      setState(() => _selectedHalaqaFilter = h.id);
                    },
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'ترتيب حسب',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in _sortLabels.entries) ...[
                  optionTile(
                    label: entry.value,
                    selected: tempSort == entry.key,
                    onTap: () {
                      setSheetState(() => tempSort = entry.key);
                      setState(() => _sortBy = entry.key);
                    },
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final halaqat = widget.halaqat;
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final isFemale = widget.mosque.isWomenSection;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    var filtered = widget.students;
    if (_selectedHalaqaFilter != 'all') {
      filtered =
          filtered.where((s) => s.halaqaId == _selectedHalaqaFilter).toList();
    }
    if (_studentSearchQuery.isNotEmpty) {
      filtered = filtered
          .where(
            (s) =>
                s.fullName.contains(_studentSearchQuery) ||
                s.code.contains(_studentSearchQuery.toUpperCase()),
          )
          .toList();
    }

    filtered = List<Student>.from(filtered);
    switch (_sortBy) {
      case 'name_asc':
        filtered.sort((a, b) => a.fullName.compareTo(b.fullName));
        break;
      case 'points_desc':
        filtered.sort((a, b) => b.totalPoints.compareTo(a.totalPoints));
        break;
      case 'progress_desc':
        filtered.sort((a, b) {
          final countA = data.getStudentCompletedAjzaCount(a.id);
          final countB = data.getStudentCompletedAjzaCount(b.id);
          return countB.compareTo(countA);
        });
        break;
      case 'code_asc':
        filtered.sort((a, b) => a.code.compareTo(b.code));
        break;
    }

    final activeHalaqaName = _selectedHalaqaFilter == 'all'
        ? null
        : halaqat
            .where((h) => h.id == _selectedHalaqaFilter)
            .map((h) => h.name)
            .firstOrNull;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _dismissEmptySearch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: isFemale ? 'طالبات المسجد' : 'طلاب المسجد',
            count: widget.students.length,
            onBack: widget.onBack,
            bottomRow: Row(
              children: [
                AdminHeaderIconPill(
                  key: const ValueKey('adminStudentsSearchToggle'),
                  tooltip: 'بحث',
                  icon: Icons.search_rounded,
                  active: _searchOpen || _studentSearchQuery.isNotEmpty,
                  onTap: _toggleSearch,
                ),
                const SizedBox(width: 8),
                AdminHeaderIconPill(
                  key: const ValueKey('adminStudentsFilterButton'),
                  tooltip: 'فرز وترتيب',
                  icon: Icons.tune_rounded,
                  active: _hasActiveFilter,
                  showActiveDot: _hasActiveFilter,
                  onTap: () => _showFilterSheet(context),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: AdminHeaderActionPill(
                    key: const ValueKey('adminAddStudentButton'),
                    label: isFemale ? 'إضافة طالبة' : 'إضافة طالب',
                    icon: Icons.add_rounded,
                    filled: true,
                    onTap: () => _showStudentFormSheet(context, data),
                  ),
                ),
              ],
            ),
            extraBelow: AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _searchOpen
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextField(
                  key: const ValueKey('adminStudentsSearchField'),
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  onChanged: (v) =>
                      setState(() => _studentSearchQuery = v.trim()),
                  decoration: adminInputDecoration(
                    context,
                    label: isFemale
                        ? 'بحث باسم الطالبة أو الكود...'
                        : 'بحث باسم الطالب أو الكود...',
                    prefixIcon: Icons.search_rounded,
                  ).copyWith(
                    suffixIcon: _studentSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _studentSearchQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),

          if (_hasActiveFilter)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (activeHalaqaName != null) 'الحلقة: $activeHalaqaName',
                        if (_sortBy != 'name_asc')
                          'الترتيب: ${_sortLabels[_sortBy] ?? ''}',
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() {
                      _selectedHalaqaFilter = 'all';
                      _sortBy = 'name_asc';
                    }),
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Text(
                        'مسح الفرز',
                        style: AppTypography.font(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w800,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () => context.read<DataService>().syncWithSupabase(),
              child: filtered.isEmpty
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
                            'لم يتم العثور على طلاب مطابقين للمعايير',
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
                        4,
                        16,
                        widget.bottomPadding + 20,
                      ),
                      maxColumns: 2,
                      twoColAt: 720,
                      maxContentWidth: 1160,
                      horizontalGap: 12,
                      verticalGap: 10,
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final st = filtered[idx];
                        final h = halaqat.firstWhere(
                          (ha) => ha.id == st.halaqaId,
                          orElse: () => Halaqa(
                            id: '',
                            mosqueId: '',
                            name: 'حلقة غير معينة',
                          ),
                        );
                        final completedAjza =
                            data.getStudentCompletedAjzaCount(st.id);

                        return AdminCalmCard(
                          onTap: () =>
                              _showStudentDetails(context, st, h, completedAjza),
                          padding: const EdgeInsets.fromLTRB(13, 11, 13, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ProfileImagePicker(
                                    radius: 21,
                                    isEditable: false,
                                    initialImageUrl: st.profileImageUrl,
                                    fallbackName: st.fullName,
                                    onImageChanged: (_) {},
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                st.fullName,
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
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.gold
                                                    .withValues(
                                                  alpha: isDark ? 0.18 : 0.14,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '${st.totalPoints} نقطة',
                                                style: AppTypography.font(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: isDark
                                                      ? AppColors.goldLight
                                                      : AppColors.goldDark,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          h.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.font(
                                            fontSize: 12.2,
                                            fontWeight: FontWeight.w600,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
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
                                    icon: Icons.exposure,
                                    tooltip: 'وضع نقاط يدوي (إضافة / خصم)',
                                    color: AppColors.goldDark,
                                    onPressed: () => showManualPointsDialog(
                                      context: context,
                                      student: st,
                                      actorName: 'إدارة ${widget.mosque.name}',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.edit_outlined,
                                    tooltip: 'تعديل ونقل الطالب بين الحلقات',
                                    color: AppColors.emeraldSuccess,
                                    onPressed: () => _showStudentFormSheet(
                                      context,
                                      data,
                                      editing: st,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.qr_code_2_rounded,
                                    tooltip: 'باركود الطالب',
                                    color: primary,
                                    onPressed: () => _showStudentQr(context, st),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.delete_outline_rounded,
                                    tooltip: 'حذف الطالب',
                                    color: Colors.redAccent,
                                    onPressed: () => _confirmDeleteStudent(
                                      context,
                                      data,
                                      st,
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
      ),
    );
  }
}

class _StudentFormSheet extends StatefulWidget {
  final Mosque mosque;
  final List<Halaqa> halaqat;
  final DataService data;
  final Student? editing;

  const _StudentFormSheet({
    required this.mosque,
    required this.halaqat,
    required this.data,
    this.editing,
  });

  @override
  State<_StudentFormSheet> createState() => _StudentFormSheetState();
}

class _StudentFormSheetState extends State<_StudentFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _birthDateCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _welcomePointsCtrl;
  late String _selectedHalaqaId;
  File? _pickedImage;
  String? _currentImageUrl;
  String? _errorText;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final st = widget.editing;
    _nameCtrl = TextEditingController(text: st?.fullName ?? '');
    _phoneCtrl = TextEditingController(text: st?.phone ?? '');
    _birthDateCtrl = TextEditingController(text: st?.birthDate ?? '');
    _notesCtrl = TextEditingController(text: st?.notes ?? '');
    _welcomePointsCtrl = TextEditingController(text: '0');
    _currentImageUrl = st?.profileImageUrl;
    if (st != null && widget.halaqat.any((h) => h.id == st.halaqaId)) {
      _selectedHalaqaId = st.halaqaId;
    } else if (widget.halaqat.isNotEmpty) {
      _selectedHalaqaId = widget.halaqat.first.id;
    } else {
      _selectedHalaqaId = st?.halaqaId ?? '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _birthDateCtrl.dispose();
    _notesCtrl.dispose();
    _welcomePointsCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _errorText = 'يرجى إدخال الاسم ورقم الهاتف');
      return;
    }
    final bDate =
        _birthDateCtrl.text.trim().isEmpty ? null : _birthDateCtrl.text.trim();

    if (_isEditing) {
      final finalPath =
          _pickedImage != null ? _pickedImage!.path : _currentImageUrl;
      widget.data.updateStudent(
        studentId: widget.editing!.id,
        fullName: name,
        halaqaId: _selectedHalaqaId,
        phone: phone,
        birthDate: bDate,
        notes: _notesCtrl.text.trim(),
        profileImageUrl: finalPath,
      );
      Navigator.of(context).pop();
    } else {
      final pts = int.tryParse(_welcomePointsCtrl.text.trim()) ?? 0;
      final created = widget.data.addStudent(
        mosqueId: widget.mosque.id,
        halaqaId: _selectedHalaqaId,
        fullName: name,
        gender: widget.mosque.gender,
        phone: phone,
        birthDate: bDate,
        notes: _notesCtrl.text.trim(),
        welcomePoints: pts,
        profileImageUrl: _pickedImage?.path,
      );
      Navigator.of(context).pop(created);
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
      title: _isEditing
          ? (isFemale ? 'تعديل ونقل الطالبة' : 'تعديل ونقل الطالب')
          : (isFemale ? 'إضافة طالبة' : 'إضافة طالب'),
      icon: _isEditing ? Icons.edit_outlined : Icons.person_add_alt_1_outlined,
      maxHeightFactor: 0.90,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ProfileImagePicker(
            selectedImageFile: _pickedImage,
            initialImageUrl: _currentImageUrl,
            fallbackName: _nameCtrl.text,
            radius: 42,
            onImageChanged: (file) {
              setState(() {
                _pickedImage = file;
                if (file == null) _currentImageUrl = null;
              });
            },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: isFemale ? 'الاسم الكامل للطالبة *' : 'الاسم الكامل للطالب *',
              prefixIcon: Icons.person_outline_rounded,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
              setState(() {});
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'رقم هاتف التواصل (ولي الأمر) *',
              prefixIcon: Icons.phone_outlined,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _birthDateCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'العمر (بالسنوات)',
              hint: 'مثال: 12',
              prefixIcon: Icons.cake_outlined,
            ),
          ),
          const SizedBox(height: 10),
          if (widget.halaqat.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: widget.halaqat.any((h) => h.id == _selectedHalaqaId)
                  ? _selectedHalaqaId
                  : widget.halaqat.first.id,
              isExpanded: true,
              dropdownColor: isDark ? AppColors.darkCard : Colors.white,
              decoration: adminInputDecoration(
                context,
                label: _isEditing ? 'الحلقة المسجل بها (النقل)' : 'الحلقة *',
                prefixIcon: Icons.menu_book_outlined,
              ),
              items: widget.halaqat
                  .map(
                    (h) => DropdownMenuItem<String>(
                      value: h.id,
                      child: Text(
                        h.name,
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
                if (val != null) setState(() => _selectedHalaqaId = val);
              },
            ),
          if (!_isEditing) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _welcomePointsCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTypography.font(fontSize: 14, color: textPrimary),
              decoration: adminInputDecoration(
                context,
                label: 'نقاط الترحيب (اختياري)',
                hint: '0',
                prefixIcon: Icons.star_outline_rounded,
                prefixIconColor: AppColors.goldDark,
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'ملاحظات',
              prefixIcon: Icons.notes_rounded,
            ),
          ),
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
            _isEditing ? 'حفظ التعديلات' : 'تسجيل',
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
