import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminTracksTab extends StatefulWidget {
  final Mosque mosque;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminTracksTab({
    super.key,
    required this.mosque,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  /// ترجمة دقيقة لجميع تصنيفات المناهج والمتون (بدلاً من حصرها في حديث/متن فقط).
  static String categoryLabel(RecitationTrack track) {
    if (track.isDefaultQuran) return 'المنهج الأساسي';
    switch (track.category.trim().toLowerCase()) {
      case 'hadith':
        return 'حديث شريف';
      case 'matn':
        return 'متن علمي';
      case 'fiqh':
        return 'فقه وعقيدة';
      case 'adhkar':
        return 'أذكار وآداب';
      case 'quran':
        return 'قرآن كريم';
      case 'pages':
        return 'صفحات';
      case 'custom':
        return 'أخرى';
      default:
        return track.category.trim().isNotEmpty ? track.category.trim() : 'أخرى';
    }
  }

  static Color categoryAccent(RecitationTrack track, Color primary) {
    if (track.isDefaultQuran) return primary;
    switch (track.category.trim().toLowerCase()) {
      case 'hadith':
        return const Color(0xFF2B7A78);
      case 'matn':
        return AppColors.goldDark;
      case 'fiqh':
        return const Color(0xFF3E6B89);
      case 'adhkar':
        return const Color(0xFF4F772D);
      case 'quran':
        return primary;
      default:
        return const Color(0xFF7D5BA6);
    }
  }

  @override
  State<AdminTracksTab> createState() => _AdminTracksTabState();
}

class _AdminTracksTabState extends State<AdminTracksTab> {
  void _showTrackFormSheet(
    BuildContext context,
    DataService data, {
    RecitationTrack? editing,
  }) {
    showMihrabGlassSheet<void>(
      context: context,
      builder: (_) => _TrackFormSheet(
        mosque: widget.mosque,
        data: data,
        editing: editing,
      ),
    );
  }

  Future<void> _confirmDeleteTrack(
    BuildContext context,
    DataService data,
    RecitationTrack track,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف المنهج',
      message: 'هل أنت متأكد من حذف "${track.name}"؟',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteRecitationTrack(track.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final tracks =
        data.getRecitationTracks(mosqueId: widget.mosque.id, activeOnly: false);
    final halaqat = data.getHalaqat(mosqueId: widget.mosque.id);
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
          title: 'المتون والمناهج',
          count: tracks.length,
          onBack: widget.onBack,
          bottomRow: Row(
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('adminAddTrackButton'),
                label: 'إضافة جديدة',
                icon: Icons.add_rounded,
                filled: true,
                onTap: () => _showTrackFormSheet(context, data),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: tracks.isEmpty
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
                          'لا توجد مناهج أو متون مسجلة بعد',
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
                    itemCount: tracks.length,
                    itemBuilder: (context, idx) {
                      final trk = tracks[idx];
                      final catLabel = AdminTracksTab.categoryLabel(trk);
                      final catColor =
                          AdminTracksTab.categoryAccent(trk, primary);

                      String scopeLabel;
                      if (trk.targetHalaqaIds.isEmpty) {
                        scopeLabel = 'جميع الحلقات';
                      } else {
                        final matchedNames = halaqat
                            .where((h) => trk.targetHalaqaIds.contains(h.id))
                            .map((h) => h.name)
                            .toList();
                        scopeLabel = matchedNames.isNotEmpty
                            ? matchedNames.join('، ')
                            : 'حلقات محددة';
                      }

                      return AdminCalmCard(
                        padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // العنوان + التصنيف الصحيح على الجانب الآخر
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    trk.name,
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
                                    color: catColor.withValues(
                                      alpha: isDark ? 0.18 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: catColor.withValues(
                                        alpha: isDark ? 0.40 : 0.26,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    catLabel,
                                    style: AppTypography.font(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: catColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),

                            // الحلقات المستهدفة
                            Text(
                              scopeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // الوحدات والنقاط
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _TrackTag(
                                  icon: Icons.format_list_numbered_rounded,
                                  label:
                                      'الإجمالي: ${trk.totalUnits} ${trk.unitLabel}',
                                  accent: primary,
                                  isDark: isDark,
                                ),
                                _TrackTag(
                                  icon: Icons.star_outline_rounded,
                                  label:
                                      '${trk.pointsPerUnit} نقطة / ${trk.unitLabel}',
                                  accent: AppColors.goldDark,
                                  isDark: isDark,
                                ),
                              ],
                            ),

                            if (!trk.isDefaultQuran) ...[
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
                                    onPressed: () => _showTrackFormSheet(
                                      context,
                                      data,
                                      editing: trk,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.delete_outline_rounded,
                                    tooltip: 'حذف',
                                    color: Colors.redAccent,
                                    onPressed: () =>
                                        _confirmDeleteTrack(context, data, trk),
                                  ),
                                ],
                              ),
                            ],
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

class _TrackTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final bool isDark;

  const _TrackTag({
    required this.icon,
    required this.label,
    required this.accent,
    required this.isDark,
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

class _TrackFormSheet extends StatefulWidget {
  final Mosque mosque;
  final DataService data;
  final RecitationTrack? editing;

  const _TrackFormSheet({
    required this.mosque,
    required this.data,
    this.editing,
  });

  @override
  State<_TrackFormSheet> createState() => _TrackFormSheetState();
}

class _TrackFormSheetState extends State<_TrackFormSheet> {
  static const List<(String, String)> _categories = [
    ('hadith', 'حديث شريف'),
    ('matn', 'متن علمي'),
    ('fiqh', 'فقه وعقيدة'),
    ('adhkar', 'أذكار وآداب'),
    ('custom', 'أخرى'),
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _totalCtrl;
  late final TextEditingController _pointsCtrl;
  late String _category;
  late String _targetScope;
  String? _nameError;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final t = widget.editing;
    final halaqat = widget.data.getHalaqat(mosqueId: widget.mosque.id);

    _nameCtrl = TextEditingController(text: t?.name ?? '');
    _unitCtrl = TextEditingController(text: t?.unitLabel ?? 'حديث');
    _totalCtrl = TextEditingController(text: '${t?.totalUnits ?? 42}');
    _pointsCtrl = TextEditingController(text: '${t?.pointsPerUnit ?? 3}');

    final initialCat = t?.category.trim().toLowerCase() ?? 'hadith';
    _category = _categories.any((c) => c.$1 == initialCat)
        ? initialCat
        : 'custom';

    final rawTarget =
        (t != null && t.targetHalaqaIds.isNotEmpty) ? t.targetHalaqaIds.first : 'all';
    _targetScope = (rawTarget == 'all' || halaqat.any((h) => h.id == rawTarget))
        ? rawTarget
        : 'all';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _unitCtrl.dispose();
    _totalCtrl.dispose();
    _pointsCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'اسم المنهج مطلوب');
      return;
    }

    if (_isEditing) {
      final track = widget.editing!;
      track.name = name;
      track.category = _category;
      track.unitLabel =
          _unitCtrl.text.trim().isEmpty ? track.unitLabel : _unitCtrl.text.trim();
      track.totalUnits =
          int.tryParse(_totalCtrl.text.trim()) ?? track.totalUnits;
      track.pointsPerUnit =
          int.tryParse(_pointsCtrl.text.trim()) ?? track.pointsPerUnit;
      track.targetHalaqaIds =
          _targetScope == 'all' ? const [] : [_targetScope];
      widget.data.updateRecitationTrack(track);
    } else {
      widget.data.addRecitationTrack(
        mosqueId: widget.mosque.id,
        name: name,
        category: _category,
        unitLabel:
            _unitCtrl.text.trim().isEmpty ? 'وحدة' : _unitCtrl.text.trim(),
        totalUnits: int.tryParse(_totalCtrl.text.trim()) ?? 40,
        pointsPerUnit: int.tryParse(_pointsCtrl.text.trim()) ?? 2,
        targetHalaqaIds: _targetScope == 'all' ? const [] : [_targetScope],
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final halaqat = widget.data.getHalaqat(mosqueId: widget.mosque.id);

    return MihrabGlassSheetContainer(
      title: _isEditing ? 'تعديل المنهج' : 'إضافة منهج أو متن',
      icon: _isEditing ? Icons.edit_outlined : Icons.auto_stories_outlined,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'اسم المنهج أو المتن *',
              hint: 'مثال: الأربعون النووية، متن الجزرية',
              prefixIcon: Icons.auto_stories_outlined,
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _category,
            isExpanded: true,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(
              context,
              label: 'التصنيف',
              prefixIcon: Icons.category_outlined,
            ),
            items: _categories
                .map(
                  (c) => DropdownMenuItem<String>(
                    value: c.$1,
                    child: Text(
                      c.$2,
                      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _category = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _targetScope,
            isExpanded: true,
            dropdownColor: isDark ? AppColors.darkCard : Colors.white,
            decoration: adminInputDecoration(
              context,
              label: 'الحلقات المستهدفة',
              prefixIcon: Icons.groups_outlined,
            ),
            items: [
              DropdownMenuItem<String>(
                value: 'all',
                child: Text(
                  'جميع الحلقات',
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
              ...halaqat.map(
                (h) => DropdownMenuItem<String>(
                  value: h.id,
                  child: Text(
                    h.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  ),
                ),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _targetScope = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _unitCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'مسمى الوحدة (حديث / بيت / صفحة)',
              prefixIcon: Icons.label_outline_rounded,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _totalCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.font(fontSize: 14, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'إجمالي الوحدات',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _pointsCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTypography.font(fontSize: 14, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'النقاط / وحدة',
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
            _isEditing ? 'حفظ' : 'إضافة',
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
