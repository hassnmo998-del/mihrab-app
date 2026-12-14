import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_theme.dart';
import '../data/datasources/ministry_remote.dart';
import '../models/install_stats.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../services/data_service.dart';
import '../services/install_presence.dart';
import '../widgets/secret_tap_target.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'install_stats/dev_inbox_section.dart';
import 'install_stats/install_stats_card.dart';
import 'install_stats/install_stats_screen.dart';
import 'install_stats/news_ticker_admin_section.dart';
import 'super_admin/ministry_mosques_section.dart';

/// لوحة تحكم المشرف العام بالتصميم الزجاجي الموحّد:
/// - ترويسة متدرّجة مدمجة مع خروج بتأكيد زجاجي.
/// - حركة سرية (5 نقرات متتالية على عنوان «لوحة المشرف العام») تُظهر قسم «أرقام التطبيق
///   ورسائل المطوّر» داخل الشاشة نفسها بكلمة سر لمرة واحدة وتبقى ظاهرة بعدها على جهاز المالك.
/// - توليد وإدارة أكواد تسجيل المساجد الجديدة ببطاقات زجاجية نظيفة.
/// - إحصائيات المنصة الشاملة المدمجة + المساجد المسجّلة بكودها اللازم وحده.
class SuperAdminScreen extends StatefulWidget {
  final Future<InstallStats> Function(String secret) loadInstallStats;

  /// للتحكم بإظهار صندوق رسائل المطوّر في الاختبارات.
  final bool showDevInbox;

  /// لحقن مصدر بيانات الوزارة في الاختبارات.
  final MinistryRemote? ministryRemote;

  const SuperAdminScreen({
    super.key,
    this.loadInstallStats = InstallPresence.fetchStats,
    this.showDevInbox = true,
    this.ministryRemote,
  });

  /// مفتاح بقاء قسم أرقام التطبيق ظاهراً على جهاز المالك بعد إظهاره مرة واحدة.
  static const String ownerStatsRevealedPrefsKey =
      'super_admin_owner_stats_revealed';

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  String? _currentToken;
  bool _isGenerating = false;

  // حالة قسم أرقام التطبيق المخفي لصاحب المشروع
  bool _ownerStatsRevealed = false;
  String? _ownerStatsSecret;
  InstallStats? _ownerInitialStats;
  final TextEditingController _inlineSecretCtrl = TextEditingController();
  bool _inlineObscure = true;
  bool _inlineChecking = false;
  String? _inlineError;

  final ValueNotifier<int> _refreshTick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _restoreOwnerStatsState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DataService>().syncRegistrationTokens();
    });
  }

  @override
  void dispose() {
    _refreshTick.dispose();
    _inlineSecretCtrl.dispose();
    super.dispose();
  }

  Future<void> _restoreOwnerStatsState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final revealed =
          prefs.getBool(SuperAdminScreen.ownerStatsRevealedPrefsKey) ?? false;
      final savedSecret = prefs.getString(InstallStatsScreen.secretPrefsKey);
      if (!mounted) return;
      setState(() {
        _ownerStatsRevealed = revealed;
        _ownerStatsSecret =
            (savedSecret?.isEmpty ?? true) ? null : savedSecret;
      });
    } catch (_) {}
  }

  /// الحركة السرية: 5 نقرات متتالية على عنوان «لوحة المشرف العام» تفتح نافذة كلمة السر.
  Future<void> _openSecretOwnerRevealSheet() async {
    if (_ownerStatsRevealed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الإحصائيات ظاهرة بالفعل في هذه الشاشة'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final result = await showMihrabGlassSheet<({String? secret, InstallStats? stats})>(
      context: context,
      builder: (_) => _SecretOwnerRevealSheet(
        loadInstallStats: widget.loadInstallStats,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _ownerStatsRevealed = true;
      if (result.secret != null) _ownerStatsSecret = result.secret;
      if (result.stats != null) _ownerInitialStats = result.stats;
    });
  }

  Future<void> _unlockInlineServerSecret() async {
    final secret = _inlineSecretCtrl.text;
    if (InstallPresence.normalizeSecret(secret).isEmpty) {
      setState(() => _inlineError = 'اكتب كلمة سر الخادم للأرقام');
      return;
    }
    setState(() {
      _inlineChecking = true;
      _inlineError = null;
    });
    try {
      final stats = await widget.loadInstallStats(secret);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(InstallStatsScreen.secretPrefsKey, secret);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _ownerStatsSecret = secret;
        _ownerInitialStats = stats;
        _inlineSecretCtrl.clear();
      });
    } on InstallStatsException catch (e) {
      if (!mounted) return;
      setState(
        () => _inlineError = switch (e.error) {
          InstallStatsError.wrongSecret => 'كلمة السر غير صحيحة',
          InstallStatsError.tooManyAttempts =>
            'محاولات خاطئة كثيرة. أعد المحاولة بعد دقائق.',
          InstallStatsError.unavailable =>
            'تعذّر الوصول إلى الخادم. تحقق من الإنترنت.',
        },
      );
    } finally {
      if (mounted) setState(() => _inlineChecking = false);
    }
  }

  Future<void> _clearServerSecret() async {
    try {
      (await SharedPreferences.getInstance())
          .remove(InstallStatsScreen.secretPrefsKey);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _ownerStatsSecret = null;
      _ownerInitialStats = null;
      _inlineError = null;
    });
  }

  Future<void> _confirmHideOwnerSection() async {
    final ok = await showMihrabConfirmSheet(
      context: context,
      title: 'إخفاء الإحصائيات',
      message:
          'سيتم إخفاء إحصائيات المنصة وأرقام التطبيق ورسائل المطوّر من هذه الشاشة حتى تعيد إظهارها برمز المالك مجدداً.',
      confirmLabel: 'إخفاء',
      cancelLabel: 'إلغاء',
      isDanger: false,
      icon: Icons.visibility_off_outlined,
    );
    if (ok != true) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(SuperAdminScreen.ownerStatsRevealedPrefsKey, false);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _ownerStatsRevealed = false);
  }

  Future<void> _confirmLogout(DataService data) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'خروج من المشرف العام',
      message: 'هل تريد تسجيل الخروج من لوحة تحكم المشرف العام على هذا الجهاز؟',
      confirmLabel: 'تسجيل الخروج',
      cancelLabel: 'تراجع',
      isDanger: true,
      icon: Icons.logout_rounded,
    );
    if (confirmed == true && mounted) {
      data.disconnectRole('super_admin');
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmDeleteToken(DataService data, String token) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف كود التسجيل',
      message: 'هل تريد حذف كود التسجيل ($token) قبل استخدامه؟',
      confirmLabel: 'حذف',
      cancelLabel: 'إلغاء',
      isDanger: true,
      icon: Icons.delete_outline_rounded,
    );
    if (confirmed == true && mounted) {
      data.deleteRegistrationToken(token);
      if (_currentToken == token) {
        setState(() => _currentToken = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final tokens = data.getRegistrationTokens();
    final history = data.getTokenUsageHistory();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ترويسة التدرّج العلوي المدمجة (تحوي الحركة السرية على العنوان)
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1140),
                    child: Row(
                      children: [
                        if (Navigator.canPop(context)) ...[
                          AdminHeaderIconPill(
                            tooltip: 'رجوع',
                            icon: Icons.arrow_back_rounded,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: SecretTapTarget(
                            key: const ValueKey('superAdminSecretTrigger'),
                            taps: 5,
                            onTriggered: _openSecretOwnerRevealSheet,
                            child: Text(
                              'لوحة المشرف العام',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AdminHeaderIconPill(
                          key: const ValueKey('superAdminLogoutButton'),
                          tooltip: 'تسجيل الخروج من لوحة المشرف العام',
                          icon: Icons.logout_rounded,
                          onTap: () => _confirmLogout(data),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                _refreshTick.value++;
                await data.syncWithSupabase();
                await data.syncRegistrationTokens();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  MediaQuery.sizeOf(context).width < 600 ? 14 : 24,
                  8,
                  MediaQuery.sizeOf(context).width < 600 ? 14 : 24,
                  32,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1140),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. بطاقة توليد وإدارة أكواد المساجد الجديدة
                        AdminCalmCard(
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
                                      color: MihrabGlass.cardFill(
                                        context,
                                        tint: primary,
                                      ),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: primary.withValues(
                                          alpha: isDark ? 0.50 : 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.qr_code_2_rounded,
                                      size: 20,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'أكواد تسجيل المساجد الجديدة',
                                          style: AppTypography.font(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: textPrimary,
                                          ),
                                        ),
                                        Text(
                                          'صالح للاستخدام مرة واحدة لفتح جامع جديد',
                                          style: AppTypography.font(
                                            fontSize: 11.6,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: AdminHeaderActionPill(
                                  label: _isGenerating
                                      ? 'جارٍ التوليد...'
                                      : 'توليد باركود جديد الآن',
                                  icon: Icons.add_circle_outline_rounded,
                                  filled: true,
                                  onTap: _isGenerating
                                      ? () {}
                                      : () async {
                                          setState(() => _isGenerating = true);
                                          final token = await data
                                              .generateRegistrationToken();
                                          if (!mounted) return;
                                          setState(() {
                                            _currentToken = token;
                                            _isGenerating = false;
                                          });
                                        },
                                ),
                              ),

                              // عرض الباركود المولّد / المحدّد
                              if (_currentToken != null) ...[
                                const SizedBox(height: 14),
                                Divider(
                                  height: 1,
                                  thickness: 0.9,
                                  color: hairline,
                                ),
                                const SizedBox(height: 14),
                                Center(
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: primary.withValues(
                                              alpha: 0.25,
                                            ),
                                          ),
                                        ),
                                        child: QrImageView(
                                          data: _currentToken!,
                                          version: QrVersions.auto,
                                          size: 184,
                                          eyeStyle: QrEyeStyle(
                                            eyeShape: QrEyeShape.square,
                                            color: AppColors.obsidianEspresso,
                                          ),
                                          dataModuleStyle: QrDataModuleStyle(
                                            dataModuleShape:
                                                QrDataModuleShape.square,
                                            color: AppColors.obsidianEspresso,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 10,
                                        runSpacing: 8,
                                        children: [
                                          Text(
                                            _currentToken!,
                                            textDirection: TextDirection.ltr,
                                            style: AppTypography.font(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.5,
                                              color: primary,
                                            ),
                                          ),
                                          AdminHeaderActionPill(
                                            label: 'نسخ كود الباركود',
                                            icon: Icons.copy_rounded,
                                            onTap: () {
                                              Clipboard.setData(
                                                ClipboardData(
                                                  text: _currentToken!,
                                                ),
                                              );
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'تم نسخ كود الباركود بنجاح',
                                                  ),
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                  duration:
                                                      Duration(seconds: 2),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              // الأكواد النشطة غير المستخدمة
                              if (tokens.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Divider(
                                  height: 1,
                                  thickness: 0.9,
                                  color: hairline,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'الأكواد النشطة غير المستخدمة (${tokens.length})',
                                  style: AppTypography.font(
                                    fontSize: 12.6,
                                    fontWeight: FontWeight.w800,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                for (int i = 0; i < tokens.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 6),
                                  _TokenRow(
                                    token: tokens[i],
                                    selected: _currentToken == tokens[i],
                                    isDark: isDark,
                                    primary: primary,
                                    onTap: () => setState(
                                      () => _currentToken = tokens[i],
                                    ),
                                    onCopy: () {
                                      Clipboard.setData(
                                        ClipboardData(text: tokens[i]),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text('تم نسخ الكود'),
                                          behavior: SnackBarBehavior.floating,
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                    onDelete: () =>
                                        _confirmDeleteToken(data, tokens[i]),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),

                        // 2. قسم أرقام التطبيق ورسائل المطوّر (مخفي حتى يُفتح بالحركة السرية + كلمة السر مرة واحدة)
                        if (_ownerStatsRevealed) ...[
                          const SizedBox(height: 16),
                          _buildInlineOwnerStatsSection(
                            context,
                            isDark,
                            primary,
                            textPrimary,
                            textSecondary,
                          ),
                        ],

                        // 3. إحصائيات المنصة الشاملة (مقتصرة على المالك بعد التحقق من رمز المالك عبر الخادم) + المساجد المسجّلة
                        const SizedBox(height: 16),
                        MinistryMosquesSection(
                          history: history,
                          refresh: _refreshTick,
                          remote: widget.ministryRemote,
                          showOverview: _ownerStatsRevealed,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineOwnerStatsSection(
    BuildContext context,
    bool isDark,
    Color primary,
    Color textPrimary,
    Color textSecondary,
  ) {
    final secret = _ownerStatsSecret;
    if (secret != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InstallStatsCard(
            key: ValueKey('ownerInlineStats_$secret'),
            load: () => widget.loadInstallStats(secret),
            initial: _ownerInitialStats,
            onEnterSecret: _clearServerSecret,
            onHideSection: _confirmHideOwnerSection,
          ),
          if (widget.showDevInbox) ...[
            const SizedBox(height: 14),
            NewsTickerAdminSection(secret: secret),
            const SizedBox(height: 14),
            DevInboxSection(secret: secret),
          ],
        ],
      );
    }

    // تم إظهار القسم بكلمة الإظهار المحلية ولم تُحفظ كلمة سر الخادم بعد على هذا الجهاز
    return AdminCalmCard(
      key: const ValueKey('ownerInlineSecretCard'),
      borderRadius: 18,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.devices_rounded, size: 19, color: primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'أرقام التطبيق ورسائل المطوّر',
                  style: AppTypography.font(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إخفاء القسم',
                icon: Icon(
                  Icons.visibility_off_outlined,
                  size: 19,
                  color: textSecondary,
                ),
                onPressed: _confirmHideOwnerSection,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'أدخل كلمة سر الخادم لجلب أرقام الأجهزة وصندوق رسائل المستخدمين وحفظها على هذا الجهاز.',
            style: AppTypography.font(
              fontSize: 12.2,
              height: 1.45,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('ownerInlineServerSecretField'),
            controller: _inlineSecretCtrl,
            obscureText: _inlineObscure,
            enabled: !_inlineChecking,
            autocorrect: false,
            enableSuggestions: false,
            textDirection: TextDirection.ltr,
            onSubmitted: (_) => _unlockInlineServerSecret(),
            style: AppTypography.font(fontSize: 13.8, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'كلمة سر الخادم',
              prefixIcon: Icons.key_rounded,
            ).copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  _inlineObscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () =>
                    setState(() => _inlineObscure = !_inlineObscure),
              ),
            ),
          ),
          if (_inlineError != null) ...[
            const SizedBox(height: 8),
            Text(
              _inlineError!,
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: FontWeight.w700,
                color: Colors.redAccent,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AdminHeaderActionPill(
              label: _inlineChecking ? 'جارٍ الفتح...' : 'فتح الأرقام',
              icon: Icons.lock_open_rounded,
              filled: true,
              onTap: _inlineChecking ? () {} : _unlockInlineServerSecret,
            ),
          ),
        ],
      ),
    );
  }
}

class _TokenRow extends StatelessWidget {
  final String token;
  final bool selected;
  final bool isDark;
  final Color primary;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  const _TokenRow({
    required this.token,
    required this.selected,
    required this.isDark,
    required this.primary,
    required this.onTap,
    required this.onCopy,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final dangerColor =
        isDark ? const Color(0xFFD97E7E) : const Color(0xFFC53B3B);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: selected),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: selected),
              width: selected ? 1.3 : 0.9,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    token,
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: AppTypography.font(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: selected ? primary : textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AdminCardIconAction(
                icon: Icons.copy_rounded,
                tooltip: 'نسخ الكود',
                color: primary,
                onPressed: onCopy,
              ),
              const SizedBox(width: 6),
              AdminCardIconAction(
                icon: Icons.delete_outline_rounded,
                tooltip: 'حذف الكود',
                color: dangerColor,
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecretOwnerRevealSheet extends StatefulWidget {
  final Future<InstallStats> Function(String secret) loadInstallStats;

  const _SecretOwnerRevealSheet({required this.loadInstallStats});

  @override
  State<_SecretOwnerRevealSheet> createState() =>
      _SecretOwnerRevealSheetState();
}

class _SecretOwnerRevealSheetState extends State<_SecretOwnerRevealSheet> {
  final TextEditingController _ctrl = TextEditingController();
  bool _obscure = true;
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final raw = _ctrl.text;
    final norm = InstallPresence.normalizeSecret(raw);
    if (norm.isEmpty) {
      setState(() => _error = 'اكتب رمز المالك');
      return;
    }

    // التحقق عبر الخادم (تجزئة bcrypt في Supabase بلا أي كلمة سر مخزّنة في التطبيق أو المستودع).
    setState(() {
      _checking = true;
      _error = null;
    });

    try {
      final loadedStats = await widget.loadInstallStats(raw);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(SuperAdminScreen.ownerStatsRevealedPrefsKey, true);
        await prefs.setString(InstallStatsScreen.secretPrefsKey, raw);
      } catch (_) {}
      if (!mounted) return;
      Navigator.of(context).pop((secret: raw, stats: loadedStats));
    } on InstallStatsException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = switch (e.error) {
          InstallStatsError.wrongSecret => 'رمز المالك غير صحيح',
          InstallStatsError.tooManyAttempts =>
            'محاولات خاطئة كثيرة. أعد المحاولة بعد دقائق.',
          InstallStatsError.unavailable =>
            'تعذّر التحقق من الخادم. تحقق من الإنترنت وأعد المحاولة.',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذّر التحقق من الخادم. تحقق من الإنترنت وأعد المحاولة.';
      });
    } finally {
      if (mounted) setState(() => _checking = false);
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
      key: const ValueKey('superAdminSecretSheet'),
      title: 'إظهار إحصائيات المنصة والتطبيق',
      icon: Icons.lock_open_rounded,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'أدخل رمز المالك لإظهار إحصائيات المنصة وأرقام الأجهزة ورسائل المستخدمين بشكل دائم على هذا الجهاز.',
            style: AppTypography.font(
              fontSize: 12.8,
              height: 1.5,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('superAdminSecretInput'),
            controller: _ctrl,
            obscureText: _obscure,
            enabled: !_checking,
            autocorrect: false,
            enableSuggestions: false,
            textDirection: TextDirection.ltr,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'كلمة السر',
              prefixIcon: Icons.key_rounded,
            ).copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              key: const ValueKey('superAdminSecretError'),
              textAlign: TextAlign.center,
              style: AppTypography.font(
                fontSize: 12.6,
                fontWeight: FontWeight.w700,
                color: Colors.redAccent,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _checking ? null : () => Navigator.of(context).pop(),
          child: Text(
            'إلغاء',
            style: AppTypography.font(
              fontSize: 13.2,
              fontWeight: FontWeight.w700,
              color: textSecondary,
            ),
          ),
        ),
        ElevatedButton.icon(
          key: const ValueKey('superAdminSecretSubmit'),
          onPressed: _checking ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          ),
          icon: _checking
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.lock_open_rounded, size: 17),
          label: Text(
            'إظهار',
            style: AppTypography.font(
              fontSize: 13.2,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}
