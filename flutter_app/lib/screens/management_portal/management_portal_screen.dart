import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../presentation/widgets/mihrab_responsive.dart';
import '../../services/data_service.dart';
import '../../data/help_videos_data.dart';
import '../../widgets/code_scanner_dialog.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import '../help/help_video_sheet.dart';

/// بوابة الإدارة والتفويض بالتصميم الزجاجي الموحّد (Mihrab v2):
/// - تدرّج علوي مدمج يحمل العنوان والوصف وزر «قفل الكل» المضغوط (بنافذة تأكيد زجاجية).
/// - الرتب الخمس داخل كروت زجاجية هادئة (AdminCalmCard) بلا فواصل وبلا إظهار الأكواد من الخارج.
/// - الرتبة المفعّلة تكتفي بشارة «مفوض ومفتوح» واسم الحساب المعتمد وأزرارها.
class ManagementPortalScreen extends StatelessWidget {
  final void Function(int tabIndex)? onNavigateToTab;
  final void Function(ActiveSession session)? onSessionUnlocked;

  /// مسافة سفلية لحساب الشريط السفلي العائم على الهاتف.
  final double bottomPadding;

  const ManagementPortalScreen({
    super.key,
    this.onNavigateToTab,
    this.onSessionUnlocked,
    this.bottomPadding = 24,
  });

  void _scanRole(BuildContext context, {String? targetRole}) {
    showDialog(
      context: context,
      builder: (ctx) => CodeScannerDialog(
        targetRole: targetRole,
        onSessionUnlocked: (session) {
          onSessionUnlocked?.call(session);
        },
      ),
    );
  }

  /// نافذة تأكيد زجاجية موحّدة قبل قفل رتبة واحدة من بوابة التفويض.
  Future<void> _confirmDisconnectRole(
    BuildContext context, {
    required DataService data,
    required String roleKey,
    required String roleTitle,
    required String accountName,
    required String doneMessage,
  }) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'تأكيد قفل الرتبة',
      message:
          'هل تريد قفل جلسة «$roleTitle» ($accountName) على هذا الجهاز؟\nيمكنك إعادة فتحها في أي وقت بمسح رمز الاعتماد مجدداً.',
      confirmLabel: 'نعم، قفل',
      cancelLabel: 'إلغاء',
      isDanger: true,
      icon: Icons.lock_outline_rounded,
    );
    if (confirmed == true && context.mounted) {
      data.disconnectRole(roleKey);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            doneMessage,
            style: AppTypography.font(fontSize: 12.5, color: Colors.white),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// نافذة تأكيد زجاجية (بنفس ستايل نافذة فرز كتب المكتبة) قبل قفل كافة الجلسات.
  Future<void> _confirmLockAll(
    BuildContext context, {
    required DataService data,
    required bool isDark,
    required Color primary,
  }) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        const danger = Color(0xFFEF4444);
        return SafeArea(
          top: false,
          child: Container(
            key: const ValueKey('portalLockAllConfirmSheet'),
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(sheetCtx),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: MihrabGlass.glowingBorder(sheetCtx),
                width: 1.2,
              ),
              boxShadow: MihrabGlass.glowShadows(sheetCtx, floating: true),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: danger.withValues(alpha: isDark ? 0.18 : 0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: danger.withValues(alpha: isDark ? 0.45 : 0.30),
                          ),
                        ),
                        child: const Icon(Icons.lock_reset_rounded, size: 20, color: danger),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'تأكيد قفل الكل',
                          style: AppTypography.font(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: primary.withValues(alpha: 0.14)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'سيتم إنهاء جميع الرتب المفعّلة حالياً على هذا الجهاز وإخفاء تبويباتها حتى تعيد مسح رموزها من جديد.',
                        style: AppTypography.font(
                          fontSize: 13.2,
                          height: 1.55,
                          color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              key: const ValueKey('portalLockAllCancel'),
                              onPressed: () => Navigator.pop(sheetCtx, false),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: isDark
                                    ? Colors.white70
                                    : AppColors.lightTextSecondary,
                                side: BorderSide(
                                  color: primary.withValues(alpha: isDark ? 0.34 : 0.24),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                'إلغاء',
                                style: AppTypography.font(
                                  fontSize: 13.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              key: const ValueKey('portalLockAllConfirm'),
                              onPressed: () => Navigator.pop(sheetCtx, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: danger,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(Icons.lock_rounded, size: 17),
                              label: Text(
                                'نعم، قفل الكل',
                                style: AppTypography.font(
                                  fontSize: 13.2,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed == true && context.mounted) {
      data.disconnectRole('mosque_admin');
      data.disconnectRole('sheikh');
      data.disconnectRole('cashier');
      data.disconnectRole('student');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم إنهاء كافة الجلسات وإعادة إخفاء التبويبات',
            style: AppTypography.font(fontSize: 12.5, color: Colors.white),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    final mosqueSession = data.getSessionForRole('mosque_admin');
    final sheikhSession = data.getSessionForRole('sheikh');
    final cashierSession = data.getSessionForRole('cashier');
    final studentSession = data.getSessionForRole('student');

    // إدارة قسم نسائي تُعرض في قسمها، لا في قسم إدارة مسجد الرجال
    final womenSession = mosqueSession != null && data.branchOfSession(mosqueSession) == 'female'
        ? mosqueSession
        : null;
    final menAdminSession = womenSession == null ? mosqueSession : null;

    final hasAnyAdmin = mosqueSession != null ||
        sheikhSession != null ||
        cashierSession != null ||
        studentSession != null;

    final roles = <_PortalRoleSpec>[
      _PortalRoleSpec(
        id: 'mosque_admin',
        icon: Icons.mosque_rounded,
        title: 'إدارة المسجد ولجان الإشراف',
        description:
            'امسح رمز QR لمدير المسجد لفتح لوحة التحكم الإدارية الكاملة للمسجد، المشايخ، الحلقات، والفعاليات.',
        session: menAdminSession,
        onScan: () => _scanRole(context, targetRole: 'mosque_admin'),
        videoId: HelpVideoIds.mosqueAdmin,
        onOpenTab: () => onNavigateToTab?.call(1),
        onDisconnect: () => _confirmDisconnectRole(
          context,
          data: data,
          roleKey: 'mosque_admin',
          roleTitle: 'إدارة المسجد',
          accountName: menAdminSession?.name ?? '',
          doneMessage: 'تم قفل جلسة مدير المسجد بنجاح',
        ),
      ),
      _PortalRoleSpec(
        id: 'sheikh',
        icon: Icons.menu_book_rounded,
        title: 'الشيخ المحفظ وإدارة الحلقة',
        description:
            'امسح بطاقة اعتماد الشيخ للوصول الفوري إلى سجلات تسميع الطلاب، تسجيل الحضور، وجداول الدروس.',
        session: sheikhSession,
        onScan: () => _scanRole(context, targetRole: 'sheikh'),
        videoId: HelpVideoIds.sheikh,
        onOpenTab: () => onNavigateToTab?.call(2),
        onDisconnect: () => _confirmDisconnectRole(
          context,
          data: data,
          roleKey: 'sheikh',
          roleTitle: 'الشيخ المحفظ وإدارة الحلقة',
          accountName: sheikhSession?.name ?? '',
          doneMessage: 'تم قفل جلسة الشيخ بنجاح',
        ),
      ),
      _PortalRoleSpec(
        id: 'student',
        icon: Icons.school_rounded,
        title: 'الطالب وولي الأمر',
        description:
            'امسح بطاقة الطالب لمتابعة الحفظ والحضور والنقاط وسجل التسميع.',
        session: studentSession,
        onScan: () => _scanRole(context, targetRole: 'student'),
        videoId: HelpVideoIds.parent,
        onOpenTab: () => onNavigateToTab?.call(3),
        onDisconnect: () => _confirmDisconnectRole(
          context,
          data: data,
          roleKey: 'student',
          roleTitle: 'الطالب وولي الأمر',
          accountName: studentSession?.name ?? '',
          doneMessage: 'تم قفل جلسة الطالب بنجاح',
        ),
      ),
      _PortalRoleSpec(
        id: 'cashier',
        icon: Icons.point_of_sale_rounded,
        title: 'أمين الصندوق وصراف الجوائز',
        description:
            'امسح كود الاعتماد المالي الممنوح لك (CSH-) لصرف مكافآت الطلاب واستبدال قسائم الجوائز فورياً.',
        session: cashierSession,
        onScan: () => _scanRole(context, targetRole: 'cashier'),
        videoId: HelpVideoIds.cashier,
        onOpenTab: () => onNavigateToTab?.call(5),
        onDisconnect: () => _confirmDisconnectRole(
          context,
          data: data,
          roleKey: 'cashier',
          roleTitle: 'أمين الصندوق وصراف الجوائز',
          accountName: cashierSession?.name ?? '',
          doneMessage: 'تم قفل جلسة صراف الجوائز بنجاح',
        ),
      ),
      _PortalRoleSpec(
        id: 'women_branch',
        icon: Icons.female_rounded,
        title: 'القسم النسائي (إدارة النساء)',
        description:
            'لمديرة القسم النسائي: امسحي رمز التسليم (WMV-) الذي تصدره إدارة المسجد نفسه من لوحة الإدارة. '
            'يُنشئ إدارة نسائية مستقلة تماماً بكودها الخاص، ولا يُقبل هنا أي رمز آخر.',
        session: womenSession,
        onScan: () => _scanRole(context, targetRole: CodeScannerDialog.womenBranchTarget),
        videoId: HelpVideoIds.women,
        onOpenTab: () => onNavigateToTab?.call(1),
        onDisconnect: () => _confirmDisconnectRole(
          context,
          data: data,
          roleKey: 'mosque_admin',
          roleTitle: 'القسم النسائي',
          accountName: womenSession?.name ?? '',
          doneMessage: 'تم قفل جلسة إدارة القسم النسائي بنجاح',
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // التدرّج العلوي المدمج: العنوان والوصف وزر «قفل الكل» المضغوط فوق الفاصل
            Container(
              key: const ValueKey('portalHeaderGradient'),
              decoration: MihrabGlass.pageTopGradient(context),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: MihrabGlass.cardFill(context),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: MihrabGlass.glowingBorder(context),
                                  width: 1.15,
                                ),
                              ),
                              child: Icon(
                                Icons.security_rounded,
                                color: primary,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'بوابة الإدارة والتفويض',
                                    style: AppTypography.font(
                                      fontSize: 19.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.25,
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.lightTextPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'المنظومة مصممة بحيث تظهر لك التبويبات والصلاحيات فور مسح رمز الاعتماد المخصص لرتبتك.',
                                    style: AppTypography.font(
                                      fontSize: 12.2,
                                      height: 1.45,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.lightTextSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (hasAnyAdmin) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: InkWell(
                              key: const ValueKey('portalLockAllButton'),
                              borderRadius: BorderRadius.circular(11),
                              onTap: () => _confirmLockAll(
                                context,
                                data: data,
                                isDark: isDark,
                                primary: primary,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withValues(
                                    alpha: isDark ? 0.14 : 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: const Color(0xFFEF4444).withValues(
                                      alpha: isDark ? 0.45 : 0.34,
                                    ),
                                    width: 0.9,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.lock_reset_rounded,
                                      size: 16,
                                      color: Color(0xFFEF4444),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'قفل الكل',
                                      style: AppTypography.font(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFFEF4444),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // جسم الشاشة: الرتب داخل كروت زجاجية هادئة (قائمة على الهاتف، وشبكة عمودين على سطح المكتب)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
                  child: MihrabResponsiveGrid(
                    maxColumns: 2,
                    twoColAt: 680,
                    horizontalGap: 14,
                    verticalGap: 12,
                    equalRowHeight: true,
                    children: [
                      for (final role in roles)
                        _buildRoleCard(
                          context: context,
                          isDark: isDark,
                          primary: primary,
                          role: role,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// كرت رتبة واحدة بالتصميم الزجاجي الهادئ (AdminCalmCard) وبلا إظهار الكود من الخارج.
  Widget _buildRoleCard({
    required BuildContext context,
    required bool isDark,
    required Color primary,
    required _PortalRoleSpec role,
  }) {
    final isUnlocked = role.session != null;

    return AdminCalmCard(
      key: ValueKey('portalRoleSection_${role.id}'),
      borderRadius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // مربع الأيقونة الزجاجي
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isUnlocked
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.11 : 0.07),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: isUnlocked
                        ? primary
                        : primary.withValues(alpha: isDark ? 0.32 : 0.22),
                    width: 1.1,
                  ),
                ),
                child: Icon(
                  role.icon,
                  size: 22,
                  color: isUnlocked
                      ? Colors.white
                      : (isDark ? Colors.white70 : primary.withValues(alpha: 0.85)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            role.title,
                            style: AppTypography.font(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isUnlocked
                                  ? (isDark ? Colors.white : primary)
                                  : (isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: isUnlocked
                                ? primary
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.07)
                                    : Colors.black.withValues(alpha: 0.045)),
                            borderRadius: BorderRadius.circular(AppRadius.rPill),
                            border: Border.all(
                              color: isUnlocked
                                  ? primary
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : Colors.black.withValues(alpha: 0.09)),
                              width: 0.9,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isUnlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                                size: 12.5,
                                color: isUnlocked
                                    ? Colors.white
                                    : (isDark ? Colors.white54 : Colors.black45),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isUnlocked ? 'مفوض ومفتوح' : 'غير مفعل',
                                style: AppTypography.font(
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w800,
                                  color: isUnlocked
                                      ? Colors.white
                                      : (isDark ? Colors.white60 : Colors.black54),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isUnlocked) ...[
                      const SizedBox(height: 5),
                      Text(
                        'الحساب المعتمد: ${role.session!.name}',
                        style: AppTypography.font(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white.withValues(alpha: 0.92) : primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            isUnlocked
                ? 'تم فتح التبويب المخصص بنجاح وأصبح متاحاً للتنقل المباشر من قائمة التنقل.'
                : role.description,
            style: AppTypography.font(
              fontSize: 12.4,
              height: 1.5,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (!isUnlocked)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: role.onScan,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.qr_code_scanner, size: 18),
                    label: Text(
                      'مسح رمز QR أو إدخال الكود',
                      style: AppTypography.font(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                )
              else ...[
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: role.onOpenTab,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      padding: const EdgeInsets.symmetric(vertical: 11.5),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(
                      'الانتقال إلى التبويب المخصص',
                      style: AppTypography.font(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: role.onDisconnect,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFEF4444),
                    side: BorderSide(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.55),
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11.5),
                  ),
                  icon: const Icon(Icons.lock_rounded, size: 16),
                  label: Text(
                    'قفل',
                    style: AppTypography.font(fontSize: 12.2, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 9),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey('portalVideo_${role.videoId}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => showHelpVideo(context, role.videoId),
              child: Ink(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10.5),
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: MihrabGlass.glowingBorder(context),
                    width: 1.15,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.play_circle_outline_rounded,
                      size: 19,
                      color: primary,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'شاهد فيديو شرح هذه الرتبة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 12.6,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PortalRoleSpec {
  final String id;
  final IconData icon;
  final String title;
  final String description;
  final ActiveSession? session;
  final VoidCallback onScan;
  final VoidCallback onOpenTab;
  final VoidCallback onDisconnect;
  final String videoId;

  const _PortalRoleSpec({
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    required this.session,
    required this.onScan,
    required this.onOpenTab,
    required this.onDisconnect,
    required this.videoId,
  });
}
