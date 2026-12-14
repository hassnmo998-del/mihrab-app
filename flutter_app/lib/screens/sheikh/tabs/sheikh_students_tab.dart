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
import '../../admin/widgets/admin_glass_sheets.dart';

class SheikhStudentsTab extends StatefulWidget {
  final Sheikh sheikh;
  final List<Student> students;
  final List<Halaqa> halaqat;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const SheikhStudentsTab({
    super.key,
    required this.sheikh,
    required this.students,
    required this.halaqat,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<SheikhStudentsTab> createState() => _SheikhStudentsTabState();
}

class _SheikhStudentsTabState extends State<SheikhStudentsTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  String _studentSearchQuery = '';
  String _selectedHalaqaFilter = 'all';
  String _sortBy = 'name_asc';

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
      if (_searchOpen) {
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

          final hasTempFilter =
              tempHalaqa != 'all' || tempSort != 'name_asc';

          return MihrabGlassSheetContainer(
            title: 'فرز وترتيب الطلاب',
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
                if (widget.halaqat.length > 1) ...[
                  Text(
                    'الحلقة',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  optionTile(
                    label: 'جميع حلقاتي',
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
                ],
                Text(
                  'الترتيب',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in const [
                  ('name_asc', 'الاسم (أ - ي)'),
                  ('points_desc', 'النقاط (الأكثر)'),
                  ('progress_desc', 'الإتقان (الأكثر أجزاءً)'),
                  ('code_asc', 'الكود المعتمد'),
                ]) ...[
                  optionTile(
                    label: entry.$2,
                    selected: tempSort == entry.$1,
                    onTap: () {
                      setSheetState(() => tempSort = entry.$1);
                      setState(() => _sortBy = entry.$1);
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

  void _showStudentDetailsSheet(
    BuildContext context,
    DataService data,
    Student student,
    String halaqaName,
    int completedAjza,
  ) {
    final mosque = data.getMosqueById(widget.sheikh.mosqueId);
    showMihrabQrSheet(
      context: context,
      title: 'بطاقة الطالب',
      name: student.fullName,
      subtitle:
          '${mosque?.name ?? widget.sheikh.fullName} • $halaqaName',
      code: student.code,
      profileImageUrl: student.profileImageUrl,
      details: [
        MihrabSheetDetailItem(
          icon: Icons.stars_rounded,
          label: 'النقاط',
          value: '${student.totalPoints} نقطة',
          iconColor: AppColors.goldDark,
        ),
        MihrabSheetDetailItem(
          icon: Icons.verified_outlined,
          label: 'الإتقان',
          value: '$completedAjza / 30 جزء',
        ),
        if (student.phone.trim().isNotEmpty)
          MihrabSheetDetailItem(
            icon: Icons.phone_outlined,
            label: 'الهاتف',
            value: student.phone,
          ),
        if (student.birthDate != null && student.birthDate!.trim().isNotEmpty)
          MihrabSheetDetailItem(
            icon: Icons.cake_outlined,
            label: 'العمر',
            value: '${student.birthDate} سنة',
          ),
        if (student.notes != null && student.notes!.trim().isNotEmpty)
          MihrabSheetDetailItem(
            icon: Icons.notes_rounded,
            label: 'ملاحظات',
            value: student.notes!.trim(),
          ),
      ],
    );
  }

  void _showAddStudentModal(BuildContext context, DataService data) {
    if (widget.halaqat.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى مراجعة مدير المسجد لتعيين حلقة لك أولاً'),
        ),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ageCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String selectedHalaqaId = widget.halaqat.first.id;
    File? pickedImage;

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setMState) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

          return MihrabGlassSheetContainer(
            title: 'إضافة طالب',
            icon: Icons.person_add_outlined,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ProfileImagePicker(
                    selectedImageFile: pickedImage,
                    fallbackName: nameCtrl.text,
                    radius: 40,
                    onImageChanged: (file) =>
                        setMState(() => pickedImage = file),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'الاسم الثلاثي للطالب *',
                  ),
                  onChanged: (_) => setMState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'رقم هاتف التواصل *',
                    prefixIcon: Icons.phone_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ageCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'عمر الطالب (بالسنوات)',
                    hint: 'مثال: 12',
                    prefixIcon: Icons.cake_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedHalaqaId,
                  isExpanded: true,
                  dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'الحلقة القرآنية *',
                    prefixIcon: Icons.groups_outlined,
                  ),
                  items: widget.halaqat
                      .map(
                        (h) => DropdownMenuItem(
                          value: h.id,
                          child: Text(
                            h.name,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 13.5,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) =>
                      setMState(() => selectedHalaqaId = v ?? selectedHalaqaId),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'ملاحظات وتوجيهات',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                ),
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  final phone = phoneCtrl.text.trim();
                  if (name.isEmpty || phone.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يرجى إدخال اسم الطالب ورقم الهاتف'),
                      ),
                    );
                    return;
                  }
                  final newStudent = data.addStudent(
                    mosqueId: widget.sheikh.mosqueId,
                    halaqaId: selectedHalaqaId,
                    sheikhId: widget.sheikh.id,
                    fullName: name,
                    gender: data.branchOfMosque(widget.sheikh.mosqueId),
                    phone: phone,
                    birthDate: ageCtrl.text.trim().isEmpty
                        ? null
                        : ageCtrl.text.trim(),
                    notes: notesCtrl.text.trim(),
                    profileImageUrl: pickedImage?.path,
                  );
                  Navigator.pop(ctx);
                  final mosque = data.getMosqueById(widget.sheikh.mosqueId);
                  showMihrabQrSheet(
                    context: context,
                    title: 'بطاقة الطالب',
                    name: newStudent.fullName,
                    subtitle: mosque?.name ?? widget.sheikh.fullName,
                    code: newStudent.code,
                    profileImageUrl: newStudent.profileImageUrl,
                  );
                },
                child: Text(
                  'تسجيل الطالب',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditStudentModal(
    BuildContext context,
    DataService data,
    Student student,
  ) {
    final nameCtrl = TextEditingController(text: student.fullName);
    final phoneCtrl = TextEditingController(text: student.phone);
    final ageCtrl = TextEditingController(text: student.birthDate ?? '');
    final notesCtrl = TextEditingController(text: student.notes ?? '');
    String selectedHalaqaId = student.halaqaId;
    File? pickedImage;
    String? currentImageUrl = student.profileImageUrl;

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setMState) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

          return MihrabGlassSheetContainer(
            title: 'تعديل بيانات الطالب',
            icon: Icons.edit_outlined,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ProfileImagePicker(
                    selectedImageFile: pickedImage,
                    initialImageUrl: currentImageUrl,
                    fallbackName: nameCtrl.text,
                    radius: 40,
                    onImageChanged: (file) {
                      setMState(() {
                        pickedImage = file;
                        if (file == null) currentImageUrl = null;
                      });
                    },
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'الاسم الكامل *',
                  ),
                  onChanged: (_) => setMState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'رقم هاتف التواصل *',
                    prefixIcon: Icons.phone_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ageCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'عمر الطالب (بالسنوات)',
                    hint: 'مثال: 12',
                    prefixIcon: Icons.cake_outlined,
                  ),
                ),
                if (widget.halaqat.length > 1) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue:
                        widget.halaqat.any((h) => h.id == selectedHalaqaId)
                            ? selectedHalaqaId
                            : widget.halaqat.first.id,
                    isExpanded: true,
                    dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                    decoration: adminInputDecoration(
                      ctx,
                      label: 'الحلقة',
                      prefixIcon: Icons.groups_outlined,
                    ),
                    items: widget.halaqat
                        .map(
                          (h) => DropdownMenuItem(
                            value: h.id,
                            child: Text(
                              h.name,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 13.5,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setMState(
                      () => selectedHalaqaId = v ?? selectedHalaqaId,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(ctx, label: 'ملاحظات'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                ),
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  final phone = phoneCtrl.text.trim();
                  if (name.isEmpty || phone.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يرجى إدخال اسم الطالب ورقم الهاتف'),
                      ),
                    );
                    return;
                  }
                  final finalPath =
                      pickedImage != null ? pickedImage!.path : currentImageUrl;
                  data.updateStudent(
                    studentId: student.id,
                    fullName: name,
                    halaqaId: selectedHalaqaId,
                    phone: phone,
                    birthDate: ageCtrl.text.trim().isEmpty
                        ? null
                        : ageCtrl.text.trim(),
                    notes: notesCtrl.text.trim(),
                    profileImageUrl: finalPath,
                  );
                  Navigator.pop(ctx);
                },
                child: Text(
                  'حفظ التعديلات',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteStudent(
    BuildContext context,
    DataService data,
    Student student,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف الطالب',
      message: 'هل تريد حذف الطالب "${student.fullName}"؟',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteStudent(student.id);
    }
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

    final halaqaNameById = {for (final h in widget.halaqat) h.id: h.name};

    var filtered = widget.students;
    if (_selectedHalaqaFilter != 'all') {
      filtered =
          filtered.where((s) => s.halaqaId == _selectedHalaqaFilter).toList();
    }
    if (_studentSearchQuery.isNotEmpty) {
      final q = _studentSearchQuery.toLowerCase();
      filtered = filtered
          .where(
            (s) =>
                s.fullName.toLowerCase().contains(q) ||
                s.code.toLowerCase().contains(q),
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

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _dismissEmptySearch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: 'طلاب الحلقة',
            count: filtered.length,
            onBack: widget.onBack,
            bottomRow: Row(
              children: [
                AdminHeaderIconPill(
                  key: const ValueKey('sheikhStudentsSearchToggle'),
                  tooltip: 'بحث',
                  icon: Icons.search_rounded,
                  active: _searchOpen || _studentSearchQuery.isNotEmpty,
                  onTap: _toggleSearch,
                ),
                const SizedBox(width: 8),
                AdminHeaderIconPill(
                  key: const ValueKey('sheikhStudentsFilterButton'),
                  tooltip: 'فرز وترتيب',
                  icon: Icons.tune_rounded,
                  active: _hasActiveFilter,
                  showActiveDot: _hasActiveFilter,
                  onTap: () => _showFilterSheet(context),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: AdminHeaderActionPill(
                    key: const ValueKey('sheikhAddStudentButton'),
                    label: 'إضافة طالب',
                    icon: Icons.add_rounded,
                    filled: true,
                    onTap: () => _showAddStudentModal(context, data),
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
                  key: const ValueKey('sheikhStudentsSearchField'),
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  onChanged: (v) =>
                      setState(() => _studentSearchQuery = v.trim()),
                  decoration: adminInputDecoration(
                    context,
                    label: 'بحث باسم الطالب أو الكود...',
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
                            'لا يوجد طلاب مطابقون للبحث',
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
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final student = filtered[idx];
                        final completedAjza =
                            data.getStudentCompletedAjzaCount(student.id);
                        final halaqaName =
                            halaqaNameById[student.halaqaId] ?? 'الحلقة';

                        return AdminCalmCard(
                          onTap: () => _showStudentDetailsSheet(
                            context,
                            data,
                            student,
                            halaqaName,
                            completedAjza,
                          ),
                          padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ProfileImagePicker(
                                    radius: 21,
                                    isEditable: false,
                                    initialImageUrl: student.profileImageUrl,
                                    fallbackName: student.fullName,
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
                                                student.fullName,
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
                                                horizontal: 9,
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
                                                '${student.totalPoints} نقطة',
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
                                          halaqaName,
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
                                    icon: Icons.exposure_rounded,
                                    tooltip: 'وضع نقاط يدوي (إضافة / خصم)',
                                    color: AppColors.goldDark,
                                    onPressed: () => showManualPointsDialog(
                                      context: context,
                                      student: student,
                                      actorName:
                                          'الشيخ ${widget.sheikh.fullName}',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.edit_outlined,
                                    tooltip: 'تعديل بيانات الطالب',
                                    color: primary,
                                    onPressed: () => _showEditStudentModal(
                                      context,
                                      data,
                                      student,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.qr_code_2_rounded,
                                    tooltip: 'بطاقة الطالب الرقمية / QR',
                                    color: primary,
                                    onPressed: () => _showStudentDetailsSheet(
                                      context,
                                      data,
                                      student,
                                      halaqaName,
                                      completedAjza,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.delete_outline_rounded,
                                    tooltip: 'حذف',
                                    color: Colors.redAccent,
                                    onPressed: () => _confirmDeleteStudent(
                                      context,
                                      data,
                                      student,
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
