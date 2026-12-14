import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminSheikhsTab extends StatefulWidget {
  final Mosque mosque;
  final List<Sheikh> sheikhs;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminSheikhsTab({
    super.key,
    required this.mosque,
    required this.sheikhs,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminSheikhsTab> createState() => _AdminSheikhsTabState();
}

class _AdminSheikhsTabState extends State<AdminSheikhsTab> {
  Future<void> _showSheikhFormSheet(
    BuildContext context,
    DataService data, {
    Sheikh? editing,
  }) async {
    final created = await showMihrabGlassSheet<Sheikh>(
      context: context,
      builder: (_) => _SheikhFormSheet(
        mosque: widget.mosque,
        data: data,
        editing: editing,
      ),
    );
    if (created != null && context.mounted) {
      _showSheikhQr(context, created);
    }
  }

  void _showSheikhQr(BuildContext context, Sheikh sheikh) {
    final isFemale = widget.mosque.isWomenSection;
    showMihrabQrSheet(
      context: context,
      title: isFemale ? 'باركود المعلمة' : 'باركود الشيخ',
      name: sheikh.fullName,
      subtitle: '${isFemale ? "معلمة حلقة" : "شيخ حلقة"} • ${widget.mosque.name}',
      profileImageUrl: sheikh.profileImageUrl,
      code: sheikh.code,
      icon: Icons.qr_code_2_rounded,
    );
  }

  void _showSheikhDetails(
    BuildContext context,
    DataService data,
    Sheikh sheikh,
    int studentCount,
  ) {
    final isFemale = widget.mosque.isWomenSection;
    final assignedHalaqat = data
        .getHalaqat(mosqueId: widget.mosque.id)
        .where((h) => h.sheikhId == sheikh.id)
        .map((h) => h.name)
        .toList();

    showMihrabQrSheet(
      context: context,
      title: isFemale ? 'تفاصيل المعلمة' : 'تفاصيل الشيخ',
      name: sheikh.fullName,
      subtitle: widget.mosque.name,
      profileImageUrl: sheikh.profileImageUrl,
      code: sheikh.code,
      icon: Icons.person_outline_rounded,
      details: [
        MihrabSheetDetailItem(
          icon: Icons.phone_outlined,
          label: 'رقم الهاتف',
          value: (sheikh.phone != null && sheikh.phone!.trim().isNotEmpty)
              ? sheikh.phone!.trim()
              : 'غير مسجّل',
        ),
        MihrabSheetDetailItem(
          icon: Icons.groups_outlined,
          label: isFemale ? 'عدد الطالبات' : 'عدد الطلاب',
          value: '$studentCount',
        ),
        if (assignedHalaqat.isNotEmpty)
          MihrabSheetDetailItem(
            icon: Icons.menu_book_outlined,
            label: 'الحلقات',
            value: assignedHalaqat.join('، '),
          ),
      ],
    );
  }

  Future<void> _confirmDeleteSheikh(
    BuildContext context,
    DataService data,
    Sheikh sheikh,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: widget.mosque.isWomenSection ? 'حذف المعلمة' : 'حذف الشيخ',
      message:
          'هل تريد حذف "${sheikh.fullName}"؟ سيتم فك ارتباطه بالحلقات التابعة له.',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteSheikh(sheikh.id);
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
          title: isFemale ? 'معلمات المسجد' : 'مشايخ المسجد',
          count: widget.sheikhs.length,
          onBack: widget.onBack,
          bottomRow: Row(
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('adminAddSheikhButton'),
                label: isFemale ? 'إضافة معلمة' : 'إضافة شيخ',
                icon: Icons.add_rounded,
                filled: true,
                onTap: () => _showSheikhFormSheet(context, data),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: widget.sheikhs.isEmpty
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
                          isFemale
                              ? 'لا توجد معلمات مضافات في المسجد بعد'
                              : 'لا يوجد مشايخ مضافون في المسجد بعد',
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
                    itemCount: widget.sheikhs.length,
                    itemBuilder: (context, idx) {
                      final sheikh = widget.sheikhs[idx];
                      final stCount = data.getStudents(sheikhId: sheikh.id).length;

                      return AdminCalmCard(
                        onTap: () =>
                            _showSheikhDetails(context, data, sheikh, stCount),
                        padding: const EdgeInsets.fromLTRB(13, 11, 13, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                ProfileImagePicker(
                                  radius: 21,
                                  isEditable: false,
                                  initialImageUrl: sheikh.profileImageUrl,
                                  fallbackName: sheikh.fullName,
                                  onImageChanged: (_) {},
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sheikh.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${isFemale ? "عدد الطالبات" : "عدد الطلاب"}: $stCount',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 12.5,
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
                                  icon: Icons.edit_outlined,
                                  tooltip: 'تعديل',
                                  color: AppColors.goldDark,
                                  onPressed: () => _showSheikhFormSheet(
                                    context,
                                    data,
                                    editing: sheikh,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AdminCardIconAction(
                                  icon: Icons.qr_code_2_rounded,
                                  tooltip: 'باركود',
                                  color: primary,
                                  onPressed: () =>
                                      _showSheikhQr(context, sheikh),
                                ),
                                const SizedBox(width: 8),
                                AdminCardIconAction(
                                  icon: Icons.delete_outline_rounded,
                                  tooltip: 'حذف',
                                  color: Colors.redAccent,
                                  onPressed: () => _confirmDeleteSheikh(
                                    context,
                                    data,
                                    sheikh,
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

class _SheikhFormSheet extends StatefulWidget {
  final Mosque mosque;
  final DataService data;
  final Sheikh? editing;

  const _SheikhFormSheet({
    required this.mosque,
    required this.data,
    this.editing,
  });

  @override
  State<_SheikhFormSheet> createState() => _SheikhFormSheetState();
}

class _SheikhFormSheetState extends State<_SheikhFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  File? _pickedImage;
  String? _currentImageUrl;
  String? _errorText;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.editing?.fullName ?? '');
    _phoneCtrl = TextEditingController(text: widget.editing?.phone ?? '');
    _currentImageUrl = widget.editing?.profileImageUrl;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _errorText = 'يرجى إدخال الاسم ورقم الهاتف');
      return;
    }

    if (_isEditing) {
      final finalPath = _pickedImage != null ? _pickedImage!.path : _currentImageUrl;
      widget.data.updateSheikh(
        sheikhId: widget.editing!.id,
        fullName: name,
        phone: phone,
        profileImageUrl: finalPath,
      );
      Navigator.of(context).pop();
    } else {
      final created = widget.data.addSheikh(
        widget.mosque.id,
        name,
        phone,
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
          ? (isFemale ? 'تعديل بيانات المعلمة' : 'تعديل بيانات الشيخ')
          : (isFemale ? 'إضافة معلمة' : 'إضافة شيخ'),
      icon: _isEditing ? Icons.edit_outlined : Icons.person_add_alt_1_outlined,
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
              label: 'الاسم الكامل *',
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
              label: 'رقم الهاتف *',
              prefixIcon: Icons.phone_outlined,
            ),
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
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
            _isEditing ? 'حفظ التعديلات' : 'إضافة',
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
