import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../screens/admin/widgets/admin_glass_sheets.dart';
import '../services/news_ticker_service.dart';

/// الشريط الإخباري عن بُعد: يظهر أسفل الهيدر الرئيسي عند تفعيله وضمن وقته المحدّد.
/// - يتحرّك بسلاسة تلقائياً إذا كان النص أطول من العرض المتاح، ويبقى ثابتاً هادئاً إن كان قصيراً.
/// - النقر عليه يعرض كامل النص بوضوح داخل نافذة زجاجية أنيقة.
/// - يعتمد لون الخط الذي اختاره المطوّر من لوحة التحكم.
class NewsTickerBar extends StatefulWidget {
  /// اختياري: لمعاينة الشريط مباشرة في لوحة التحكم أو الاختبارات.
  final NewsTickerConfig? previewConfig;
  final bool showDismiss;

  const NewsTickerBar({
    super.key,
    this.previewConfig,
    this.showDismiss = true,
  });

  @override
  State<NewsTickerBar> createState() => _NewsTickerBarState();
}

class _NewsTickerBarState extends State<NewsTickerBar> {
  final ScrollController _scroll = ScrollController();
  Timer? _marqueeTimer;
  Timer? _scheduleTimer;

  static bool get _timersAllowed =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    if (widget.previewConfig == null) {
      NewsTickerService.instance.addListener(_onServiceChanged);
      if (_timersAllowed) {
        _scheduleTimer = Timer.periodic(
          const Duration(seconds: 30),
          (_) => NewsTickerService.instance.revalidateSchedule(),
        );
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _startMarqueeIfNeeded());
  }

  @override
  void didUpdateWidget(covariant NewsTickerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.previewConfig?.text != widget.previewConfig?.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startMarqueeIfNeeded());
    }
  }

  void _onServiceChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _startMarqueeIfNeeded());
  }

  void _startMarqueeIfNeeded() {
    _marqueeTimer?.cancel();
    _marqueeTimer = null;
    if (!mounted || !_timersAllowed || !_scroll.hasClients) return;
    final maxExtent = _scroll.position.maxScrollExtent;
    if (maxExtent <= 4) return;

    // تمرير لطيف هادئ بمعدل ~32px/ثانية ثم توقّف وجيز وعودة ناعمة للبداية
    const step = 1.4;
    int pauseTicks = 35; // ~1.4 ثانية انتظار قبل البدء
    bool resetting = false;

    _marqueeTimer = Timer.periodic(const Duration(milliseconds: 40), (timer) {
      if (!mounted || !_scroll.hasClients) {
        timer.cancel();
        return;
      }
      final max = _scroll.position.maxScrollExtent;
      if (max <= 4) {
        timer.cancel();
        return;
      }
      if (pauseTicks > 0) {
        pauseTicks--;
        return;
      }
      if (resetting) {
        resetting = false;
        _scroll.jumpTo(0);
        pauseTicks = 35;
        return;
      }
      final next = _scroll.offset + step;
      if (next >= max) {
        _scroll.jumpTo(max);
        resetting = true;
        pauseTicks = 45; // توقّف قصير عند نهاية الجملة قبل الرجوع
      } else {
        _scroll.jumpTo(next);
      }
    });
  }

  @override
  void dispose() {
    _marqueeTimer?.cancel();
    _scheduleTimer?.cancel();
    if (widget.previewConfig == null) {
      NewsTickerService.instance.removeListener(_onServiceChanged);
    }
    _scroll.dispose();
    super.dispose();
  }

  void _openFullTextSheet(BuildContext context, NewsTickerConfig config, Color textColor) {
    showMihrabGlassSheet<void>(
      context: context,
      builder: (_) => MihrabGlassSheetContainer(
        title: 'إعلان من منصة محراب',
        icon: Icons.campaign_rounded,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: MihrabGlass.cardFill(context, highlighted: true),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: MihrabGlass.glowingBorder(context, highlighted: true),
                ),
              ),
              child: SelectableText(
                config.text,
                style: AppTypography.font(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.7,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.previewConfig ?? NewsTickerService.instance.activeConfig;
    if (config == null || config.text.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textColor = config.resolveTextColor(context);

    final bgTint = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.16 : 0.10),
      isDark ? AppColors.darkSurface : Colors.white,
    );

    final isPreview = widget.previewConfig != null;
    final radius = BorderRadius.circular(14);

    final bar = Material(
      key: const ValueKey('newsTickerBar'),
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => _openFullTextSheet(context, config, textColor),
        child: Container(
          height: 36,
          padding: const EdgeInsetsDirectional.only(start: 10, end: 6),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [
                bgTint,
                Color.alphaBlend(
                  textColor.withValues(alpha: isDark ? 0.10 : 0.06),
                  bgTint,
                ),
              ],
            ),
            border: Border.all(
              color: primary.withValues(alpha: isDark ? 0.42 : 0.28),
              width: 1,
            ),
            boxShadow: isPreview
                ? null
                : [
                    BoxShadow(
                      color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: textColor.withValues(alpha: isDark ? 0.42 : 0.30),
                    width: 0.8,
                  ),
                ),
                child: Icon(Icons.campaign_rounded, size: 13.5, color: textColor),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      config.text,
                      key: const ValueKey('newsTickerText'),
                      maxLines: 1,
                      softWrap: false,
                      style: AppTypography.font(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.showDismiss) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('newsTickerDismiss'),
                  tooltip: 'إخفاء الشريط لهذه الجلسة',
                  onPressed: () => NewsTickerService.instance.dismissForSession(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: textColor.withValues(alpha: 0.78),
                  ),
                  style: const ButtonStyle(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    minimumSize: WidgetStatePropertyAll(Size(28, 28)),
                    padding: WidgetStatePropertyAll(EdgeInsets.zero),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (isPreview) return bar;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: bar,
    );
  }
}
