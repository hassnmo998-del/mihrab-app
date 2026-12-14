import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_theme.dart';
import '../main.dart';
import '../models/models.dart';
import '../presentation/blocs/theme/theme_cubit.dart';
import '../presentation/blocs/theme/theme_state.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../services/app_update_service.dart';
import '../services/data_service.dart';
import '../services/help_state.dart';
import '../widgets/code_scanner_dialog.dart';
import '../widgets/update_dialog.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'help/help_center_screen.dart';
import 'super_admin_screen.dart';

/// شاشة الإعدادات والحساب بالتصميم الزجاجي النظيف الموحّد:
/// - ترويسة متدرّجة مدمجة بلا AppBar تقليدي ولا حشو نصي.
/// - إدارة الحسابات والرتب: تسجيل خروج مستقل لكل قسم بتأكيد زجاجي + خروج من الكل بتأكيد.
/// - بطاقة واحدة مرتّبة للمظهر والخطوط والألوان.
/// - المساعدة والتواصل، التحديثات، والموقع الرسمي.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String _websiteUrl = 'https://hassnmo998-del.github.io/mihrab-app/';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (AppUpdateService.instance.state == SilentUpdateState.idle &&
          AppUpdateService.instance.latestInfo == null) {
        AppUpdateService.instance.checkAndDownload();
      }
    });
  }

  Future<void> _manualCheckUpdate() async {
    final info = await AppUpdateService.instance.checkAndPromptUpdate(
      context: context,
    );
    if (!mounted) return;
    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'أنت تستخدم أحدث إصدار حالياً (v${AppUpdateService.currentVersion})',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  TextStyle _previewStyle(
    String fontFamily,
    double size,
    FontWeight weight,
    Color color,
  ) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocBuilder<ThemeCubit, ThemeState>(
        builder: (context, themeState) {
          final cubit = context.read<ThemeCubit>();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ترويسة التدرّج العلوي المدمجة
              Container(
                decoration: MihrabGlass.pageTopGradient(context),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: Row(
                          children: [
                            if (Navigator.canPop(context)) ...[
                              AdminHeaderIconPill(
                                key: const ValueKey('settingsBackButton'),
                                tooltip: 'رجوع',
                                icon: Icons.arrow_back_rounded,
                                onTap: () => Navigator.of(context).pop(),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'الإعدادات',
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        height: 1.2,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  // زر تبديل الوضع الليلي / النهاري بجانب عنوان الإعدادات مباشرة
                                  Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      key: const ValueKey('settingsThemeToggleButton'),
                                      borderRadius: BorderRadius.circular(AppRadius.rPill),
                                      onTap: () {
                                        final nextDark = !isDark;
                                        context.read<DataService>().setDarkMode(nextDark);
                                        cubit.setTheme(nextDark);
                                      },
                                      child: Tooltip(
                                        message: isDark ? 'التبديل إلى الوضع النهاري' : 'التبديل إلى الوضع الليلي',
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: MihrabGlass.cardFill(context, highlighted: true),
                                            borderRadius: BorderRadius.circular(AppRadius.rPill),
                                            border: Border.all(
                                              color: MihrabGlass.glowingBorder(
                                                context,
                                                highlighted: true,
                                              ),
                                              width: 1.1,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                isDark
                                                    ? Icons.light_mode_rounded
                                                    : Icons.dark_mode_rounded,
                                                size: 16.5,
                                                color: isDark
                                                    ? AppColors.sunsetGlow
                                                    : primary,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                isDark ? 'نهاري' : 'ليلي',
                                                style: AppTypography.font(
                                                  fontSize: 11.8,
                                                  fontWeight: FontWeight.w800,
                                                  color: textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 64),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final accountCard =
                          _buildAccountSection(context, isDark, primary);
                      final appearanceCard = _buildAppearanceSection(
                        context,
                        cubit,
                        themeState,
                        isDark,
                        primary,
                      );
                      final helpCard =
                          _buildHelpSection(context, isDark, primary);
                      final versionCard = _buildVersionAndWebsiteSection(
                        context,
                        isDark,
                        primary,
                      );

                      if (constraints.maxWidth >= 860) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      helpCard,
                                      const SizedBox(height: 14),
                                      appearanceCard,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      versionCard,
                                      const SizedBox(height: 14),
                                      accountCard,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              helpCard,
                              const SizedBox(height: 14),
                              appearanceCard,
                              const SizedBox(height: 14),
                              versionCard,
                              const SizedBox(height: 14),
                              accountCard,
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
        },
      ),
    );
  }

  /// بطاقة الحساب والأقسام المفعّلة مع خروج مستقل بتأكيد لكل قسم + خروج من الكل بتأكيد.
  Widget _buildAccountSection(
    BuildContext context,
    bool isDark,
    Color primary,
  ) {
    final data = context.watch<DataService>();
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);
    final dangerColor =
        isDark ? const Color(0xFFD97E7E) : const Color(0xFFC53B3B);

    final entries = <_AccountEntry>[];

    final mosqueSession = data.getSessionForRole('mosque_admin');
    if (mosqueSession != null) {
      final isWomen = data.branchOfSession(mosqueSession) == 'female';
      entries.add(
        _AccountEntry(
          key: 'mosque_admin',
          roleLabel: isWomen ? 'القسم النسائي' : 'إدارة المسجد',
          name: mosqueSession.name,
          icon: isWomen ? Icons.female_rounded : Icons.mosque_outlined,
          onLogout: () => _confirmSingleLogout(
            context,
            title: isWomen ? 'خروج من القسم النسائي' : 'خروج من إدارة المسجد',
            message:
                'هل تريد تسجيل الخروج من «${isWomen ? 'القسم النسائي' : 'إدارة المسجد'}» (${mosqueSession.name})؟',
            onConfirm: () {
              data.disconnectRole('mosque_admin');
              _showSnack(context, 'تم تسجيل الخروج من إدارة المسجد');
            },
          ),
        ),
      );
    }

    final sheikhSession = data.getSessionForRole('sheikh');
    if (sheikhSession != null) {
      entries.add(
        _AccountEntry(
          key: 'sheikh',
          roleLabel: 'إدارة الحلقة',
          name: sheikhSession.name,
          icon: Icons.menu_book_outlined,
          onLogout: () => _confirmSingleLogout(
            context,
            title: 'خروج من إدارة الحلقة',
            message:
                'هل تريد تسجيل الخروج من جلسة المحفظ (${sheikhSession.name})؟',
            onConfirm: () {
              data.disconnectRole('sheikh');
              _showSnack(context, 'تم تسجيل الخروج من إدارة الحلقة');
            },
          ),
        ),
      );
    }

    final cashierSession = data.getSessionForRole('cashier');
    if (cashierSession != null) {
      entries.add(
        _AccountEntry(
          key: 'cashier',
          roleLabel: 'صراف الجوائز',
          name: cashierSession.name,
          icon: Icons.point_of_sale_outlined,
          onLogout: () => _confirmSingleLogout(
            context,
            title: 'خروج من صراف الجوائز',
            message:
                'هل تريد تسجيل الخروج من جلسة الصراف (${cashierSession.name})؟',
            onConfirm: () {
              data.disconnectRole('cashier');
              _showSnack(context, 'تم تسجيل الخروج من صراف الجوائز');
            },
          ),
        ),
      );
    }

    final studentSessions = data.getStudentSessions();
    if (studentSessions.isNotEmpty) {
      for (final s in studentSessions) {
        final sid = s.studentId ?? s.code;
        entries.add(
          _AccountEntry(
            key: 'student_$sid',
            roleLabel: 'ملف الطالب',
            name: s.name,
            icon: Icons.school_outlined,
            onLogout: () => _confirmSingleLogout(
              context,
              title: 'إلغاء ربط ملف الطالب',
              message:
                  'هل تريد إزالة ملف الطالب (${s.name}) من هذا الجهاز؟\nيمكنك إعادة ربطه في أي وقت عبر الباركود.',
              onConfirm: () {
                data.removeStudentSession(sid);
                _showSnack(context, 'تم إلغاء ربط ملف (${s.name})');
              },
            ),
          ),
        );
      }
    } else {
      final fallbackStudent = data.getSessionForRole('student');
      if (fallbackStudent != null) {
        entries.add(
          _AccountEntry(
            key: 'student',
            roleLabel: 'ملف الطالب',
            name: fallbackStudent.name,
            icon: Icons.school_outlined,
            onLogout: () => _confirmSingleLogout(
              context,
              title: 'خروج من ملف الطالب',
              message: 'هل تريد تسجيل الخروج من ملف (${fallbackStudent.name})؟',
              onConfirm: () {
                data.disconnectRole('student');
                _showSnack(context, 'تم تسجيل الخروج من ملف الطالب');
              },
            ),
          ),
        );
      }
    }

    final superAdminSession = data.getSessionForRole('super_admin');
    if (superAdminSession != null) {
      entries.add(
        _AccountEntry(
          key: 'super_admin',
          roleLabel: 'المشرف العام',
          name: superAdminSession.name,
          icon: Icons.security_rounded,
          onLogout: () => _confirmSingleLogout(
            context,
            title: 'خروج من المشرف العام',
            message: 'هل تريد تسجيل الخروج من لوحة المشرف العام على هذا الجهاز؟',
            onConfirm: () {
              data.disconnectRole('super_admin');
              _showSnack(context, 'تم تسجيل الخروج من المشرف العام');
            },
          ),
        ),
      );
    }

    final hasAny = entries.isNotEmpty || data.currentSession != null;

    void openScanner() {
      showDialog(
        context: context,
        builder: (ctx) => CodeScannerDialog(
          onSessionUnlocked: (ActiveSession session) {
            if (!mounted) return;
            if (session.role == 'super_admin') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SuperAdminScreen()),
              );
              return;
            }
            MainShell.targetTabNotifier.value = switch (session.role) {
              'student' => 'student',
              'sheikh' => 'sheikh',
              'mosque_admin' => 'mosque_admin',
              'cashier' => 'cashier',
              _ => 'events',
            };
            Navigator.of(context).pop();
          },
        ),
      );
    }

    return AdminCalmCard(
      key: const ValueKey('settingsAccountSection'),
      borderRadius: 18,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: primary),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.50 : 0.35),
                  ),
                ),
                child: Icon(
                  hasAny
                      ? Icons.verified_user_outlined
                      : Icons.person_outline_rounded,
                  color: primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الحساب والأقسام',
                      style: AppTypography.font(
                        fontSize: 15.2,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasAny
                          ? '${entries.length} قسم مفعّل على هذا الجهاز'
                          : 'وضع الزائر العام',
                      style: AppTypography.font(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (!hasAny) ...[
            const SizedBox(height: 13),
            AdminHeaderActionPill(
              label: 'تسجيل الدخول بمسح كود QR',
              icon: Icons.qr_code_scanner_rounded,
              filled: true,
              onTap: openScanner,
            ),
          ] else ...[
            if (entries.isNotEmpty) ...[
              const SizedBox(height: 12),
              Divider(height: 1, thickness: 0.9, color: hairline),
              const SizedBox(height: 8),
              for (int i = 0; i < entries.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Divider(height: 1, thickness: 0.7, color: hairline),
                  ),
                Row(
                  children: [
                    Icon(
                      entries[i].icon,
                      size: 18,
                      color: primary.withValues(alpha: 0.88),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entries[i].roleLabel,
                            style: AppTypography.font(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            entries[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 11.6,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: ValueKey('settingsLogoutRole_${entries[i].key}'),
                        borderRadius: BorderRadius.circular(10),
                        onTap: entries[i].onLogout,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: dangerColor.withValues(
                              alpha: isDark ? 0.14 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: dangerColor.withValues(
                                alpha: isDark ? 0.36 : 0.26,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.logout_rounded,
                                size: 14,
                                color: dangerColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'خروج',
                                style: AppTypography.font(
                                  fontSize: 11.6,
                                  fontWeight: FontWeight.w800,
                                  color: dangerColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 0.9, color: hairline),
            const SizedBox(height: 11),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AdminHeaderActionPill(
                  label: 'إضافة رتبة',
                  icon: Icons.qr_code_scanner_rounded,
                  onTap: openScanner,
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const ValueKey('settingsLogoutAllButton'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _confirmLogoutAll(context, data),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8.5,
                      ),
                      decoration: BoxDecoration(
                        color: dangerColor.withValues(
                          alpha: isDark ? 0.16 : 0.09,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: dangerColor.withValues(
                            alpha: isDark ? 0.44 : 0.32,
                          ),
                          width: 1.1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.logout_rounded,
                            size: 16,
                            color: dangerColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'خروج من الكل',
                            style: AppTypography.font(
                              fontSize: 12.6,
                              fontWeight: FontWeight.w800,
                              color: dangerColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmSingleLogout(
    BuildContext context, {
    required String title,
    required String message,
    required VoidCallback onConfirm,
  }) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: title,
      message: message,
      confirmLabel: 'تسجيل الخروج',
      cancelLabel: 'تراجع',
      isDanger: true,
      icon: Icons.logout_rounded,
    );
    if (confirmed == true && mounted) {
      onConfirm();
    }
  }

  Future<void> _confirmLogoutAll(
    BuildContext context,
    DataService data,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'تسجيل الخروج من الكل',
      message:
          'سيتم إنهاء جميع الجلسات والأقسام المفعّلة على هذا الجهاز والعودة إلى وضع الزائر العام.\nيمكنك إعادة فتح أي قسم في أي وقت بمسح رمزه.',
      confirmLabel: 'خروج من الكل',
      cancelLabel: 'تراجع',
      isDanger: true,
      icon: Icons.logout_rounded,
    );
    if (confirmed == true && context.mounted) {
      data.logoutCompletely();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
        (route) => false,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تسجيل الخروج من جميع الأقسام بنجاح'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showSnack(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  /// بطاقة واحدة مرتّبة للمعاينة والألوان وحجم الخط ونوعه.
  Widget _buildAppearanceSection(
    BuildContext context,
    ThemeCubit cubit,
    ThemeState themeState,
    bool isDark,
    Color primary,
  ) {
    final currentScale = themeState.fontScale;
    final currentFamily = themeState.fontFamily;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);

    return AdminCalmCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. معاينة مباشرة مضغوطة
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.09 : 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.24 : 0.16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'معاينة حيّة مباشرة',
                        style: AppTypography.font(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w800,
                          color: primary,
                        ),
                      ),
                    ),
                    Text(
                      '${(currentScale * 100).toInt()}% • $currentFamily',
                      style: AppTypography.font(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '﴿ إِنَّ هَٰذَا الْقُرْآنَ يَهْدِي لِلَّتِي هِيَ أَقْوَمُ ﴾',
                  textAlign: TextAlign.center,
                  style: _previewStyle(
                    currentFamily,
                    20 * currentScale,
                    FontWeight.bold,
                    isDark ? AppColors.goldBright : AppColors.obsidianEspresso,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 15),
          Divider(height: 1, thickness: 0.9, color: hairline),
          const SizedBox(height: 14),

          // 2. حجم الخط العام
          Row(
            children: [
              Icon(Icons.text_fields_rounded, size: 18, color: primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'حجم الخط العام',
                  style: AppTypography.font(
                    fontSize: 14.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: MediaQuery.sizeOf(context).width >= 600
                ? [
                    _buildGlassChoice(
                      context,
                      label: 'صغير',
                      selected: (currentScale - 0.85).abs() < 0.01,
                      isDark: isDark,
                      onTap: () => cubit.setFontScale(0.85),
                    ),
                    _buildGlassChoice(
                      context,
                      label: 'متوسط',
                      selected: (currentScale - 1.0).abs() < 0.01,
                      isDark: isDark,
                      onTap: () => cubit.setFontScale(1.0),
                    ),
                    _buildGlassChoice(
                      context,
                      label: 'كبير',
                      selected: currentScale >= 1.10,
                      isDark: isDark,
                      onTap: () => cubit.setFontScale(1.15),
                    ),
                  ]
                : [
                    _buildGlassChoice(
                      context,
                      label: 'صغير',
                      selected: (currentScale - 0.85).abs() < 0.01,
                      isDark: isDark,
                      onTap: () => cubit.setFontScale(0.85),
                    ),
                    _buildGlassChoice(
                      context,
                      label: 'كبير',
                      selected: currentScale >= 0.95,
                      isDark: isDark,
                      onTap: () => cubit.setFontScale(1.0),
                    ),
                  ],
          ),

          const SizedBox(height: 15),
          Divider(height: 1, thickness: 0.9, color: hairline),
          const SizedBox(height: 14),

          // 3. نوع الخط
          Row(
            children: [
              Icon(Icons.font_download_outlined, size: 18, color: primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'نوع وشكل الخط المعتمد',
                  style: AppTypography.font(
                    fontSize: 14.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  cubit.setFontScale(1.0);
                  cubit.setFontFamily('Amiri');
                },
                style: TextButton.styleFrom(
                  foregroundColor: primary,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(
                  'افتراضي',
                  style: AppTypography.font(
                    fontSize: 11.8,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildGlassChoice(
                context,
                label: 'أميري',
                fontFamily: 'Amiri',
                selected: currentFamily == 'Amiri',
                isDark: isDark,
                onTap: () => cubit.setFontFamily('Amiri'),
              ),
              _buildGlassChoice(
                context,
                label: 'تجوال',
                fontFamily: 'Tajawal',
                selected: currentFamily == 'Tajawal',
                isDark: isDark,
                onTap: () => cubit.setFontFamily('Tajawal'),
              ),
              _buildGlassChoice(
                context,
                label: 'كايرو',
                fontFamily: 'Cairo',
                selected: currentFamily == 'Cairo',
                isDark: isDark,
                onTap: () => cubit.setFontFamily('Cairo'),
              ),
            ],
          ),

          const SizedBox(height: 15),
          Divider(height: 1, thickness: 0.9, color: hairline),
          const SizedBox(height: 14),

          // 4. ثيم التطبيق والألوان (دوائر لونية نظيفة بلا عناوين)
          Row(
            children: [
              Icon(Icons.palette_outlined, size: 18, color: primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'ثيم التطبيق والألوان',
                  style: AppTypography.font(
                    fontSize: 14.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 14,
              children: AppColors.palettes.map((pal) {
                final isSelected = themeState.paletteId == pal.id;
                return InkWell(
                  onTap: () => cubit.setPalette(pal.id),
                  customBorder: const CircleBorder(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: pal.gradient,
                      border: Border.all(
                        color: isSelected
                            ? (isDark ? Colors.white : AppColors.goldDark)
                            : Colors.white.withValues(alpha: 0.75),
                        width: isSelected ? 3.0 : 1.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isSelected
                              ? pal.primary.withValues(alpha: 0.50)
                              : Colors.black.withValues(alpha: 0.10),
                          blurRadius: isSelected ? 10 : 5,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: isSelected
                        ? Center(
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.32),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassChoice(
    BuildContext context, {
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
    String? fontFamily,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: selected),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: selected),
              width: selected ? 1.4 : 0.95,
            ),
          ),
          child: Text(
            label,
            style: fontFamily != null
                ? TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? (isDark ? Colors.white : primary)
                        : textSecondary,
                  )
                : AppTypography.font(
                    fontSize: 12.6,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? (isDark ? Colors.white : primary)
                        : textSecondary,
                  ),
          ),
        ),
      ),
    );
  }

  /// بطاقة المساعدة والتواصل.
  Widget _buildHelpSection(BuildContext context, bool isDark, Color primary) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);

    Widget row({
      required Key key,
      required IconData icon,
      required String title,
      required String subtitle,
      required int tab,
      int badgeCount = 0,
    }) {
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => HelpCenterScreen(initialTab: tab)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: primary),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.45 : 0.30),
                  ),
                ),
                child: Icon(icon, size: 19, color: primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.font(
                        fontSize: 14.2,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: AppTypography.font(
                        fontSize: 11.8,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (badgeCount > 0) ...[
                Container(
                  key: const ValueKey('settingsContactUnreadBadge'),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    borderRadius: BorderRadius.circular(AppRadius.rPill),
                  ),
                  child: Text(
                    badgeCount > 99 ? '99+' : '$badgeCount',
                    style: AppTypography.font(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                Icons.chevron_left_rounded,
                size: 19,
                color: primary.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: HelpState.instance,
      builder: (context, _) => AdminCalmCard(
        key: const ValueKey('settingsHelpSection'),
        borderRadius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          children: [
            row(
              key: const ValueKey('settingsLearn'),
              icon: Icons.play_circle_outline_rounded,
              title: 'تعلّم استخدام التطبيق',
              subtitle: 'فيديوهات قصيرة تعمل بلا إنترنت',
              tab: 0,
            ),
            Divider(height: 1, thickness: 0.9, color: hairline),
            row(
              key: const ValueKey('settingsContactDeveloper'),
              icon: Icons.support_agent_rounded,
              title: 'تواصل مع المطوّر',
              subtitle: 'ملاحظة أو اقتراح؟ راسلنا مباشرة',
              tab: 1,
              badgeCount: HelpState.instance.unreadReplyCount,
            ),
          ],
        ),
      ),
    );
  }

  /// بطاقة الإصدار والتحديثات والموقع الرسمي (بلا مدخل أرقام التطبيق — نُقل إلى لوحة المشرف العام).
  Widget _buildVersionAndWebsiteSection(
    BuildContext context,
    bool isDark,
    Color primary,
  ) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);
    final okColor =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final goldColor =
        isDark ? const Color(0xFFE0B866) : const Color(0xFFA6782A);

    return ListenableBuilder(
      listenable: AppUpdateService.instance,
      builder: (context, _) {
        final service = AppUpdateService.instance;
        final state = service.state;
        final latest = service.latestInfo;

        return AdminCalmCard(
          borderRadius: 18,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.system_update_rounded, size: 19, color: primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'التطبيق والتحديثات',
                      style: AppTypography.font(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    key: const ValueKey('versionBadge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: isDark ? 0.18 : 0.11),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: primary.withValues(alpha: isDark ? 0.42 : 0.28),
                      ),
                    ),
                    child: Text(
                      'v${AppUpdateService.currentVersion}',
                      style: AppTypography.font(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (state == SilentUpdateState.checking)
                Row(
                  children: [
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primary,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'جارٍ التحقق من وجود إصدار جديد...',
                        style: AppTypography.font(
                          fontSize: 12.6,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ],
                )
              else if (state == SilentUpdateState.updateAvailable &&
                  latest != null &&
                  service.isNewerVersion(
                    latest.version,
                    AppUpdateService.currentVersion,
                  ))
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'يتوفر إصدار جديد: v${latest.version}',
                      style: AppTypography.font(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: goldColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AdminHeaderActionPill(
                          label: 'تفاصيل التحديث',
                          icon: Icons.info_outline_rounded,
                          onTap: () => UpdateDialog.show(context, latest, service),
                        ),
                        AdminHeaderActionPill(
                          label: 'تنزيل التحديث',
                          icon: Icons.download_rounded,
                          filled: true,
                          onTap: () => service.startDownload(latest),
                        ),
                      ],
                    ),
                  ],
                )
              else if (state == SilentUpdateState.downloading)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            service.isWaitingForNetwork
                                ? 'بانتظار الاتصال بالإنترنت...'
                                : 'جارٍ تنزيل التحديث...',
                            style: AppTypography.font(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          service.formattedProgress,
                          style: AppTypography.font(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: service.downloadProgress > 0
                            ? service.downloadProgress
                            : null,
                        minHeight: 7,
                        backgroundColor: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.07),
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      service.isWaitingForNetwork
                          ? '${service.formattedSize} • ما نزل محفوظ ويُستكمل تلقائياً عند عودة الاتصال'
                          : '${service.formattedSize} • يستمر التنزيل في الخلفية حتى يكتمل',
                      style: AppTypography.font(
                        fontSize: 11.4,
                        color: textSecondary,
                      ),
                    ),
                  ],
                )
              else if (state == SilentUpdateState.readyToInstall)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: okColor,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'التحديث جاهز للتثبيت',
                            style: AppTypography.font(
                              fontSize: 13.6,
                              fontWeight: FontWeight.w800,
                              color: okColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () => service.installDownloadedUpdate(),
                      icon: Icon(
                        !kIsWeb && Platform.isAndroid
                            ? Icons.system_update_rounded
                            : Icons.restart_alt_rounded,
                        size: 18,
                      ),
                      label: Text(
                        !kIsWeb && Platform.isAndroid
                            ? 'تثبيت التحديث الآن'
                            : 'إعادة التشغيل والتثبيت',
                        style: AppTypography.font(
                          fontSize: 13.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: okColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed: () => service.restartDownload(),
                        child: Text(
                          'إعادة التنزيل من البداية',
                          style: AppTypography.font(
                            fontSize: 11.4,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else if (state == SilentUpdateState.installing)
                Row(
                  children: [
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primary,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'جارٍ فتح مثبت النظام...',
                        style: AppTypography.font(
                          fontSize: 12.8,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (service.statusMessage.isNotEmpty) ...[
                      Text(
                        service.statusMessage,
                        style: AppTypography.font(
                          fontSize: 12.2,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AdminHeaderActionPill(
                        label: 'التحقق من وجود تحديثات',
                        icon: Icons.refresh_rounded,
                        onTap: _manualCheckUpdate,
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 14),
              Divider(height: 1, thickness: 0.9, color: hairline),
              const SizedBox(height: 12),

              // الموقع الرسمي بشكل مضغوط وأنيق
              Row(
                children: [
                  Icon(Icons.language_rounded, size: 19, color: primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الموقع الرسمي لتطبيق محراب',
                      style: AppTypography.font(
                        fontSize: 13.6,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AdminHeaderActionPill(
                    label: 'زيارة الموقع',
                    icon: Icons.open_in_browser_rounded,
                    filled: true,
                    onTap: () async {
                      final uri = Uri.parse(_websiteUrl);
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                  ),
                  AdminHeaderActionPill(
                    label: 'نسخ الرابط',
                    icon: Icons.copy_rounded,
                    onTap: () {
                      Clipboard.setData(const ClipboardData(text: _websiteUrl));
                      _showSnack(context, 'تم نسخ رابط الموقع الرسمي');
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AccountEntry {
  final String key;
  final String roleLabel;
  final String name;
  final IconData icon;
  final VoidCallback onLogout;

  const _AccountEntry({
    required this.key,
    required this.roleLabel,
    required this.name,
    required this.icon,
    required this.onLogout,
  });
}
