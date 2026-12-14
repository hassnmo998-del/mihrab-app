import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/data_service.dart';
import '../design_studio/models/badge_design_config.dart';
import '../design_studio/models/poster_design_config.dart';
import '../design_studio/services/design_export_service.dart';
import '../design_studio/widgets/badge_card_render_view.dart';
import '../design_studio/widgets/batch_badge_sheet_dialog.dart';
import '../design_studio/widgets/honor_poster_render_view.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminDesignStudioTab extends StatefulWidget {
  final Mosque mosque;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminDesignStudioTab({
    super.key,
    required this.mosque,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminDesignStudioTab> createState() => _AdminDesignStudioTabState();
}

class _AdminDesignStudioTabState extends State<AdminDesignStudioTab> {
  // 0: بطاقات الهوية، 1: لوحات الشرف
  int _studioMode = 0;

  final GlobalKey _badgeBoundaryKey = GlobalKey();
  final GlobalKey _posterBoundaryKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  // حالة بطاقات الهوية
  BadgeDesignConfig _badgeConfig = const BadgeDesignConfig();
  String _badgeScope = 'single_student';
  String? _selectedStudentId;
  String? _selectedSheikhId;
  String? _selectedHalaqaId;
  bool _badgeTextsExpanded = false;
  bool _badgeFieldsExpanded = false;

  // حالة لوحات الشرف
  PosterDesignConfig _posterConfig = const PosterDesignConfig();
  String _posterFilterScope = 'all_mosque';
  String? _posterHalaqaId;
  String? _posterCompetitionId;
  String? _spotlightStudentId;
  bool _posterTextsExpanded = false;
  bool _posterFieldsExpanded = false;

  late final TextEditingController _titleController;
  late final TextEditingController _subtitleController;
  late final TextEditingController _posterMinistryHeaderController;
  late final TextEditingController _posterStampTextController;
  late final TextEditingController _badgeSubHeaderController;
  late final TextEditingController _badgeFooterNoteController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: _posterConfig.title);
    _subtitleController = TextEditingController(text: _posterConfig.subtitle);
    _posterMinistryHeaderController =
        TextEditingController(text: _posterConfig.ministryHeader);
    _posterStampTextController =
        TextEditingController(text: _posterConfig.stampText);
    _badgeSubHeaderController =
        TextEditingController(text: _badgeConfig.customSubHeader);
    _badgeFooterNoteController =
        TextEditingController(text: _badgeConfig.footerNote);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    _subtitleController.dispose();
    _posterMinistryHeaderController.dispose();
    _posterStampTextController.dispose();
    _badgeSubHeaderController.dispose();
    _badgeFooterNoteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final students = data.getStudents(mosqueId: widget.mosque.id);
    final sheikhs = data.getSheikhs(mosqueId: widget.mosque.id);
    final halaqat = data.getHalaqat(mosqueId: widget.mosque.id);
    final competitions = data.getCompetitions(mosqueId: widget.mosque.id);

    if ((_selectedStudentId == null ||
            !students.any((s) => s.id == _selectedStudentId)) &&
        students.isNotEmpty) {
      _selectedStudentId = students.first.id;
    }
    if ((_selectedSheikhId == null ||
            !sheikhs.any((s) => s.id == _selectedSheikhId)) &&
        sheikhs.isNotEmpty) {
      _selectedSheikhId = sheikhs.first.id;
    }
    if ((_selectedHalaqaId == null ||
            !halaqat.any((h) => h.id == _selectedHalaqaId)) &&
        halaqat.isNotEmpty) {
      _selectedHalaqaId = halaqat.first.id;
    }
    if ((_spotlightStudentId == null ||
            !students.any((s) => s.id == _spotlightStudentId)) &&
        students.isNotEmpty) {
      _spotlightStudentId = students.first.id;
    }
    if ((_posterHalaqaId == null ||
            !halaqat.any((h) => h.id == _posterHalaqaId)) &&
        halaqat.isNotEmpty) {
      _posterHalaqaId = halaqat.first.id;
    }
    if ((_posterCompetitionId == null ||
            !competitions.any((c) => c.id == _posterCompetitionId)) &&
        competitions.isNotEmpty) {
      _posterCompetitionId = competitions.first.id;
    }

    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'تصميم البطاقات',
          onBack: widget.onBack,
        ),

        // مبدّل الوضع الزجاجي البسيط
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.34 : 0.24),
                  ),
                ),
                child: Row(
                  children: [
                    _StudioModePill(
                      label: 'بطاقات الهوية',
                      icon: Icons.badge_outlined,
                      selected: _studioMode == 0,
                      onTap: () => setState(() => _studioMode = 0),
                    ),
                    const SizedBox(width: 4),
                    _StudioModePill(
                      label: 'لوحات الشرف',
                      icon: Icons.emoji_events_outlined,
                      selected: _studioMode == 1,
                      onTap: () => setState(() => _studioMode = 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(16, 4, 16, widget.bottomPadding + 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1020),
                child: _studioMode == 0
                    ? _buildBadgeStudio(
                        context: context,
                        students: students,
                        sheikhs: sheikhs,
                        halaqat: halaqat,
                        isDark: isDark,
                        primary: primary,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      )
                    : _buildPosterStudio(
                        context: context,
                        students: students,
                        halaqat: halaqat,
                        competitions: competitions,
                        isDark: isDark,
                        primary: primary,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // 1. بطاقات الهوية
  // =========================================================================

  Widget _buildBadgeStudio({
    required BuildContext context,
    required List<Student> students,
    required List<Sheikh> sheikhs,
    required List<Halaqa> halaqat,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    Student? previewStudent;
    Sheikh? previewSheikh;
    String previewName = 'اسم الشخص';
    String previewRole = 'طالب مسجل';
    String previewCode = 'STD-0000';
    String? previewHalaqa;
    String? previewSheikhName;
    String? previewPhone;
    String? previewBirthDate;
    String? previewImage;

    if (_badgeScope == 'single_sheikh' || _badgeScope == 'all_sheikhs') {
      previewSheikh =
          sheikhs.where((s) => s.id == _selectedSheikhId).firstOrNull ??
              sheikhs.firstOrNull;
      if (previewSheikh != null) {
        previewName = previewSheikh.fullName;
        previewRole = widget.mosque.isWomenSection ? 'معلمة' : 'شيخ حلقة';
        previewCode = previewSheikh.code;
        previewPhone = previewSheikh.phone;
        previewImage = previewSheikh.profileImageUrl;
      }
    } else {
      if (_badgeScope == 'full_halaqa') {
        final halaqaStudents =
            students.where((s) => s.halaqaId == _selectedHalaqaId).toList();
        previewStudent = halaqaStudents.firstOrNull ?? students.firstOrNull;
      } else {
        previewStudent =
            students.where((s) => s.id == _selectedStudentId).firstOrNull ??
                students.firstOrNull;
      }

      if (previewStudent != null) {
        previewName = previewStudent.fullName;
        previewRole = widget.mosque.isWomenSection ? 'طالبة بالمسجد' : 'طالب بالمسجد';
        previewCode = previewStudent.code;
        previewPhone = previewStudent.phone;
        previewBirthDate = previewStudent.birthDate;
        previewImage = previewStudent.profileImageUrl;
        final h =
            halaqat.where((x) => x.id == previewStudent!.halaqaId).firstOrNull;
        previewHalaqa = h?.name;
        if (h?.sheikhId != null) {
          final sh = sheikhs.where((s) => s.id == h!.sheikhId).firstOrNull;
          previewSheikhName = sh?.fullName;
        }
      }
    }

    final isBatch = _badgeScope == 'all_students' ||
        _badgeScope == 'full_halaqa' ||
        _badgeScope == 'all_sheikhs';

    final previewColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'المعاينة',
              style: AppTypography.font(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              _badgeConfig.orientation == BadgeOrientation.portrait
                  ? 'طولي'
                  : 'عرضي',
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // ارتفاع ثابت لمنصة المعاينة حتى لا يقفز أو يرتجف التمرير عند تبديل العناصر الظاهرة
        SizedBox(
          key: const ValueKey('badgePreviewStage'),
          height: _badgeConfig.orientation == BadgeOrientation.portrait
              ? 380
              : 230,
          child: Center(
            child: FittedBox(
              fit: BoxFit.contain,
              child: RepaintBoundary(
                key: _badgeBoundaryKey,
                child: BadgeCardRenderView(
                  name: previewName,
                  roleLabel: previewRole,
                  code: previewCode,
                  mosqueName: widget.mosque.name,
                  halaqaName: previewHalaqa,
                  sheikhName: previewSheikhName,
                  phone: previewPhone,
                  birthDate: previewBirthDate,
                  profileImageUrl: previewImage,
                  config: _badgeConfig,
                  isDark: isDark,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                icon: const Icon(Icons.share_rounded, size: 17),
                label: Text(
                  'مشاركة البطاقة',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: const StadiumBorder(),
                ),
                onPressed: () {
                  DesignExportService.shareDesign(
                    context: context,
                    boundaryKey: _badgeBoundaryKey,
                    fileNamePrefix: 'badge_$previewCode',
                    shareMessage:
                        'بطاقة الاعتماد - ${widget.mosque.name}\nالاسم: $previewName\nالكود: $previewCode',
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            AdminHeaderIconPill(
              tooltip: 'حفظ كصورة',
              icon: Icons.download_rounded,
              onTap: () {
                DesignExportService.saveToDevice(
                  context: context,
                  boundaryKey: _badgeBoundaryKey,
                  fileNamePrefix: 'badge_$previewCode',
                );
              },
            ),
          ],
        ),
        if (isBatch) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: Icon(Icons.print_outlined, size: 18, color: primary),
            label: Text(
              _badgeScope == 'all_students'
                  ? 'طباعة مجمعة (${students.length} بطاقة)'
                  : _badgeScope == 'full_halaqa'
                      ? 'طباعة مجمعة للحلقة'
                      : 'طباعة مجمعة (${sheikhs.length} بطاقة)',
              style: AppTypography.font(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: primary,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: primary.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: const StadiumBorder(),
            ),
            onPressed: () => _openBatchSheetDialog(students, sheikhs, halaqat),
          ),
        ],
      ],
    );

    final controlsColumn = _buildBadgeControls(
      context: context,
      students: students,
      sheikhs: sheikhs,
      halaqat: halaqat,
      isDark: isDark,
      primary: primary,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 850) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: controlsColumn),
              const SizedBox(width: 24),
              Expanded(flex: 6, child: previewColumn),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            previewColumn,
            const SizedBox(height: 18),
            Divider(
              height: 1,
              color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
            ),
            const SizedBox(height: 16),
            controlsColumn,
          ],
        );
      },
    );
  }

  Widget _buildBadgeControls({
    required BuildContext context,
    required List<Student> students,
    required List<Sheikh> sheikhs,
    required List<Halaqa> halaqat,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final divider = Divider(
      height: 24,
      color: primary.withValues(alpha: isDark ? 0.18 : 0.12),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel('المستهدف', textPrimary),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _badgeScope,
          dropdownColor: isDark ? AppColors.darkCard : Colors.white,
          decoration: adminInputDecoration(context, label: 'الفئة'),
          items: [
            DropdownMenuItem(
              value: 'single_student',
              child: Text('طالب محدد', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: 'full_halaqa',
              child: Text('حلقة كاملة', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: 'all_students',
              child: Text('جميع الطلاب (طباعة جماعية)', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: 'single_sheikh',
              child: Text('شيخ محدد', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: 'all_sheikhs',
              child: Text('جميع المشايخ', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _badgeScope = val);
          },
        ),
        if (_badgeScope == 'single_student' && students.isNotEmpty) ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _selectedStudentId,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(context, label: 'الطالب'),
            items: students
                .map(
                  (s) => DropdownMenuItem(
                    value: s.id,
                    child: Text(
                      s.fullName,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _selectedStudentId = val),
          ),
        ],
        if (_badgeScope == 'full_halaqa' && halaqat.isNotEmpty) ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _selectedHalaqaId,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(context, label: 'الحلقة'),
            items: halaqat
                .map(
                  (h) => DropdownMenuItem(
                    value: h.id,
                    child: Text(
                      h.name,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _selectedHalaqaId = val),
          ),
        ],
        if (_badgeScope == 'single_sheikh' && sheikhs.isNotEmpty) ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _selectedSheikhId,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(context, label: 'الشيخ'),
            items: sheikhs
                .map(
                  (s) => DropdownMenuItem(
                    value: s.id,
                    child: Text(
                      s.fullName,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _selectedSheikhId = val),
          ),
        ],

        divider,

        _sectionLabel('الشكل واللون', textPrimary),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _choicePill(
              label: 'طولي (تعليق)',
              selected: _badgeConfig.orientation == BadgeOrientation.portrait,
              primary: primary,
              isDark: isDark,
              textPrimary: textPrimary,
              onTap: () => setState(
                () => _badgeConfig = _badgeConfig.copyWith(
                  orientation: BadgeOrientation.portrait,
                ),
              ),
            ),
            _choicePill(
              label: 'عرضي (جيب)',
              selected: _badgeConfig.orientation == BadgeOrientation.landscape,
              primary: primary,
              isDark: isDark,
              textPrimary: textPrimary,
              onTap: () => setState(
                () => _badgeConfig = _badgeConfig.copyWith(
                  orientation: BadgeOrientation.landscape,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildThemeChip(
              label: 'ذهبي',
              isSelected:
                  _badgeConfig.themeVariant == BadgeThemeVariant.ministerialGold,
              color: AppColors.goldDark,
              isDark: isDark,
              onTap: () => setState(
                () => _badgeConfig = _badgeConfig.copyWith(
                  themeVariant: BadgeThemeVariant.ministerialGold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildThemeChip(
              label: 'زمردي',
              isSelected:
                  _badgeConfig.themeVariant == BadgeThemeVariant.quranicEmerald,
              color: AppColors.emeraldPrimary,
              isDark: isDark,
              onTap: () => setState(
                () => _badgeConfig = _badgeConfig.copyWith(
                  themeVariant: BadgeThemeVariant.quranicEmerald,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildThemeChip(
              label: 'داكن',
              isSelected:
                  _badgeConfig.themeVariant == BadgeThemeVariant.executiveDark,
              color: isDark ? Colors.white70 : const Color(0xFF2B2430),
              isDark: isDark,
              onTap: () => setState(
                () => _badgeConfig = _badgeConfig.copyWith(
                  themeVariant: BadgeThemeVariant.executiveDark,
                ),
              ),
            ),
          ],
        ),

        divider,

        // قسم قابل للطي: النصوص
        _buildCollapsibleHeader(
          title: 'النصوص والعناوين',
          expanded: _badgeTextsExpanded,
          primary: primary,
          textPrimary: textPrimary,
          onTap: () =>
              setState(() => _badgeTextsExpanded = !_badgeTextsExpanded),
        ),
        if (_badgeTextsExpanded) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _badgeSubHeaderController,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(context, label: 'الترويسة العلوية'),
            onChanged: (val) => setState(
              () => _badgeConfig = _badgeConfig.copyWith(customSubHeader: val),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _badgeFooterNoteController,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(context, label: 'الحاشية السفلية'),
            onChanged: (val) => setState(
              () => _badgeConfig = _badgeConfig.copyWith(footerNote: val),
            ),
          ),
        ],

        divider,

        // قسم قابل للطي: العناصر الظاهرة
        _buildCollapsibleHeader(
          title: 'العناصر الظاهرة',
          expanded: _badgeFieldsExpanded,
          primary: primary,
          textPrimary: textPrimary,
          onTap: () =>
              setState(() => _badgeFieldsExpanded = !_badgeFieldsExpanded),
        ),
        if (_badgeFieldsExpanded) ...[
          const SizedBox(height: 4),
          _buildSwitchTile('الترويسة العلوية', _badgeConfig.showMinistryHeader, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showMinistryHeader: v));
          }),
          _buildSwitchTile('الحاشية السفلية', _badgeConfig.showFooterNote, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showFooterNote: v));
          }),
          _buildSwitchTile('رمز QR', _badgeConfig.showQr, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showQr: v));
          }),
          _buildSwitchTile('الكود', _badgeConfig.showCode, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showCode: v));
          }),
          _buildSwitchTile('الحلقة', _badgeConfig.showHalaqa, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showHalaqa: v));
          }),
          _buildSwitchTile('الشيخ المشرف', _badgeConfig.showSheikh, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showSheikh: v));
          }),
          _buildSwitchTile('الصورة الشخصية', _badgeConfig.showAvatar, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showAvatar: v));
          }),
          _buildSwitchTile('رقم الهاتف', _badgeConfig.showPhone, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showPhone: v));
          }),
          _buildSwitchTile('العمر', _badgeConfig.showBirthDate, primary, textPrimary, isDark, (v) {
            setState(() => _badgeConfig = _badgeConfig.copyWith(showBirthDate: v));
          }),
        ],
      ],
    );
  }

  void _openBatchSheetDialog(
    List<Student> students,
    List<Sheikh> sheikhs,
    List<Halaqa> halaqat,
  ) {
    List<BatchItemData> items = [];

    if (_badgeScope == 'all_sheikhs') {
      items = sheikhs.map((s) {
        return BatchItemData(
          name: s.fullName,
          roleLabel: widget.mosque.isWomenSection ? 'معلمة' : 'شيخ حلقة',
          code: s.code,
          phone: s.phone,
          profileImageUrl: s.profileImageUrl,
        );
      }).toList();
    } else {
      List<Student> targetStudents = students;
      if (_badgeScope == 'full_halaqa') {
        targetStudents =
            students.where((s) => s.halaqaId == _selectedHalaqaId).toList();
      }
      items = targetStudents.map((st) {
        final h = halaqat.where((x) => x.id == st.halaqaId).firstOrNull;
        final sh = h?.sheikhId != null
            ? sheikhs.where((x) => x.id == h!.sheikhId).firstOrNull
            : null;
        return BatchItemData(
          name: st.fullName,
          roleLabel: widget.mosque.isWomenSection ? 'طالبة' : 'طالب',
          code: st.code,
          halaqaName: h?.name,
          sheikhName: sh?.fullName,
          phone: st.phone,
          birthDate: st.birthDate,
          profileImageUrl: st.profileImageUrl,
        );
      }).toList();
    }

    showDialog(
      context: context,
      builder: (ctx) => BatchBadgeSheetDialog(
        mosqueName: widget.mosque.name,
        title: 'الطباعة المجمعة للبطاقات',
        items: items,
        config: _badgeConfig,
      ),
    );
  }

  // =========================================================================
  // 2. لوحات الشرف
  // =========================================================================

  Widget _buildPosterStudio({
    required BuildContext context,
    required List<Student> students,
    required List<Halaqa> halaqat,
    required List<Competition> competitions,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    List<Student> filteredStudents = List<Student>.from(students);

    if (_posterFilterScope == 'specific_halaqa' && _posterHalaqaId != null) {
      filteredStudents =
          filteredStudents.where((s) => s.halaqaId == _posterHalaqaId).toList();
    }

    final posterCompetition =
        _posterFilterScope == 'specific_competition' &&
                _posterCompetitionId != null
            ? competitions
                .where((c) => c.id == _posterCompetitionId)
                .firstOrNull
            : null;
    final scores = <String, int>{
      for (final row in context.read<DataService>().getRankings(
            mosqueId: widget.mosque.id,
            startDate: posterCompetition?.startDate,
            endDate: posterCompetition?.endDate,
          ))
        (row['student'] as Student).id: row['score'] as int,
    };
    int scoreOf(Student s) => scores[s.id] ?? 0;
    filteredStudents.sort((a, b) => scoreOf(b).compareTo(scoreOf(a)));

    if (_posterConfig.layoutType == PosterLayoutType.singleSpotlight) {
      filteredStudents =
          filteredStudents.where((s) => s.id == _spotlightStudentId).toList();
    }

    final rankedEntries = <RankedStudentEntry>[];
    for (int i = 0; i < filteredStudents.length; i++) {
      final st = filteredStudents[i];
      final h = halaqat.where((x) => x.id == st.halaqaId).firstOrNull;
      rankedEntries.add(
        RankedStudentEntry(
          rank: i + 1,
          student: st,
          halaqaName: h?.name,
          score: scoreOf(st),
        ),
      );
    }

    final competitionTitle = posterCompetition?.title;

    final previewColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'المعاينة',
              style: AppTypography.font(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              _posterConfig.aspectRatio == PosterAspectRatio.square1x1
                  ? '1:1 مربع'
                  : '9:16 طولي',
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          key: const ValueKey('posterPreviewStage'),
          height: _posterConfig.aspectRatio == PosterAspectRatio.story9x16
              ? 400
              : 320,
          child: Center(
            child: FittedBox(
              fit: BoxFit.contain,
              child: RepaintBoundary(
                key: _posterBoundaryKey,
                child: HonorPosterRenderView(
                  mosqueName: widget.mosque.name,
                  students: rankedEntries,
                  config: _posterConfig,
                  competitionTitle: competitionTitle,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                icon: const Icon(Icons.share_rounded, size: 17),
                label: Text(
                  'مشاركة البوستر',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: const StadiumBorder(),
                ),
                onPressed: () {
                  DesignExportService.shareDesign(
                    context: context,
                    boundaryKey: _posterBoundaryKey,
                    fileNamePrefix:
                        'honor_poster_${DateTime.now().millisecondsSinceEpoch}',
                    shareMessage:
                        '${_posterConfig.title}\n${widget.mosque.name}',
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            AdminHeaderIconPill(
              tooltip: 'حفظ كصورة',
              icon: Icons.download_rounded,
              onTap: () {
                DesignExportService.saveToDevice(
                  context: context,
                  boundaryKey: _posterBoundaryKey,
                  fileNamePrefix: 'honor_poster',
                );
              },
            ),
          ],
        ),
      ],
    );

    final controlsColumn = _buildPosterControls(
      context: context,
      students: students,
      halaqat: halaqat,
      competitions: competitions,
      isDark: isDark,
      primary: primary,
      textPrimary: textPrimary,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 850) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: controlsColumn),
              const SizedBox(width: 24),
              Expanded(flex: 6, child: previewColumn),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            previewColumn,
            const SizedBox(height: 18),
            Divider(
              height: 1,
              color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
            ),
            const SizedBox(height: 16),
            controlsColumn,
          ],
        );
      },
    );
  }

  Widget _buildPosterControls({
    required BuildContext context,
    required List<Student> students,
    required List<Halaqa> halaqat,
    required List<Competition> competitions,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
  }) {
    final divider = Divider(
      height: 24,
      color: primary.withValues(alpha: isDark ? 0.18 : 0.12),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel('نطاق التكريم', textPrimary),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _posterFilterScope,
          dropdownColor: isDark ? AppColors.darkCard : Colors.white,
          decoration: adminInputDecoration(context, label: 'المصدر'),
          items: [
            DropdownMenuItem(
              value: 'all_mosque',
              child: Text('جميع طلاب المسجد', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: 'specific_halaqa',
              child: Text('حلقة محددة', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: 'specific_competition',
              child: Text('مسابقة محددة', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _posterFilterScope = val);
          },
        ),
        if (_posterFilterScope == 'specific_halaqa' && halaqat.isNotEmpty) ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _posterHalaqaId,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(context, label: 'الحلقة'),
            items: halaqat
                .map(
                  (h) => DropdownMenuItem(
                    value: h.id,
                    child: Text(
                      h.name,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _posterHalaqaId = val),
          ),
        ],
        if (_posterFilterScope == 'specific_competition' &&
            competitions.isNotEmpty) ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _posterCompetitionId,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(context, label: 'المسابقة'),
            items: competitions
                .map(
                  (c) => DropdownMenuItem(
                    value: c.id,
                    child: Text(
                      c.title,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _posterCompetitionId = val),
          ),
        ],
        const SizedBox(height: 10),
        DropdownButtonFormField<PosterLayoutType>(
          isExpanded: true,
          initialValue: _posterConfig.layoutType,
          dropdownColor: isDark ? AppColors.darkCard : Colors.white,
          decoration: adminInputDecoration(context, label: 'نمط اللوحة'),
          items: [
            DropdownMenuItem(
              value: PosterLayoutType.podiumTop3,
              child: Text('أفضل 3 طلاب', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: PosterLayoutType.honorListTop5,
              child: Text('الـ 5 الأوائل', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: PosterLayoutType.honorListTop10,
              child: Text('الـ 10 الأوائل', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
            DropdownMenuItem(
              value: PosterLayoutType.singleSpotlight,
              child: Text('تكريم طالب واحد', style: AppTypography.font(fontSize: 13.5, color: textPrimary)),
            ),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(
                () => _posterConfig = _posterConfig.copyWith(layoutType: val),
              );
            }
          },
        ),
        if (_posterConfig.layoutType == PosterLayoutType.singleSpotlight &&
            students.isNotEmpty) ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _spotlightStudentId,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(context, label: 'الطالب المكرّم'),
            items: students
                .map(
                  (s) => DropdownMenuItem(
                    value: s.id,
                    child: Text(
                      s.fullName,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _spotlightStudentId = val),
          ),
        ],

        divider,

        _sectionLabel('المقاس واللون', textPrimary),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _choicePill(
              label: '1:1 مربع',
              selected: _posterConfig.aspectRatio == PosterAspectRatio.square1x1,
              primary: primary,
              isDark: isDark,
              textPrimary: textPrimary,
              onTap: () => setState(
                () => _posterConfig = _posterConfig.copyWith(
                  aspectRatio: PosterAspectRatio.square1x1,
                ),
              ),
            ),
            _choicePill(
              label: '9:16 طولي',
              selected: _posterConfig.aspectRatio == PosterAspectRatio.story9x16,
              primary: primary,
              isDark: isDark,
              textPrimary: textPrimary,
              onTap: () => setState(
                () => _posterConfig = _posterConfig.copyWith(
                  aspectRatio: PosterAspectRatio.story9x16,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildThemeChip(
              label: 'ذهبي',
              isSelected:
                  _posterConfig.themeVariant == PosterThemeVariant.ministerialGold,
              color: AppColors.goldDark,
              isDark: isDark,
              onTap: () => setState(
                () => _posterConfig = _posterConfig.copyWith(
                  themeVariant: PosterThemeVariant.ministerialGold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildThemeChip(
              label: 'زمردي',
              isSelected:
                  _posterConfig.themeVariant == PosterThemeVariant.quranicEmerald,
              color: AppColors.emeraldPrimary,
              isDark: isDark,
              onTap: () => setState(
                () => _posterConfig = _posterConfig.copyWith(
                  themeVariant: PosterThemeVariant.quranicEmerald,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildThemeChip(
              label: 'داكن',
              isSelected:
                  _posterConfig.themeVariant == PosterThemeVariant.executiveDark,
              color: isDark ? Colors.white70 : const Color(0xFF2B2430),
              isDark: isDark,
              onTap: () => setState(
                () => _posterConfig = _posterConfig.copyWith(
                  themeVariant: PosterThemeVariant.executiveDark,
                ),
              ),
            ),
          ],
        ),

        divider,

        _buildCollapsibleHeader(
          title: 'النصوص والعناوين',
          expanded: _posterTextsExpanded,
          primary: primary,
          textPrimary: textPrimary,
          onTap: () =>
              setState(() => _posterTextsExpanded = !_posterTextsExpanded),
        ),
        if (_posterTextsExpanded) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _posterMinistryHeaderController,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(context, label: 'الترويسة العلوية'),
            onChanged: (val) => setState(
              () => _posterConfig = _posterConfig.copyWith(ministryHeader: val),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _titleController,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(context, label: 'العنوان الرئيسي'),
            onChanged: (val) => setState(
              () => _posterConfig = _posterConfig.copyWith(title: val),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _subtitleController,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(context, label: 'عبارة التكريم'),
            onChanged: (val) => setState(
              () => _posterConfig = _posterConfig.copyWith(subtitle: val),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _posterStampTextController,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(context, label: 'نص الختم السفلي'),
            onChanged: (val) => setState(
              () => _posterConfig = _posterConfig.copyWith(stampText: val),
            ),
          ),
        ],

        divider,

        _buildCollapsibleHeader(
          title: 'العناصر الظاهرة',
          expanded: _posterFieldsExpanded,
          primary: primary,
          textPrimary: textPrimary,
          onTap: () =>
              setState(() => _posterFieldsExpanded = !_posterFieldsExpanded),
        ),
        if (_posterFieldsExpanded) ...[
          const SizedBox(height: 4),
          _buildSwitchTile('الترويسة العلوية', _posterConfig.showMinistryHeader, primary, textPrimary, isDark, (v) {
            setState(() => _posterConfig = _posterConfig.copyWith(showMinistryHeader: v));
          }),
          _buildSwitchTile('ختم المسجد', _posterConfig.showMosqueStamp, primary, textPrimary, isDark, (v) {
            setState(() => _posterConfig = _posterConfig.copyWith(showMosqueStamp: v));
          }),
          _buildSwitchTile('النقاط والأوسمة', _posterConfig.showPoints, primary, textPrimary, isDark, (v) {
            setState(() => _posterConfig = _posterConfig.copyWith(showPoints: v));
          }),
          _buildSwitchTile('صورة الطالب', _posterConfig.showStudentAvatar, primary, textPrimary, isDark, (v) {
            setState(() => _posterConfig = _posterConfig.copyWith(showStudentAvatar: v));
          }),
          _buildSwitchTile('اسم الحلقة', _posterConfig.showHalaqaName, primary, textPrimary, isDark, (v) {
            setState(() => _posterConfig = _posterConfig.copyWith(showHalaqaName: v));
          }),
        ],
      ],
    );
  }

  // =========================================================================
  // عناصر مساعدة بسيطة بلا بطاقات ثقيلة
  // =========================================================================

  Widget _sectionLabel(String text, Color textPrimary) => Text(
        text,
        style: AppTypography.font(
          fontSize: 13.8,
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
      );

  Widget _buildCollapsibleHeader({
    required String title,
    required bool expanded,
    required Color primary,
    required Color textPrimary,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: _sectionLabel(title, textPrimary)),
            Icon(
              expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _choicePill({
    required String label,
    required bool selected,
    required Color primary,
    required bool isDark,
    required Color textPrimary,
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
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        color: selected ? Colors.white : textPrimary,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildThemeChip({
    required String label,
    required bool isSelected,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isSelected ? 0.20 : 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? color
                  : color.withValues(alpha: isDark ? 0.24 : 0.16),
              width: isSelected ? 1.5 : 0.9,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected
                        ? color
                        : (isDark ? Colors.white70 : AppColors.lightTextPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchTile(
    String title,
    bool value,
    Color primary,
    Color textPrimary,
    bool isDark,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        title,
        style: AppTypography.font(
          fontSize: 13.2,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      value: value,
      activeThumbColor: Colors.white,
      activeTrackColor: primary,
      inactiveThumbColor: isDark ? Colors.white70 : Colors.grey.shade600,
      inactiveTrackColor: isDark
          ? Colors.white.withValues(alpha: 0.16)
          : Colors.black.withValues(alpha: 0.10),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      onChanged: onChanged,
    );
  }
}

class _StudioModePill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _StudioModePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? primary : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? Colors.white
                      : textPrimary.withValues(alpha: 0.72),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? Colors.white
                          : textPrimary.withValues(alpha: 0.78),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
