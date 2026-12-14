import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_theme.dart';
import '../../models/install_stats.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../services/install_presence.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import 'dev_inbox_section.dart';
import 'install_stats_card.dart';
import 'news_ticker_admin_section.dart';

/// شاشة أرقام التطبيق ورسائل المطوّر (تُستخدم كشاشة مستقلة أو تُدمج داخل لوحة المشرف العام).
class InstallStatsScreen extends StatefulWidget {
  final Future<InstallStats> Function(String secret) load;
  final bool showInbox;

  const InstallStatsScreen({
    super.key,
    this.load = InstallPresence.fetchStats,
    this.showInbox = true,
  });

  static const String secretPrefsKey = 'install_stats_secret';

  @override
  State<InstallStatsScreen> createState() => _InstallStatsScreenState();
}

class _InstallStatsScreenState extends State<InstallStatsScreen> {
  final TextEditingController _secretCtrl = TextEditingController();
  bool _ready = false;
  String? _secret;
  InstallStats? _initial;
  bool _obscure = true;
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    _secretCtrl.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance())
          .getString(InstallStatsScreen.secretPrefsKey);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _secret = (saved?.isEmpty ?? true) ? null : saved;
      _ready = true;
    });
  }

  Future<void> _unlock() async {
    final secret = _secretCtrl.text;
    if (InstallPresence.normalizeSecret(secret).isEmpty) {
      setState(() => _error = 'اكتب كلمة السر');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final stats = await widget.load(secret);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(InstallStatsScreen.secretPrefsKey, secret);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _secret = secret;
        _initial = stats;
        _secretCtrl.clear();
      });
    } on InstallStatsException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = switch (e.error) {
          InstallStatsError.wrongSecret => 'كلمة السر غير صحيحة',
          InstallStatsError.tooManyAttempts =>
            'محاولات خاطئة كثيرة. أعد المحاولة بعد دقائق.',
          InstallStatsError.unavailable =>
            'تعذّر الوصول إلى الخادم. تحقق من الإنترنت.',
        },
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _lock() async {
    try {
      (await SharedPreferences.getInstance())
          .remove(InstallStatsScreen.secretPrefsKey);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _secret = null;
      _initial = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final secret = _secret;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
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
                      child: Text(
                        'أرقام التطبيق',
                        style: AppTypography.font(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    if (secret != null)
                      AdminHeaderIconPill(
                        key: const ValueKey('installStatsLock'),
                        icon: Icons.lock_rounded,
                        tooltip: 'قفل ونسيان كلمة السر على هذا الجهاز',
                        onTap: _lock,
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: !_ready
                ? Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: primary,
                    ),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: MediaQuery.sizeOf(context).width < 600
                          ? 14
                          : 24,
                      vertical: 14,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: secret == null
                            ? _lockedView(context, isDark, primary)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  InstallStatsCard(
                                    key: ValueKey(secret),
                                    load: () => widget.load(secret),
                                    initial: _initial,
                                    onEnterSecret: _lock,
                                  ),
                                  if (widget.showInbox) ...[
                                    const SizedBox(height: 14),
                                    NewsTickerAdminSection(secret: secret),
                                    const SizedBox(height: 14),
                                    DevInboxSection(secret: secret),
                                  ],
                                ],
                              ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _lockedView(BuildContext context, bool isDark, Color primary) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    return AdminCalmCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.lock_outline_rounded, size: 38, color: primary),
          const SizedBox(height: 10),
          Text(
            'هذه الصفحة بكلمة سر',
            textAlign: TextAlign.center,
            style: AppTypography.font(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('installStatsSecret'),
            controller: _secretCtrl,
            obscureText: _obscure,
            enabled: !_checking,
            autocorrect: false,
            enableSuggestions: false,
            textDirection: TextDirection.ltr,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _unlock(),
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'كلمة السر',
            ).copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                tooltip: _obscure ? 'إظهار' : 'إخفاء',
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              key: const ValueKey('installStatsSecretError'),
              textAlign: TextAlign.center,
              style: AppTypography.font(
                color: Colors.redAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('installStatsUnlock'),
            onPressed: _checking ? null : _unlock,
            icon: _checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.lock_open_rounded, size: 18),
            label: const Text('فتح'),
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
