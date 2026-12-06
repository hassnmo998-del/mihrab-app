import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/widgets.dart';
import '../../../services/data_service.dart';
import '../../../services/initiative_schedule.dart';
import '../../shared/initiative_attendance_board.dart';
import '../dialogs/admin_initiative_form_dialog.dart';

/// تبويب «المبادرات» في لوحة إدارة المسجد:
/// - إنشاء وتعديل وأرشفة وحذف المبادرات مع فلترة وبحث عند تعددها.
/// - رصد حضور أي مبادرة لكل طلابها في المسجد وترتيبها بالحضور مباشرة.
class AdminInitiativesTab extends StatefulWidget {
  final Mosque mosque;
  final List<Sheikh> sheikhs;
  final List<Halaqa> halaqat;
  final List<Student> allStudents;
  final bool isDark;

  const AdminInitiativesTab({
    super.key,
    required this.mosque,
    required this.sheikhs,
    required this.halaqat,
    required this.allStudents,
    this.isDark = false,
  });

  @override
  State<AdminInitiativesTab> createState() => _AdminInitiativesTabState();
}

class _AdminInitiativesTabState extends State<AdminInitiativesTab> {
  int _section = 0; // 0: إدارة المبادرات، 1: رصد الحضور والترتيب
  String _statusFilter = 'all'; // 'all', 'active', 'archived'
  String _searchQuery = '';
  String? _focusedInitiativeId;

  void _confirmDelete(BuildContext context, DataService data, Initiative init) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف المبادرة', style: AppTypography.dialogTitle(context)),
        content: Text(
          'هل أنت متأكد من حذف مبادرة "${init.name}" وسجل حضورها؟\n'
          'للاحتفاظ بالسجل التاريخي والترتيب يمكنك اختيار «إنهاء / أرشفة» بدل الحذف.',
          style: AppTypography.verveSubtitle(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('إلغاء', style: AppTypography.buttonText(color: AppColors.terracottaPrimary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: const StadiumBorder(),
            ),
            onPressed: () {
              data.deleteInitiative(init.id);
              if (_focusedInitiativeId == init.id) {
                setState(() => _focusedInitiativeId = null);
              }
              Navigator.pop(ctx);
            },
            child: Text('حذف نهائي', style: AppTypography.buttonText()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final allInitiatives = data.getInitiatives(mosqueId: widget.mosque.id);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? Colors.white12 : Colors.black12;

    var filtered = allInitiatives;
    if (_statusFilter == 'active') {
      filtered = filtered.where((i) => i.isActive).toList();
    } else if (_statusFilter == 'archived') {
      filtered = filtered.where((i) => !i.isActive).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered
          .where((i) =>
              i.name.toLowerCase().contains(q) ||
              (i.description?.toLowerCase().contains(q) ?? false))
          .toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // العنوان وزر الإنشاء والتبديل
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                'المبادرات (${allInitiatives.length})',
                style: AppTypography.verveHeaderTitle(context),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  final created = await AdminInitiativeFormDialog.show(
                    context: context,
                    mosque: widget.mosque,
                    sheikhs: widget.sheikhs,
                    halaqat: widget.halaqat,
                    allStudents: widget.allStudents,
                  );
                  if (created != null && mounted) {
                    setState(() => _focusedInitiativeId = created.id);
                  }
                },
                icon: const Icon(Icons.add, size: 18),
                label: Text('إضافة مبادرة جديدة', style: AppTypography.buttonText()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.terracottaPrimary,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                ),
              ),
            ],
          ),
        ),

        // تبديل بين إدارة المبادرات ورصد حضورها
        if (allInitiatives.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  avatar: Icon(
                    Icons.list_alt_rounded,
                    size: 16,
                    color: _section == 0 ? Colors.white : AppColors.terracottaPrimary,
                  ),
                  label: const Text('إدارة المبادرات'),
                  selected: _section == 0,
                  selectedColor: AppColors.terracottaPrimary,
                  labelStyle: TextStyle(
                    color: _section == 0 ? Colors.white : null,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                  onSelected: (_) => setState(() => _section = 0),
                ),
                ChoiceChip(
                  avatar: Icon(
                    Icons.how_to_reg_rounded,
                    size: 16,
                    color: _section == 1 ? Colors.white : AppColors.goldDark,
                  ),
                  label: const Text('رصد الحضور والترتيب'),
                  selected: _section == 1,
                  selectedColor: AppColors.obsidianEspresso,
                  labelStyle: TextStyle(
                    color: _section == 1 ? Colors.white : null,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                  onSelected: (_) => setState(() => _section = 1),
                ),
              ],
            ),
          ),

        const SizedBox(height: 6),

        if (_section == 1 && allInitiatives.isNotEmpty)
          Expanded(
            child: InitiativeAttendanceBoard(
              initiatives: allInitiatives,
              halaqat: widget.halaqat,
              initialInitiativeId: _focusedInitiativeId,
              recorderLabel: 'إدارة ${widget.mosque.name}',
              isDark: isDark,
            ),
          )
        else ...[
          // شريط الفلترة والبحث عند وجود أكثر من مبادرة
          if (allInitiatives.length > 1)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: LayoutBuilder(
                builder: (ctx, c) {
                  final narrow = c.maxWidth < 540;
                  final search = TextField(
                    decoration: const InputDecoration(
                      hintText: 'بحث باسم المبادرة...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  );
                  final statusDrop = DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _statusFilter,
                    decoration: const InputDecoration(
                      labelText: 'الحالة',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('الكل', overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 'active', child: Text('النشطة فقط', overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: 'archived', child: Text('المنتهية / المؤرشفة', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _statusFilter = v ?? 'all'),
                  );
                  if (narrow) {
                    return Column(
                      children: [
                        search,
                        const SizedBox(height: 8),
                        statusDrop,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 3, child: search),
                      const SizedBox(width: 10),
                      Expanded(flex: 2, child: statusDrop),
                    ],
                  );
                },
              ),
            ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () => data.syncWithSupabase(),
              child: filtered.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.16),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              allInitiatives.isEmpty
                                  ? 'لا توجد مبادرات مسجلة بعد. أضف أول مبادرة لمتابعة حضورها بشكل مستقل (مثل مبادرة صلاة الفجر).'
                                  : 'لا توجد مبادرات مطابقة للتصفية الحالية',
                              style: AppTypography.verveSubtitle(context),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, thickness: 0.8, color: dividerColor),
                      itemBuilder: (ctx, idx) {
                        final init = filtered[idx];
                        final serial = (idx + 1).toString().padLeft(2, '0');
                        final includedCount = data.getStudentsForInitiative(init).length;
                        final timing = InitiativeSchedule.formatTiming(init);
                        final period = InitiativeSchedule.formatPeriod(init);

                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final isNarrow = constraints.maxWidth < 650;

                            final actions = Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.terracottaPrimary,
                                    side: BorderSide(color: AppColors.terracottaPrimary),
                                    shape: const StadiumBorder(),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  ),
                                  icon: const Icon(Icons.how_to_reg_rounded, size: 16),
                                  label: Text(
                                    'رصد الحضور',
                                    style: AppTypography.buttonText(color: AppColors.terracottaPrimary),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _focusedInitiativeId = init.id;
                                      _section = 1;
                                    });
                                  },
                                ),
                                IconButton(
                                  tooltip: 'تعديل المبادرة',
                                  icon: Icon(Icons.edit_outlined, color: AppColors.goldDark, size: 20),
                                  onPressed: () => AdminInitiativeFormDialog.show(
                                    context: context,
                                    mosque: widget.mosque,
                                    initiative: init,
                                    sheikhs: widget.sheikhs,
                                    halaqat: widget.halaqat,
                                    allStudents: widget.allStudents,
                                  ),
                                ),
                                IconButton(
                                  tooltip: init.isActive ? 'إنهاء / أرشفة' : 'إعادة تفعيل',
                                  icon: Icon(
                                    init.isActive
                                        ? Icons.archive_outlined
                                        : Icons.unarchive_outlined,
                                    color: init.isActive ? Colors.blueGrey : Colors.green.shade700,
                                    size: 20,
                                  ),
                                  onPressed: () =>
                                      data.toggleInitiativeActive(init.id, !init.isActive),
                                ),
                                IconButton(
                                  tooltip: 'حذف المبادرة',
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent, size: 20),
                                  onPressed: () => _confirmDelete(context, data, init),
                                ),
                              ],
                            );

                            final details = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(init.name, style: AppTypography.verveTitle(context)),
                                if (init.description != null && init.description!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(init.description!, style: AppTypography.verveSubtitle(context)),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  '$timing • ${init.formattedDays}',
                                  style: AppTypography.bodyRegular(context, fontSize: 12.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  period,
                                  style: AppTypography.verveSubtitle(context),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    UnifiedBadge(
                                      label: init.isActive ? 'نشطة' : 'منتهية / مؤرشفة',
                                      backgroundColor: init.isActive
                                          ? Colors.green.withValues(alpha: 0.12)
                                          : Colors.grey.withValues(alpha: 0.18),
                                      textColor: init.isActive
                                          ? Colors.green.shade800
                                          : Colors.grey.shade700,
                                    ),
                                    UnifiedBadge(
                                      label: '$includedCount طالب مشمول',
                                      backgroundColor:
                                          AppColors.terracottaPrimary.withValues(alpha: 0.1),
                                      textColor: AppColors.terracottaPrimary,
                                    ),
                                    UnifiedBadge(
                                      label: init.enableAttendancePoints
                                          ? '+${init.presentPoints} نقطة للحضور'
                                          : 'بدون نقاط',
                                      backgroundColor: init.enableAttendancePoints
                                          ? AppColors.gold.withValues(alpha: 0.15)
                                          : (isDark ? Colors.white10 : const Color(0xFFF1F5F9)),
                                      textColor: init.enableAttendancePoints
                                          ? AppColors.goldDark
                                          : (isDark
                                              ? Colors.white70
                                              : AppColors.obsidianEspresso),
                                    ),
                                  ],
                                ),
                              ],
                            );

                            if (isNarrow) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(
                                          width: 34,
                                          child: Text(serial, style: AppTypography.verveNumber(context)),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(child: details),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(start: 42),
                                      child: actions,
                                    ),
                                  ],
                                ),
                              );
                            }

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 44,
                                    child: Text(serial, style: AppTypography.verveNumber(context)),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(child: details),
                                  const SizedBox(width: 12),
                                  actions,
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ),
        ],
      ],
    );
  }
}
