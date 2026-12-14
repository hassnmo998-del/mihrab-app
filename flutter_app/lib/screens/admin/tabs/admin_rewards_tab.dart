import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminRewardsTab extends StatefulWidget {
  final Mosque mosque;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminRewardsTab({
    super.key,
    required this.mosque,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminRewardsTab> createState() => _AdminRewardsTabState();
}

class _AdminRewardsTabState extends State<AdminRewardsTab> {
  void _showRewardFormSheet(
    BuildContext context,
    DataService data, {
    Reward? editing,
  }) {
    showMihrabGlassSheet<void>(
      context: context,
      builder: (_) => _RewardFormSheet(
        mosque: widget.mosque,
        data: data,
        editing: editing,
      ),
    );
  }

  Future<void> _confirmDeleteReward(
    BuildContext context,
    DataService data,
    Reward reward,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف الجائزة',
      message: 'هل تريد حذف جائزة "${reward.title}" من بنك الجوائز؟',
      confirmLabel: 'حذف',
    );
    if (confirmed == true) {
      data.deleteReward(reward.id);
    }
  }

  void _showCashierQr(BuildContext context) {
    showMihrabQrSheet(
      context: context,
      title: 'باركود الصراف',
      name: widget.mosque.name,
      subtitle: 'صراف الجوائز المعتمد',
      code: widget.mosque.effectiveCashierCode,
      icon: Icons.point_of_sale_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final allRewards = data.getRewards(mosqueId: widget.mosque.id);
    final activeRewardsCount = allRewards.where((r) => r.isActive).length;
    final redemptions = data.getRedemptions(mosqueId: widget.mosque.id);
    final dispensedCount = redemptions.where((r) => r.isDispensed).length;
    final pendingCount = redemptions.where((r) => r.isPending).length;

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
          title: 'الجوائز',
          count: allRewards.length,
          onBack: widget.onBack,
          bottomRow: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminHeaderActionPill(
                key: const ValueKey('adminAddRewardButton'),
                label: 'إضافة جائزة',
                icon: Icons.add_rounded,
                filled: true,
                onTap: () => _showRewardFormSheet(context, data),
              ),
              AdminHeaderActionPill(
                key: const ValueKey('adminRewardsCashierQrButton'),
                label: 'باركود الصراف',
                icon: Icons.qr_code_2_rounded,
                onTap: () => _showCashierQr(context),
              ),
            ],
          ),
        ),

        // شريط الملخص وكود الصراف المدمج بأناقة
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: AdminCalmCard(
            onTap: () => _showCashierQr(context),
            borderRadius: 15,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _RewardStatChip(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'مصروفة: $dispensedCount',
                      color: AppColors.emeraldSuccess,
                    ),
                    _RewardStatChip(
                      icon: Icons.hourglass_top_rounded,
                      label: 'بالانتظار: $pendingCount',
                      color: AppColors.goldDark,
                    ),
                    _RewardStatChip(
                      icon: Icons.card_giftcard_outlined,
                      label: 'نشطة: $activeRewardsCount',
                      color: primary,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Divider(
                  height: 1,
                  thickness: 0.75,
                  color: primary.withValues(alpha: isDark ? 0.18 : 0.12),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.point_of_sale_rounded, size: 16, color: primary),
                    const SizedBox(width: 6),
                    Text(
                      'كود الصراف:',
                      style: AppTypography.font(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.mosque.effectiveCashierCode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: primary,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.qr_code_2_rounded,
                      size: 18,
                      color: primary.withValues(alpha: 0.8),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DataService>().syncWithSupabase(),
            child: allRewards.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      40,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    children: [
                      Center(
                        child: Text(
                          'لا توجد جوائز في بنك المسجد بعد',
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
                      2,
                      16,
                      widget.bottomPadding + 20,
                    ),
                    maxColumns: 2,
                    twoColAt: 720,
                    maxContentWidth: 1160,
                    horizontalGap: 12,
                    verticalGap: 10,
                    itemCount: allRewards.length,
                    itemBuilder: (context, idx) {
                      final r = allRewards[idx];
                      final statusColor =
                          r.isActive ? AppColors.emeraldSuccess : Colors.blueGrey;

                      return Opacity(
                        opacity: r.isActive ? 1.0 : 0.62,
                        child: AdminCalmCard(
                          padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // العنوان + سعر النقاط في الزاوية المقابلة
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      r.title,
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
                                      color: AppColors.gold.withValues(
                                        alpha: isDark ? 0.18 : 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.gold.withValues(
                                          alpha: isDark ? 0.38 : 0.28,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.star_rounded,
                                          size: 13.5,
                                          color: isDark
                                              ? AppColors.goldLight
                                              : AppColors.goldDark,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${r.pointsCost} نقطة',
                                          style: AppTypography.font(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: isDark
                                                ? AppColors.goldLight
                                                : AppColors.goldDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (r.description != null &&
                                  r.description!.trim().isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  r.description!.trim(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 12.4,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Divider(
                                height: 1,
                                thickness: 0.75,
                                color: primary.withValues(
                                  alpha: isDark ? 0.18 : 0.12,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Transform.scale(
                                    scale: 0.85,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Switch(
                                      value: r.isActive,
                                      activeThumbColor: primary,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      onChanged: (val) {
                                        data.updateReward(
                                          Reward(
                                            id: r.id,
                                            mosqueId: r.mosqueId,
                                            title: r.title,
                                            description: r.description,
                                            pointsCost: r.pointsCost,
                                            isActive: val,
                                            createdAt: r.createdAt,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    r.isActive ? 'متاحة للطلب' : 'معطّلة',
                                    style: AppTypography.font(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                  const Spacer(),
                                  AdminCardIconAction(
                                    icon: Icons.edit_outlined,
                                    tooltip: 'تعديل الجائزة',
                                    color: AppColors.goldDark,
                                    onPressed: () => _showRewardFormSheet(
                                      context,
                                      data,
                                      editing: r,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AdminCardIconAction(
                                    icon: Icons.delete_outline_rounded,
                                    tooltip: 'حذف الجائزة',
                                    color: Colors.redAccent,
                                    onPressed: () =>
                                        _confirmDeleteReward(context, data, r),
                                  ),
                                ],
                              ),
                            ],
                          ),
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

class _RewardStatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _RewardStatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTypography.font(
            fontSize: 12.2,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _RewardFormSheet extends StatefulWidget {
  final Mosque mosque;
  final DataService data;
  final Reward? editing;

  const _RewardFormSheet({
    required this.mosque,
    required this.data,
    this.editing,
  });

  @override
  State<_RewardFormSheet> createState() => _RewardFormSheetState();
}

class _RewardFormSheetState extends State<_RewardFormSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _costCtrl;
  late bool _isActive;
  String? _titleError;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final r = widget.editing;
    _titleCtrl = TextEditingController(text: r?.title ?? '');
    _descCtrl = TextEditingController(text: r?.description ?? '');
    _costCtrl = TextEditingController(text: '${r?.pointsCost ?? 100}');
    _isActive = r?.isActive ?? true;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'اسم الجائزة مطلوب');
      return;
    }
    final cost = int.tryParse(_costCtrl.text.trim()) ??
        (widget.editing?.pointsCost ?? 100);
    final primary = Theme.of(context).colorScheme.primary;
    final messenger = ScaffoldMessenger.of(context);

    if (_isEditing) {
      final r = widget.editing!;
      widget.data.updateReward(
        Reward(
          id: r.id,
          mosqueId: r.mosqueId,
          title: title,
          description: _descCtrl.text.trim(),
          pointsCost: cost,
          isActive: _isActive,
          createdAt: r.createdAt,
        ),
      );
      Navigator.of(context).pop();
    } else {
      final created = widget.data.addReward(
        mosqueId: widget.mosque.id,
        title: title,
        description: _descCtrl.text.trim(),
        pointsCost: cost,
      );
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'تمت إضافة جائزة (${created.title}) بسعر ${created.pointsCost} نقطة',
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
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return MihrabGlassSheetContainer(
      title: _isEditing ? 'تعديل الجائزة' : 'إضافة جائزة',
      icon: _isEditing ? Icons.edit_outlined : Icons.card_giftcard_outlined,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'اسم الجائزة *',
              hint: 'مثال: مصحف المدينة الفاخر',
              prefixIcon: Icons.card_giftcard_outlined,
              errorText: _titleError,
            ),
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _costCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'السعر بالنقاط *',
              hint: 'مثال: 100',
              prefixIcon: Icons.star_outline_rounded,
              prefixIconColor: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'وصف الجائزة (اختياري)',
              prefixIcon: Icons.notes_rounded,
            ),
          ),
          if (_isEditing) ...[
            const SizedBox(height: 12),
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
                  'متاحة للطلب الآن',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                value: _isActive,
                activeThumbColor: primary,
                onChanged: (val) => setState(() => _isActive = val),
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
