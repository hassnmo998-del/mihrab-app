import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/tabs/admin_tracks_tab.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

class SheikhTracksTab extends StatefulWidget {
  final Sheikh sheikh;
  final List<Halaqa> halaqat;
  final bool isDark;
  final ValueChanged<String>? onReciteTrack;
  final VoidCallback? onBack;
  final double bottomPadding;

  const SheikhTracksTab({
    super.key,
    required this.sheikh,
    required this.halaqat,
    required this.isDark,
    this.onReciteTrack,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<SheikhTracksTab> createState() => _SheikhTracksTabState();
}

class _SheikhTracksTabState extends State<SheikhTracksTab> {
  void _showAddSheikhTrackSheet(BuildContext context, DataService data) {
    showMihrabGlassSheet<void>(
      context: context,
      builder: (_) => _SheikhAddTrackSheet(
        sheikh: widget.sheikh,
        halaqat: widget.halaqat,
        data: data,
        onSaved: () => setState(() {}),
      ),
    );
  }

  Future<void> _confirmDeleteSheikhTrack(
    BuildContext context,
    DataService data,
    RecitationTrack track,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف المنهج',
      message: 'هل أنت متأكد من حذف المنهج "${track.name}"؟',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteRecitationTrack(track.id);
      if (mounted) setState(() {});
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
    final dividerColor = primary.withValues(alpha: isDark ? 0.16 : 0.10);

    final sheikhHalaqaIds = widget.halaqat.map((h) => h.id).toSet();
    final allTracks = data.getRecitationTracks(
      mosqueId: widget.sheikh.mosqueId,
      activeOnly: false,
    );
    final myTracks = allTracks
        .where(
          (t) =>
              t.targetHalaqaIds.isEmpty ||
              t.targetHalaqaIds.any((id) => sheikhHalaqaIds.contains(id)),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionHeader(
          title: 'المناهج الخاصة بالحلقة',
          count: myTracks.length,
          onBack: widget.onBack,
          bottomRow: Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdminHeaderActionPill(
              label: 'إضافة منهج',
              icon: Icons.add_rounded,
              filled: true,
              onTap: () => _showAddSheikhTrackSheet(context, data),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: myTracks.isEmpty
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
                          'لا توجد مناهج أو متون مسجلة لحلقاتك حالياً',
                          textAlign: TextAlign.center,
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
                    itemCount: myTracks.length,
                    itemBuilder: (context, idx) {
                      final trk = myTracks[idx];
                      final isCreatedByMe = trk.sheikhId == widget.sheikh.id;
                      final isMosqueWide = trk.targetHalaqaIds.isEmpty;
                      final categoryLabel = AdminTracksTab.categoryLabel(trk);
                      final categoryAccent =
                          AdminTracksTab.categoryAccent(trk, primary);
                      final scopeText = isMosqueWide
                          ? 'معتمد لعموم المسجد'
                          : 'خاص بحلقة: ${trk.targetHalaqaIds.map((id) => data.getHalaqaById(id)?.name ?? id).join("، ")}';

                      return AdminCalmCard(
                        padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    trk.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                      height: 1.3,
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
                                    color: categoryAccent.withValues(
                                      alpha: isDark ? 0.18 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: categoryAccent.withValues(
                                        alpha: isDark ? 0.44 : 0.28,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    categoryLabel,
                                    style: AppTypography.font(
                                      fontSize: 11.2,
                                      fontWeight: FontWeight.w800,
                                      color: categoryAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  isMosqueWide
                                      ? Icons.mosque_outlined
                                      : Icons.groups_outlined,
                                  size: 14.5,
                                  color: textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    scopeText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 12.2,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.layers_outlined,
                                  size: 14.5,
                                  color: primary.withValues(alpha: 0.85),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'الإجمالي: ${trk.totalUnits} ${trk.unitLabel} • ${trk.pointsPerUnit} نقطة لكل ${trk.unitLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 12.4,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Divider(
                              height: 1,
                              thickness: 0.85,
                              color: dividerColor,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: MihrabGlass.cardFill(
                                      context,
                                      highlighted: true,
                                    ),
                                    foregroundColor: primary,
                                    side: BorderSide(
                                      color: MihrabGlass.glowingBorder(
                                        context,
                                        highlighted: true,
                                      ),
                                      width: 1.3,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 7,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () {
                                    widget.onReciteTrack?.call(trk.id);
                                  },
                                  icon: Icon(
                                    Icons.record_voice_over_outlined,
                                    size: 16,
                                    color: primary,
                                  ),
                                  label: Text(
                                    'رصد تسميع',
                                    style: AppTypography.font(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : primary,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (isCreatedByMe)
                                  AdminCardIconAction(
                                    icon: Icons.delete_outline_rounded,
                                    tooltip: 'حذف المنهج',
                                    color: Colors.redAccent,
                                    onPressed: () => _confirmDeleteSheikhTrack(
                                      context,
                                      data,
                                      trk,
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

class _SheikhAddTrackSheet extends StatefulWidget {
  final Sheikh sheikh;
  final List<Halaqa> halaqat;
  final DataService data;
  final VoidCallback onSaved;

  const _SheikhAddTrackSheet({
    required this.sheikh,
    required this.halaqat,
    required this.data,
    required this.onSaved,
  });

  @override
  State<_SheikhAddTrackSheet> createState() => _SheikhAddTrackSheetState();
}

class _SheikhAddTrackSheetState extends State<_SheikhAddTrackSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _unitCtrl = TextEditingController(text: 'حديث');
  final TextEditingController _totalCtrl = TextEditingController(text: '40');
  final TextEditingController _pointsCtrl = TextEditingController(text: '2');
  String _category = 'hadith';
  late String _targetHalaqaId;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _targetHalaqaId =
        widget.halaqat.isNotEmpty ? widget.halaqat.first.id : 'all';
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
      setState(() => _nameError = 'يرجى إدخال اسم المنهج أو المتن');
      return;
    }
    final tIds = _targetHalaqaId == 'all'
        ? widget.halaqat.map((h) => h.id).toList()
        : [_targetHalaqaId];
    widget.data.addRecitationTrack(
      mosqueId: widget.sheikh.mosqueId,
      name: name,
      category: _category,
      unitLabel: _unitCtrl.text.trim().isEmpty ? 'وحدة' : _unitCtrl.text.trim(),
      totalUnits: int.tryParse(_totalCtrl.text.trim()) ?? 40,
      pointsPerUnit: int.tryParse(_pointsCtrl.text.trim()) ?? 2,
      targetHalaqaIds: tIds,
      sheikhId: widget.sheikh.id,
    );
    Navigator.of(context).pop();
    widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return MihrabGlassSheetContainer(
      title: 'إضافة منهج للحلقة',
      icon: Icons.auto_stories_outlined,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'اسم المنهج أو المتن',
              hint: 'مثال: متن الجزرية، الأربعون النووية',
              prefixIcon: Icons.menu_book_outlined,
              errorText: _nameError,
            ),
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _targetHalaqaId,
            isExpanded: true,
            style: AppTypography.font(fontSize: 13.6, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'الحلقة المستهدفة',
              prefixIcon: Icons.groups_outlined,
            ),
            items: [
              DropdownMenuItem(
                value: 'all',
                child: Text(
                  'جميع حلقاتي',
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
              ...widget.halaqat.map(
                (h) => DropdownMenuItem(
                  value: h.id,
                  child: Text(
                    'حلقة: ${h.name}',
                    overflow: TextOverflow.ellipsis,
                    style:
                        AppTypography.font(fontSize: 13.5, color: textPrimary),
                  ),
                ),
              ),
            ],
            onChanged: (v) => setState(() => _targetHalaqaId = v ?? 'all'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _category,
            isExpanded: true,
            style: AppTypography.font(fontSize: 13.6, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'التصنيف',
              prefixIcon: Icons.category_outlined,
            ),
            items: [
              DropdownMenuItem(
                value: 'hadith',
                child: Text(
                  'حديث نبوي شريف',
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
              DropdownMenuItem(
                value: 'matn',
                child: Text(
                  'متن علمي / شعر تجويد',
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
              DropdownMenuItem(
                value: 'fiqh',
                child: Text(
                  'فقه وعقيدة',
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
              DropdownMenuItem(
                value: 'adhkar',
                child: Text(
                  'أذكار وآداب',
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
              DropdownMenuItem(
                value: 'pages',
                child: Text(
                  'قراءة وحفظ صفحات',
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
              DropdownMenuItem(
                value: 'custom',
                child: Text(
                  'تخصيص حر',
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                ),
              ),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _category = v;
                  if (v == 'hadith') {
                    _unitCtrl.text = 'حديث';
                    _totalCtrl.text = '42';
                  } else if (v == 'matn') {
                    _unitCtrl.text = 'بيت';
                    _totalCtrl.text = '61';
                  } else if (v == 'pages') {
                    _unitCtrl.text = 'صفحة';
                    _totalCtrl.text = '50';
                  }
                });
              }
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
                  style: AppTypography.font(fontSize: 14, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: 'النقاط للوحدة',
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
              color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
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
            'إضافة المنهج',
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
