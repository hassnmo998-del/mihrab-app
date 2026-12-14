import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/zad_content.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../../services/allah_names_full_data.dart';
import '../../../services/zad_content_service.dart';
import 'zad_data_constants.dart';

/// نوع القسم المفتوح داخل شاشة الأذكار والرقية وأسماء الله.
enum _ZadSectionKind { athkar, duaCategory, allahNames, rewards, pearls }

class _ZadSectionRef {
  final _ZadSectionKind kind;
  final String id;

  const _ZadSectionRef(this.kind, this.id);
}

/// شاشة «الأذكار والرقية وأسماء الله» بالتصميم الجديد الموحّد:
/// - تدرّج علوي مدمج يحمل العنوان فقط بلا أيقونات ولا إيموجيات ولا وصف زائد.
/// - قبة مسطحة واحدة طويلة تجمع كل الأقسام (أذكار المسلم، الرقية والأدعية،
///   أسماء الله الحسنى، أجور مضاعفة، قبسات السيرة) في كروت موحّدة هادئة يُدخل إليها
///   مباشرة مثل فهرس القرآن، بلا فروز متعددة ولا بحث ولا أزرار تكبير أو نسخ أو مشاركة.
/// - المحتوى يقرأ لحظياً من [ZadContentService] فكل قسم جديد في `zad.json` يظهر تلقائياً.
class IslamicZadHubView extends StatefulWidget {
  final bool isDark;
  final int initialTab;

  /// دالة السحب للتحديث (تُمرَّر من MainShell لمزامنة Supabase وحزمة الأذكار).
  final Future<void> Function()? onRefresh;

  /// مسافة سفلية لحساب الشريط السفلي العائم على الهاتف.
  final double bottomPadding;

  const IslamicZadHubView({
    super.key,
    required this.isDark,
    this.initialTab = 0,
    this.onRefresh,
    this.bottomPadding = 20,
  });

  /// تنظيف العناوين من الإيموجي والرموز الزائدة ليظهر النص العربي صافياً.
  static String cleanLabel(String raw) {
    return raw
        .replaceAll(
          RegExp(
            r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{200D}\u{FE0F}\u{2B00}-\u{2BFF}]',
            unicode: true,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  State<IslamicZadHubView> createState() => _IslamicZadHubViewState();
}

class _IslamicZadHubViewState extends State<IslamicZadHubView> {
  _ZadSectionRef? _openSection;
  final Map<String, int> _athkarTaps = {};

  @override
  void initState() {
    super.initState();
    // أذكار وأدعية نُشرت بعد هذا الإصدار: تُنزَّل مرة واحدة وتبقى على الجهاز
    ZadContentService.instance.refreshIfStale();
  }

  void _open(_ZadSectionRef ref) {
    setState(() => _openSection = ref);
  }

  void _closeSection() {
    setState(() => _openSection = null);
  }

  void _tapDhikr(String dhikrKey, int targetCount) {
    final current = _athkarTaps[dhikrKey] ?? 0;
    if (current < targetCount) {
      HapticFeedback.lightImpact();
      setState(() => _athkarTaps[dhikrKey] = current + 1);
    }
  }

  void _resetDhikr(String dhikrKey) {
    setState(() => _athkarTaps[dhikrKey] = 0);
  }

  void _resetAthkarCategory(String categoryId) {
    setState(() {
      _athkarTaps.removeWhere((k, _) => k.startsWith('${categoryId}_'));
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _openSection == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_openSection != null) {
          _closeSection();
        }
      },
      child: ListenableBuilder(
        listenable: ZadContentService.instance,
        builder: (context, _) {
          final content = ZadContentService.instance.content;
          final open = _openSection;
          if (open != null) {
            return _buildOpenedSection(context, content, open);
          }
          return _buildUnifiedIndex(context, content);
        },
      ),
    );
  }

  /// الشاشة الرئيسية: عنوان بلا أيقونات على التدرّج + قبة واحدة طويلة + كل الأقسام بكروت موحّدة.
  Widget _buildUnifiedIndex(BuildContext context, ZadContent content) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;

    final entries = <_SectionEntry>[
      // 1) جميع أنواع أذكار المسلم اليومية
      for (final cat in content.athkar)
        _SectionEntry(
          ref: _ZadSectionRef(_ZadSectionKind.athkar, cat.id),
          title: IslamicZadHubView.cleanLabel(cat.title),
          countLabel: _countArabic(cat.items.length, 'ذكر', 'ذكران', 'أذكار'),
        ),
      // 2) جميع تصنيفات الرقية والأدعية
      for (final cat in content.duaCategories)
        _SectionEntry(
          ref: _ZadSectionRef(_ZadSectionKind.duaCategory, cat.id),
          title: IslamicZadHubView.cleanLabel(cat.title),
          countLabel: _countArabic(
            content.duas.where((d) => d.category == cat.id).length,
            'دعاء',
            'دعاءان',
            'أدعية',
          ),
        ),
      // 3) أسماء الله الحسنى الـ 99
      _SectionEntry(
        ref: const _ZadSectionRef(_ZadSectionKind.allahNames, 'allah_names'),
        title: 'أسماء الله الحسنى',
        countLabel: '${AllahNamesFullData.names.length} اسماً',
      ),
      // 4) أعمال بأجور مضاعفة
      if (content.rewards.isNotEmpty)
        _SectionEntry(
          ref: const _ZadSectionRef(_ZadSectionKind.rewards, 'rewards'),
          title: 'أجور مضاعفة',
          countLabel: _countArabic(content.rewards.length, 'عمل', 'عملان', 'أعمال'),
        ),
      // 5) قبسات السيرة النبوية
      if (content.pearls.isNotEmpty)
        _SectionEntry(
          ref: const _ZadSectionRef(_ZadSectionKind.pearls, 'pearls'),
          title: 'قبسات السيرة',
          countLabel: _countArabic(content.pearls.length, 'قبسة', 'قبستان', 'قبسات'),
        ),
    ];

    Widget buildColumnContent({required bool shrinkWrap}) => Column(
          mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // التدرّج العلوي المعتاد يحمل العنوان فقط بلا أيقونات أو إيموجي
            Container(
              key: const ValueKey('zadHeaderGradient'),
              decoration: MihrabGlass.pageTopGradient(context),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      'الأذكار والرقية',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: isDark ? Colors.white : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // قبة واحدة طويلة تضم أذكار المسلم والرقية وأسماء الله معاً
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: _ZadSingleWideDome(
                    key: const ValueKey('zadSingleWideDome'),
                    label: 'أذكار المسلم والرقية وأسماء الله',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // كروت الأقسام الموحّدة القابلة للدخول (قائمة على الهاتف، وشبكة 2–3 أعمدة على سطح المكتب)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, widget.bottomPadding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: MihrabResponsiveGrid(
                    maxColumns: 3,
                    twoColAt: 640,
                    threeColAt: 980,
                    horizontalGap: 12,
                    verticalGap: 10,
                    children: [
                      for (final entry in entries)
                        Builder(
                          builder: (context) {
                            final visual = _sectionVisual(
                              entry.ref.kind,
                              entry.ref.id,
                              entry.title,
                              isDark,
                            );
                            return _ZadSectionEntryCard(
                              key: ValueKey(
                                'zadSection_${entry.ref.kind.name}_${entry.ref.id}',
                              ),
                              iconKey: ValueKey(
                                'zadSectionIcon_${entry.ref.kind.name}_${entry.ref.id}',
                              ),
                              isDark: isDark,
                              title: entry.title,
                              countLabel: entry.countLabel,
                              icon: visual.icon,
                              accentColor: visual.color,
                              onTap: () => _open(entry.ref),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          return buildColumnContent(shrinkWrap: true);
        }
        final scrollView = SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: buildColumnContent(shrinkWrap: false),
        );
        if (widget.onRefresh == null) return scrollView;
        return RefreshIndicator(
          onRefresh: widget.onRefresh!,
          child: scrollView,
        );
      },
    );
  }

  /// عرض القسم الداخلي بعد النقر على أي كرت (مثل الدخول للسورة في القرآن).
  Widget _buildOpenedSection(BuildContext context, ZadContent content, _ZadSectionRef open) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    String title = '';
    Widget? headerAction;
    late final List<Widget> cards;

    switch (open.kind) {
      case _ZadSectionKind.athkar:
        final category = content.athkar.where((c) => c.id == open.id).firstOrNull;
        if (category == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _closeSection();
          });
          return _buildUnifiedIndex(context, content);
        }
        title = IslamicZadHubView.cleanLabel(category.title);
        headerAction = _ZadHeaderIconPill(
          key: const ValueKey('zadResetCategoryButton'),
          tooltip: 'تصفير العدادات',
          onTap: () => _resetAthkarCategory(category.id),
          child: Icon(Icons.refresh_rounded, size: 19, color: primary),
        );
        cards = [
          for (final (idx, item) in category.items.indexed)
            _buildDhikrCard(
              context: context,
              isDark: isDark,
              primary: primary,
              dhikrKey: '${category.id}_$idx',
              item: item,
            ),
        ];

      case _ZadSectionKind.duaCategory:
        final category = content.duaCategories.where((c) => c.id == open.id).firstOrNull;
        if (category == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _closeSection();
          });
          return _buildUnifiedIndex(context, content);
        }
        title = IslamicZadHubView.cleanLabel(category.title);
        final items = content.duas.where((d) => d.category == category.id).toList();
        cards = [
          for (final item in items)
            _buildDuaCard(context: context, isDark: isDark, item: item),
        ];

      case _ZadSectionKind.allahNames:
        title = 'أسماء الله الحسنى';
        cards = [
          for (final item in AllahNamesFullData.names)
            _buildAllahNameCard(context: context, isDark: isDark, primary: primary, item: item),
        ];

      case _ZadSectionKind.rewards:
        title = 'أجور مضاعفة';
        cards = [
          for (final item in content.rewards)
            _buildRewardCard(context: context, isDark: isDark, item: item),
        ];

      case _ZadSectionKind.pearls:
        title = 'قبسات السيرة';
        cards = [
          for (final item in content.pearls)
            _buildPearlCard(context: context, isDark: isDark, item: item),
        ];
    }

    Widget buildHeader() => Container(
          decoration: MihrabGlass.pageTopGradient(context),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Row(
            children: [
              _ZadHeaderIconPill(
                key: const ValueKey('zadBackToIndexButton'),
                tooltip: 'رجوع',
                onTap: _closeSection,
                child: Icon(Icons.arrow_back_rounded, size: 20, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
              ),
              if (headerAction != null) ...[
                const SizedBox(width: 8),
                headerAction,
              ],
            ],
          ),
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildHeader(),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, widget.bottomPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      cards[i],
                    ],
                  ],
                ),
              ),
            ],
          );
        }

        // استخدام CustomScrollView (كسول) مع شبكة عمودين على سطح المكتب لراحة القراءة والسرعة
        final cols = MihrabResponsive.columnsFor(
          constraints.maxWidth,
          twoColAt: 740,
          maxColumns: 2,
        );
        final rowCount = cols <= 1 ? cards.length : (cards.length / cols).ceil();

        final scroll = CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: buildHeader()),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 6, 16, widget.bottomPadding),
              sliver: cols <= 1
                  ? SliverList.separated(
                      itemCount: cards.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) => cards[idx],
                    )
                  : SliverList.separated(
                      itemCount: rowCount,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, rowIdx) => Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (int c = 0; c < cols; c++) ...[
                                if (c > 0) const SizedBox(width: 12),
                                Expanded(
                                  child: (rowIdx * cols + c) < cards.length
                                      ? cards[rowIdx * cols + c]
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        );

        if (widget.onRefresh == null) return scroll;
        return RefreshIndicator(
          onRefresh: widget.onRefresh!,
          child: scroll,
        );
      },
    );
  }

  /// كرت الذكر التفاعلي بالتصميم الجديد: عدّادة لطيفة + نص الذكر + الوصف/الفضل اللطيف.
  Widget _buildDhikrCard({
    required BuildContext context,
    required bool isDark,
    required Color primary,
    required String dhikrKey,
    required DhikrItem item,
  }) {
    final target = item.count;
    final current = _athkarTaps[dhikrKey] ?? 0;
    final isCompleted = current >= target;
    final virtue = IslamicZadHubView.cleanLabel(item.virtue);

    return MihrabGlassCard(
      key: ValueKey('zadDhikr_$dhikrKey'),
      borderRadius: 18,
      highlighted: isCompleted,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      onTap: () => _tapDhikr(dhikrKey, target),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // صف العدّادة اللطيف أعلى الكرت (رقم العدّ + تصفير فردي هادئ)
          Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                decoration: BoxDecoration(
                  color: isCompleted
                      ? primary
                      : primary.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.rPill),
                  border: Border.all(
                    color: primary.withValues(alpha: isCompleted ? 1.0 : 0.35),
                    width: 1.0,
                  ),
                ),
                child: Text(
                  '$current / $target',
                  style: AppTypography.font(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isCompleted
                        ? Colors.white
                        : (isDark ? Colors.white.withValues(alpha: 0.92) : primary),
                  ),
                ),
              ),
              const Spacer(),
              if (current > 0)
                InkWell(
                  onTap: () => _resetDhikr(dhikrKey),
                  borderRadius: BorderRadius.circular(AppRadius.rPill),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.refresh_rounded,
                      size: 16,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // نص الذكر الصافي (يتبع خط الثيم المختار في التطبيق)
          Text(
            item.text,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: AppTypography.font(
              fontSize: 17.5,
              height: 1.85,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white.withValues(alpha: 0.96) : AppColors.lightTextPrimary,
            ),
          ),
          // الوصف / الفضل اللطيف أسفل الذكر بلا رغي ولا أيقونات
          if (virtue.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.09 : 0.055),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                virtue,
                textDirection: TextDirection.rtl,
                style: AppTypography.font(
                  fontSize: 12.2,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.78)
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// كرت اسم من أسماء الله الحسنى: الاسم + شرحه + الدعاء الظريف فقط (بلا رغي أو مصدر أو أزرار).
  Widget _buildAllahNameCard({
    required BuildContext context,
    required bool isDark,
    required Color primary,
    required AllahNameItem item,
  }) {
    return _ZadCalmContentCard(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            item.name,
            textDirection: TextDirection.rtl,
            style: AppTypography.font(
              fontSize: 19.5,
              fontWeight: FontWeight.w800,
              height: 1.35,
              color: isDark ? Colors.white : primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.meaning,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: AppTypography.font(
              fontSize: 13.8,
              height: 1.65,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.88)
                  : AppColors.lightTextPrimary,
            ),
          ),
          if (item.dua.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.11 : 0.065),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.24 : 0.16),
                  width: 0.8,
                ),
              ),
              child: Text(
                item.dua,
                textAlign: TextAlign.justify,
                textDirection: TextDirection.rtl,
                style: AppTypography.font(
                  fontSize: 15.8,
                  height: 1.75,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white.withValues(alpha: 0.94) : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// كرت الرقية والدعاء الصافي الموحّد (النص + التوجيه اللطيف إن وُجد، بلا مصدر ولا نسخ ولا أيقونات).
  Widget _buildDuaCard({
    required BuildContext context,
    required bool isDark,
    required RuqyahAndDuaItem item,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    final instruction = IslamicZadHubView.cleanLabel(item.instruction);

    return _ZadCalmContentCard(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            item.arabicText,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: AppTypography.font(
              fontSize: 17.5,
              height: 1.85,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white.withValues(alpha: 0.95) : AppColors.lightTextPrimary,
            ),
          ),
          if (instruction.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.09 : 0.055),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                instruction,
                textDirection: TextDirection.rtl,
                style: AppTypography.font(
                  fontSize: 12.2,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.78)
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// كرت أعمال بأجور مضاعفة بنفس الروح الصافية الموحّدة (النص + الأجر بلا مصدر ولا حشو).
  Widget _buildRewardCard({
    required BuildContext context,
    required bool isDark,
    required GreatRewardDeed item,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    final reward = IslamicZadHubView.cleanLabel(item.rewardDescription);

    return _ZadCalmContentCard(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            item.hadithMatn,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: AppTypography.font(
              fontSize: 17,
              height: 1.8,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white.withValues(alpha: 0.95) : AppColors.lightTextPrimary,
            ),
          ),
          if (reward.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.09 : 0.055),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                reward,
                textDirection: TextDirection.rtl,
                style: AppTypography.font(
                  fontSize: 12.4,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.80)
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// كرت قبسات السيرة بنفس الروح الصافية الموحّدة (النص + الفائدة بلا مصدر ولا حشو).
  Widget _buildPearlCard({
    required BuildContext context,
    required bool isDark,
    required PropheticSeerahPearl item,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    final lesson = IslamicZadHubView.cleanLabel(item.practicalLesson);

    return _ZadCalmContentCard(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            item.contextStory,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: AppTypography.font(
              fontSize: 16.5,
              height: 1.8,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white.withValues(alpha: 0.94) : AppColors.lightTextPrimary,
            ),
          ),
          if (lesson.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.09 : 0.055),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                lesson,
                textDirection: TextDirection.rtl,
                style: AppTypography.font(
                  fontSize: 12.4,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.80)
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _countArabic(int n, String single, String dual, String plural) {
    if (n == 1) return '1 $single';
    if (n == 2) return dual;
    if (n >= 3 && n <= 10) return '$n $plural';
    return '$n $single';
  }

  /// أيقونة ملوّنة معبّرة ولون متناسق لكل قسم (مع دعم تلقائي للأقسام الجديدة المضافة لاحقاً).
  static ({IconData icon, Color color}) _sectionVisual(
    _ZadSectionKind kind,
    String id,
    String title,
    bool isDark,
  ) {
    final key = id.toLowerCase();
    switch (kind) {
      case _ZadSectionKind.athkar:
        if (key == 'morning' || title.contains('الصباح')) {
          return (
            icon: Icons.wb_sunny_rounded,
            color: isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
          );
        }
        if (key == 'evening' || title.contains('المساء')) {
          return (
            icon: Icons.nights_stay_rounded,
            color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
          );
        }
        if (key == 'prayer' || title.contains('الصلاة') || title.contains('المسجد')) {
          return (
            icon: Icons.mosque_rounded,
            color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
          );
        }
        if (key == 'sleep' || title.contains('النوم')) {
          return (
            icon: Icons.bedtime_rounded,
            color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
          );
        }
        if (key == 'travel' || title.contains('السفر')) {
          return (
            icon: Icons.explore_rounded,
            color: isDark ? const Color(0xFF22D3EE) : const Color(0xFF0891B2),
          );
        }
        if (key == 'wake' || title.contains('الاستيقاظ')) {
          return (
            icon: Icons.wb_twilight_rounded,
            color: isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
          );
        }
        if (key == 'home' || title.contains('المنزل') || title.contains('البيت')) {
          return (
            icon: Icons.home_rounded,
            color: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
          );
        }
        return (
          icon: Icons.auto_awesome_rounded,
          color: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
        );

      case _ZadSectionKind.duaCategory:
        if (key == 'ruqyah' || title.contains('الرقية')) {
          return (
            icon: Icons.shield_rounded,
            color: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
          );
        }
        if (key == 'kurb' || title.contains('الكرب') || title.contains('الهم')) {
          return (
            icon: Icons.volunteer_activism_rounded,
            color: isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48),
          );
        }
        if (key == 'rizq' ||
            title.contains('الرزق') ||
            title.contains('الدَّين') ||
            title.contains('الدين')) {
          return (
            icon: Icons.account_balance_wallet_rounded,
            color: isDark ? const Color(0xFFEAB308) : const Color(0xFFA16207),
          );
        }
        if (key == 'health' || title.contains('الشفاء') || title.contains('المريض')) {
          return (
            icon: Icons.health_and_safety_rounded,
            color: isDark ? const Color(0xFF22D3EE) : const Color(0xFF0891B2),
          );
        }
        if (key == 'family' || title.contains('الأهل') || title.contains('الأولاد')) {
          return (
            icon: Icons.diversity_1_rounded,
            color: isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
          );
        }
        if (key == 'istikhara' || title.contains('الاستخارة')) {
          return (
            icon: Icons.explore_rounded,
            color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
          );
        }
        return (
          icon: Icons.favorite_rounded,
          color: isDark ? const Color(0xFFF472B6) : const Color(0xFFDB2777),
        );

      case _ZadSectionKind.allahNames:
        return (
          icon: Icons.auto_awesome_rounded,
          color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        );

      case _ZadSectionKind.rewards:
        return (
          icon: Icons.workspace_premium_rounded,
          color: isDark ? const Color(0xFFC084FC) : const Color(0xFF7C3AED),
        );

      case _ZadSectionKind.pearls:
        return (
          icon: Icons.auto_stories_rounded,
          color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
        );
    }
  }
}

class _SectionEntry {
  final _ZadSectionRef ref;
  final String title;
  final String countLabel;

  const _SectionEntry({
    required this.ref,
    required this.title,
    required this.countLabel,
  });
}

/// قبة مسطحة واحدة طويلة مفتوحة للأسفل (بلا فواصل وسطى ولا أيقونات) تضم كل أقسام الأذكار والرقية وأسماء الله.
class _ZadSingleWideDome extends StatelessWidget {
  final String label;

  const _ZadSingleWideDome({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    const domeRadius = BorderRadius.vertical(top: Radius.circular(24));

    final glassBase = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.78);
    final glassTinted = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.14 : 0.08),
      glassBase,
    );

    return ClipRRect(
      borderRadius: domeRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: CustomPaint(
          foregroundPainter: _SingleWideDomePainter(
            borderColor: primary.withValues(alpha: isDark ? 0.78 : 0.68),
            glowColor: primary.withValues(alpha: isDark ? 0.30 : 0.20),
            cornerRadius: 24,
          ),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              borderRadius: domeRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  glassTinted,
                  glassTinted.withValues(alpha: isDark ? 0.44 : 0.54),
                  theme.scaffoldBackgroundColor.withValues(alpha: 0.05),
                ],
                stops: const [0.0, 0.72, 1.0],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  top: 0,
                  left: 36,
                  right: 36,
                  child: Container(
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(4)),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: 0.60),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SingleWideDomePainter extends CustomPainter {
  final Color borderColor;
  final Color glowColor;
  final double cornerRadius;

  const _SingleWideDomePainter({
    required this.borderColor,
    required this.glowColor,
    required this.cornerRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = cornerRadius.clamp(0.0, w / 2 < h ? w / 2 : h);

    final arch = Path()
      ..moveTo(1, h)
      ..lineTo(1, r)
      ..quadraticBezierTo(1, 1, r, 1)
      ..lineTo(w - r, 1)
      ..quadraticBezierTo(w - 1, 1, w - 1, r)
      ..lineTo(w - 1, h);

    final archShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        borderColor,
        borderColor.withValues(alpha: borderColor.a * 0.65),
        borderColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.72, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
        ..color = glowColor,
    );
    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..shader = archShader,
    );
  }

  @override
  bool shouldRepaint(covariant _SingleWideDomePainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.cornerRadius != cornerRadius;
}

/// كرت دخول موحّد لقسم من الأقسام (مطابق لهدوء ورشاقة كروت فهرس القرآن مع أيقونة ملوّنة داخل مربع زجاجي).
class _ZadSectionEntryCard extends StatelessWidget {
  final Key? iconKey;
  final bool isDark;
  final String title;
  final String countLabel;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _ZadSectionEntryCard({
    super.key,
    this.iconKey,
    required this.isDark,
    required this.title,
    required this.countLabel,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final base = isDark ? AppColors.darkCard : Colors.white;
    final fill = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.055 : 0.032),
      base,
    );
    final border = primary.withValues(alpha: isDark ? 0.26 : 0.20);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 1.0),
          ),
          child: Row(
            children: [
              // مربع زجاجي دائري الزوايا مطابق لزر الرجوع يحمل أيقونة ملوّنة دالّة على القسم
              Container(
                key: iconKey,
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: accentColor),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: accentColor.withValues(alpha: isDark ? 0.62 : 0.48),
                    width: 1.15,
                  ),
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                countLabel,
                style: AppTypography.font(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w700,
                  color: primary.withValues(alpha: isDark ? 0.88 : 0.82),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_left_rounded,
                size: 19,
                color: primary.withValues(alpha: isDark ? 0.68 : 0.60),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// كرت محتوى داخلي هادئ الإضاءة وموحّد لكل عناصر الرقية وأسماء الله والأجور والقبسات.
class _ZadCalmContentCard extends StatelessWidget {
  final bool isDark;
  final Widget child;

  const _ZadCalmContentCard({
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final base = isDark ? AppColors.darkCard : Colors.white;
    final fill = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.055 : 0.032),
      base,
    );
    final border = primary.withValues(alpha: isDark ? 0.28 : 0.20);

    return Container(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 1.0),
      ),
      child: child,
    );
  }
}

class _ZadHeaderIconPill extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  const _ZadHeaderIconPill({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: MihrabGlass.glowingBorder(context),
                width: 1.2,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
