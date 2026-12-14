import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/quran_service.dart';
import '../../../services/surah_story_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// شاشة قصة السورة بالتصميم المفتوح على ظهر الشاشة مباشرة:
/// - هيدر علوي بتدرّج محراب المعتاد يحمل زر الرجوع واسم السورة ورقمها.
/// - نص القصة مباشرة على الشاشة بلا كرت ثقيل، لقراءة مريحة وطويلة.
/// - السحب الأفقي ينتقل بسلاسة بين السور الـ 114 ويُحدّث المصحف عند العودة.
class QuranSurahStoryView extends StatefulWidget {
  final int initialSurahNumber;
  final bool isDark;
  final void Function(int newSurahNumber)? onSurahChanged;

  const QuranSurahStoryView({
    super.key,
    required this.initialSurahNumber,
    required this.isDark,
    this.onSurahChanged,
  });

  /// فتح شاشة قصة السورة وإرجاع رقم آخر سورة تمت قراءتها عند العودة.
  static Future<int?> open({
    required BuildContext context,
    required int initialSurahNumber,
    required bool isDark,
    void Function(int newSurahNumber)? onSurahChanged,
  }) {
    SurahStoryService.ensureLoaded();

    return Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (ctx) => QuranSurahStoryView(
          initialSurahNumber: initialSurahNumber,
          isDark: isDark,
          onSurahChanged: onSurahChanged,
        ),
      ),
    );
  }

  @override
  State<QuranSurahStoryView> createState() => _QuranSurahStoryViewState();
}

class _QuranSurahStoryViewState extends State<QuranSurahStoryView> {
  late int _currentSurahNumber;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _currentSurahNumber = widget.initialSurahNumber.clamp(1, 114);
    _pageController = PageController(initialPage: _currentSurahNumber - 1);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int pageIdx) {
    setState(() {
      _currentSurahNumber = pageIdx + 1;
    });
    widget.onSurahChanged?.call(_currentSurahNumber);
  }

  void _handleExit() {
    Navigator.of(context).pop(_currentSurahNumber);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final currentStory = SurahStoryService.getStory(_currentSurahNumber);
    final surahDisplayName = currentStory?.name.isNotEmpty == true
        ? 'سورة ${currentStory!.name}'
        : 'سورة ${QuranService.getSurahName(_currentSurahNumber)}';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleExit();
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // الهيدر العلوي بالتدرّج المعتاد على ظهر الشاشة مباشرة
            Container(
              key: const ValueKey('surahStoryGradientHeader'),
              decoration: MihrabGlass.pageTopGradient(context),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Row(
                    children: [
                      AdminHeaderIconPill(
                        tooltip: 'رجوع للمصحف',
                        icon: Icons.arrow_back_rounded,
                        onTap: _handleExit,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          surahDisplayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: isDark ? 0.20 : 0.11),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: primary.withValues(alpha: isDark ? 0.38 : 0.24),
                          ),
                        ),
                        child: Text(
                          '${QuranService.toArabicDigits(_currentSurahNumber)} / ١١٤',
                          style: AppTypography.font(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // محتوى القصة مفتوح مباشرة على الشاشة بلا كرت
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: 114,
                physics: const BouncingScrollPhysics(),
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  final surahNum = index + 1;
                  final storyModel = SurahStoryService.getStory(surahNum);
                  final storyText =
                      storyModel?.story ?? 'جاري إعداد قصة السورة...';
                  final period = storyModel?.period ?? 'مكية';

                  return _buildStoryContent(
                    period: period,
                    storyText: storyText,
                    isDark: isDark,
                    primary: primary,
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryContent({
    required String period,
    required String storyText,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                period == 'مكية'
                    ? Icons.nightlight_outlined
                    : Icons.mosque_outlined,
                color: primary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$period • ترتيب النزول والسرد التاريخي',
                  style: AppTypography.font(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
          ),
          const SizedBox(height: 16),
          SelectableText(
            storyText,
            style: AppTypography.font(
              fontSize: 16.2,
              height: 2.05,
              color: textPrimary,
            ),
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 22),
          Center(
            child: Text(
              'اسحب يميناً أو يساراً للانتقال إلى السورة التالية أو السابقة',
              style: AppTypography.font(
                fontSize: 11.5,
                color: textSecondary.withValues(alpha: 0.72),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
