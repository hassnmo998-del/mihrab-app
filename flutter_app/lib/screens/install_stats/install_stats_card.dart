import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_time.dart';
import '../../../models/install_stats.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../admin/widgets/admin_glass_sheets.dart';

/// «الأجهزة التي عليها التطبيق» بالتصميم الزجاجي الموحّد.
class InstallStatsCard extends StatefulWidget {
  final Future<InstallStats> Function() load;
  final InstallStats? initial;
  final VoidCallback? onEnterSecret;
  final VoidCallback? onHideSection;
  final DateTime Function() clock;

  const InstallStatsCard({
    super.key,
    required this.load,
    this.initial,
    this.onEnterSecret,
    this.onHideSection,
    this.clock = DateTime.now,
  });

  @override
  State<InstallStatsCard> createState() => InstallStatsCardState();
}

class InstallStatsCardState extends State<InstallStatsCard> {
  static final NumberFormat _fmt = NumberFormat('#,##0', 'en');

  InstallStats? _stats;
  InstallStatsError? _error;
  bool _loading = true;
  DateTime? _loadedAt;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) {
      reload();
    } else {
      _stats = initial;
      _loadedAt = widget.clock();
      _loading = false;
    }
  }

  Future<void> reload() async {
    if (mounted) setState(() => _loading = true);
    try {
      final stats = await widget.load();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _error = null;
        _loadedAt = widget.clock();
      });
    } on InstallStatsException catch (e) {
      if (mounted) setState(() => _error = e.error);
    } catch (_) {
      if (mounted) setState(() => _error = InstallStatsError.unavailable);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final stats = _stats;

    return AdminCalmCard(
      key: const ValueKey('installStatsCard'),
      borderRadius: 18,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context, isDark, primary),
          const SizedBox(height: 10),
          if (stats != null) ...[
            if (_error != null) _staleNote(isDark),
            _body(context, stats, isDark, primary),
          ] else if (_error != null)
            _errorView(context, _error!, isDark, primary)
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool isDark, Color primary) {
    final loadedAt = _loadedAt;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, tint: primary),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: primary.withValues(alpha: isDark ? 0.50 : 0.35),
            ),
          ),
          child: Icon(Icons.devices_rounded, size: 19, color: primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الأجهزة التي عليها التطبيق',
                style: AppTypography.font(
                  fontWeight: FontWeight.w800,
                  fontSize: 15.2,
                  color: textPrimary,
                ),
              ),
              if (loadedAt != null)
                Text(
                  'حُدّث ${ArabicTime.clock(loadedAt)}',
                  style: AppTypography.font(
                    fontSize: 11,
                    color: _muted(isDark),
                  ),
                ),
            ],
          ),
        ),
        if (_loading && _stats != null)
          Padding(
            padding: const EdgeInsets.all(10),
            child: SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: primary,
              ),
            ),
          )
        else
          IconButton(
            key: const ValueKey('installStatsRefresh'),
            tooltip: 'تحديث الأرقام',
            icon: Icon(Icons.refresh_rounded, size: 20, color: primary),
            onPressed: _loading ? null : reload,
          ),
        if (widget.onHideSection != null)
          IconButton(
            key: const ValueKey('installStatsHideOwnerSection'),
            tooltip: 'إخفاء قسم أرقام التطبيق',
            icon: Icon(
              Icons.visibility_off_outlined,
              size: 19,
              color: _muted(isDark),
            ),
            onPressed: widget.onHideSection,
          ),
      ],
    );
  }

  Widget _body(
    BuildContext context,
    InstallStats s,
    bool isDark,
    Color primary,
  ) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    if (s.total == 0) {
      return _message(
        isDark,
        icon: Icons.hourglass_empty_rounded,
        text:
            'لم يُعدّ أي جهاز بعد. العدّ يبدأ حين يفتح الناس الإصدار الذي يحمله، '
            'ويصل كل جهاز يتحدّث تباعاً.',
      );
    }

    final days = _chartDays(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _fmt.format(s.installed),
          key: const ValueKey('installStatsInstalled'),
          style: AppTypography.font(
            fontSize: 44,
            height: 1.1,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        Text(
          'ظهر عليها التطبيق خلال آخر 30 يوماً',
          style: AppTypography.font(fontSize: 12.6, color: _muted(isDark)),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _tile('فُتح عليها اليوم', s.openedToday, isDark, primary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child:
                  _tile('فُتح عليها خلال 7 أيام', s.opened7d, isDark, primary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _tile('جديدة هذا الأسبوع', s.new7d, isDark, primary),
            ),
          ],
        ),
        if (s.byPlatform.isNotEmpty) ...[
          _sectionTitle('حسب المنصة', isDark),
          for (final p in s.byPlatform)
            _shareRow(
              InstallStats.platformLabel(p.key),
              p.count,
              s.installed,
              isDark,
              primary,
            ),
        ],
        if (days.length >= 2) ...[
          _sectionTitle('أجهزة فُتح عليها التطبيق، يوماً بيوم', isDark),
          _DailyColumns(days: days, isDark: isDark, primary: primary),
        ],
        if (s.byVersion.isNotEmpty) ...[
          _sectionTitle('حسب الإصدار', isDark),
          for (final v in _versions(s.byVersion))
            _shareRow(v.key, v.count, s.installed, isDark, primary),
        ],
        const SizedBox(height: 12),
        _footnote(s, isDark),
      ],
    );
  }

  List<InstallDay> _chartDays(InstallStats s) {
    final since = s.countingSince;
    if (since == null) return s.daily;
    final first = DateTime(since.year, since.month, since.day)
        .subtract(const Duration(days: 1));
    return s.daily.where((d) => d.day.isAfter(first)).toList();
  }

  List<InstallCount> _versions(List<InstallCount> all) {
    final named = [
      for (final v in all)
        InstallCount(v.key.isEmpty ? 'غير معروف' : 'v${v.key}', v.count),
    ];
    if (named.length <= 5) return named;
    final rest = named.skip(4).fold<int>(0, (sum, v) => sum + v.count);
    return [...named.take(4), InstallCount('أخرى', rest)];
  }

  Widget _tile(String label, int value, bool isDark, Color primary) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.10 : 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: primary.withValues(alpha: isDark ? 0.24 : 0.14),
        ),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _fmt.format(value),
              maxLines: 1,
              style: AppTypography.font(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTypography.font(
              fontSize: 10.6,
              height: 1.25,
              color: _muted(isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text, bool isDark) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          text,
          style: AppTypography.font(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white70 : AppColors.lightTextPrimary,
          ),
        ),
      );

  Widget _shareRow(
    String label,
    int count,
    int whole,
    bool isDark,
    Color primary,
  ) {
    final share = whole <= 0 ? 0.0 : (count / whole).clamp(0.0, 1.0);
    final percent = (share * 100).round();
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
              Text(
                '${_fmt.format(count)}  ·  $percent%',
                textDirection: TextDirection.ltr,
                style: AppTypography.font(
                  fontSize: 11.8,
                  color: _muted(isDark),
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 7,
              backgroundColor: primary.withValues(alpha: isDark ? 0.18 : 0.12),
              valueColor: AlwaysStoppedAnimation(primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footnote(InstallStats s, bool isDark) {
    final since = s.countingSince;
    final lines = [
      if (since != null)
        'بدأ العدّ في ${ArabicTime.date(since)}، والأجهزة التي لم تتحدّث بعد تُعدّ حين تتحدّث.',
      'الجهاز الذي حُذف منه التطبيق يخرج من العدد بعد 30 يوماً من آخر ظهور له. '
          'على أندرويد يُعدّ الجهاز ولو لم يُفتح التطبيق.',
      'كل الأجهزة منذ بدء العدّ: ${_fmt.format(s.total)}.',
    ];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 15, color: _muted(isDark)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              lines.join('\n'),
              style: AppTypography.font(
                fontSize: 11,
                height: 1.48,
                color: _muted(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _staleNote(bool isDark) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          switch (_error) {
            InstallStatsError.wrongSecret =>
              'كلمة السر لم تعد صالحة، هذه آخر أرقام وصلت.',
            InstallStatsError.tooManyAttempts =>
              'محاولات خاطئة كثيرة، أعد المحاولة بعد دقائق. هذه آخر أرقام وصلت.',
            _ => 'تعذّر التحديث الآن، هذه آخر أرقام وصلت.',
          },
          style: AppTypography.font(
            fontSize: 11.2,
            color: isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A),
          ),
        ),
      );

  Widget _errorView(
    BuildContext context,
    InstallStatsError error,
    bool isDark,
    Color primary,
  ) {
    return switch (error) {
      InstallStatsError.wrongSecret => _message(
          isDark,
          icon: Icons.lock_outline_rounded,
          text: 'كلمة السر المحفوظة على هذا الجهاز لم تعد صالحة.',
          action: widget.onEnterSecret == null
              ? null
              : FilledButton.icon(
                  onPressed: widget.onEnterSecret,
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.key_rounded, size: 17),
                  label: const Text('إدخال كلمة السر'),
                ),
        ),
      InstallStatsError.tooManyAttempts => _message(
          isDark,
          icon: Icons.hourglass_top_rounded,
          text: 'محاولات خاطئة كثيرة. أعد المحاولة بعد دقائق.',
          action: AdminHeaderActionPill(
            label: 'إعادة المحاولة',
            icon: Icons.refresh_rounded,
            onTap: _loading ? () {} : reload,
          ),
        ),
      InstallStatsError.unavailable => _message(
          isDark,
          icon: Icons.cloud_off_rounded,
          text: 'تعذّر الوصول إلى الخادم. تحقق من الإنترنت ثم أعد المحاولة.',
          action: AdminHeaderActionPill(
            label: 'إعادة المحاولة',
            icon: Icons.refresh_rounded,
            onTap: _loading ? () {} : reload,
          ),
        ),
    };
  }

  Widget _message(
    bool isDark, {
    required IconData icon,
    required String text,
    Widget? action,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Icon(icon, size: 30, color: _muted(isDark)),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTypography.font(fontSize: 13, height: 1.5),
          ),
          if (action != null) ...[const SizedBox(height: 10), action],
        ],
      ),
    );
  }

  static Color _muted(bool isDark) =>
      isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
}

class _DailyColumns extends StatelessWidget {
  final List<InstallDay> days;
  final bool isDark;
  final Color primary;

  const _DailyColumns({
    required this.days,
    required this.isDark,
    required this.primary,
  });

  static const double _chartHeight = 92;
  static const double _labelHeight = 16;

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en');
    final peak = days.map((d) => d.opened).fold<int>(0, math.max);
    final peakIndex = days.lastIndexWhere((d) => d.opened == peak);
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final first = days.first.day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _chartHeight + _labelHeight,
          child: LayoutBuilder(
            builder: (context, box) {
              final slot = box.maxWidth / days.length;
              final barWidth = math.max(2.0, math.min(24.0, slot - 2));
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < days.length; i++)
                    SizedBox(
                      width: slot,
                      child: Tooltip(
                        message:
                            '${ArabicTime.weekday(days[i].day)} ${ArabicTime.date(days[i].day)}\n'
                            'فُتح عليها التطبيق: ${fmt.format(days[i].opened)}  ·  ظهرت: ${fmt.format(days[i].seen)}',
                        triggerMode: TooltipTriggerMode.tap,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (i == peakIndex && peak > 0)
                              SizedBox(
                                height: _labelHeight,
                                child: OverflowBox(
                                  maxWidth: 60,
                                  child: Text(
                                    fmt.format(peak),
                                    key: const ValueKey('installStatsPeak'),
                                    textDirection: TextDirection.ltr,
                                    style: AppTypography.font(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: muted,
                                    ),
                                  ),
                                ),
                              ),
                            Container(
                              width: barWidth,
                              height: peak == 0
                                  ? 0
                                  : _chartHeight * days[i].opened / peak,
                              decoration: BoxDecoration(
                                color: primary,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        Container(height: 1, color: isDark ? Colors.white24 : Colors.black12),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              ArabicTime.date(first),
              style: AppTypography.font(fontSize: 10, color: muted),
            ),
            const Spacer(),
            Text(
              'اليوم',
              style: AppTypography.font(fontSize: 10, color: muted),
            ),
          ],
        ),
      ],
    );
  }
}
