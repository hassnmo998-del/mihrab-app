import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/quran_service.dart';
import '../../../services/tafsir_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// نافذة التفسير السفلية الزجاجية العائمة عند النقر المطوّل على آية في المصحف.
/// - تصميم محراب الزجاجي العائم بحافة مضيئة ومقبض علوي وتوافق كامل مع ثيم وخط التطبيق.
/// - التبديل الفوري بين المفسرين (الميسر أوفلاين، ابن كثير، السعدي، البغوي، القرطبي).
/// - السحب الأفقي للتنقل بين آيات السورة نفسها بسلاسة.
class QuranAyahTafsirSheet extends StatefulWidget {
  final int surahNumber;
  final String surahName;
  final int initialAyahNumber;
  final int totalAyahs;
  final bool isDark;

  const QuranAyahTafsirSheet({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.initialAyahNumber,
    required this.totalAyahs,
    required this.isDark,
  });

  /// فتح التفسير في النافذة السفلية الزجاجية العائمة الموحّدة.
  static Future<void> show({
    required BuildContext context,
    required int surahNumber,
    required String surahName,
    required int initialAyahNumber,
    required int totalAyahs,
    required bool isDark,
  }) {
    TafsirService.ensureLoaded();

    return showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) => QuranAyahTafsirSheet(
        surahNumber: surahNumber,
        surahName: surahName,
        initialAyahNumber: initialAyahNumber,
        totalAyahs: totalAyahs,
        isDark: isDark,
      ),
    );
  }

  @override
  State<QuranAyahTafsirSheet> createState() => _QuranAyahTafsirSheetState();
}

class _QuranAyahTafsirSheetState extends State<QuranAyahTafsirSheet> {
  late int _currentAyah;
  late PageController _pageController;
  late TafsirEdition _selectedEdition;

  @override
  void initState() {
    super.initState();
    _currentAyah = widget.initialAyahNumber.clamp(1, widget.totalAyahs);
    _pageController = PageController(initialPage: _currentAyah - 1);
    _selectedEdition = TafsirService.selectedEdition;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int pageIdx) {
    setState(() {
      _currentAyah = pageIdx + 1;
    });
  }

  void _copyAyahAndTafsir(String ayahText, String tafsirText) {
    final copyText =
        '﴿$ayahText﴾\n\n[${_selectedEdition.name}]:\n$tafsirText\n\n— سورة ${widget.surahName} (الآية $_currentAyah)';
    Clipboard.setData(ClipboardData(text: copyText));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 19),
            const SizedBox(width: 8),
            Text(
              'تم نسخ الآية وتفسيرها',
              style: AppTypography.font(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openEditionPicker() async {
    final picked = await showMihrabGlassSheet<TafsirEdition>(
      context: context,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

        return MihrabGlassSheetContainer(
          title: 'اختيار كتاب التفسير',
          icon: Icons.auto_stories_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final edition in TafsirEdition.values) ...[
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(sheetCtx).pop(edition),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: edition == _selectedEdition
                            ? primary.withValues(alpha: isDark ? 0.22 : 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: edition == _selectedEdition
                              ? primary
                              : primary.withValues(alpha: isDark ? 0.22 : 0.14),
                          width: edition == _selectedEdition ? 1.3 : 0.9,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  edition.name,
                                  style: AppTypography.font(
                                    fontSize: 14,
                                    fontWeight: edition == _selectedEdition
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    color: edition == _selectedEdition
                                        ? primary
                                        : textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  edition.isOffline
                                      ? 'متاح بدون إنترنت'
                                      : 'تحميل مباشر مع حفظ محلي',
                                  style: AppTypography.font(
                                    fontSize: 11.2,
                                    color: edition.isOffline
                                        ? AppColors.emeraldSuccess
                                        : textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (edition == _selectedEdition)
                            Icon(Icons.check_rounded, size: 19, color: primary),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );

    if (picked != null && picked != _selectedEdition && mounted) {
      setState(() => _selectedEdition = picked);
      TafsirService.setSelectedEdition(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dividerColor = primary.withValues(alpha: isDark ? 0.22 : 0.14);
    final sheetHeight = (MediaQuery.sizeOf(context).height * 0.78).clamp(360.0, 680.0);

    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: sheetHeight,
          ),
          child: Container(
            key: const ValueKey('quranTafsirGlassSheet'),
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(context, highlighted: false),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: MihrabGlass.glowingBorder(context),
                width: 1.2,
              ),
              boxShadow: MihrabGlass.glowShadows(context, floating: true),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: Column(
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
                  // رأس النافذة: السورة والآية + زر اختيار المفسر + إغلاق
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    'سورة ${widget.surahName}',
                                    style: AppTypography.font(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: primary.withValues(
                                        alpha: isDark ? 0.20 : 0.11,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: primary.withValues(alpha: 0.32),
                                      ),
                                    ),
                                    child: Text(
                                      'الآية $_currentAyah من ${widget.totalAyahs}',
                                      style: AppTypography.font(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _selectedEdition.author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.font(
                                  fontSize: 11,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: const ValueKey('tafsirEditionSelector'),
                            onTap: _openEditionPicker,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: primary.withValues(
                                  alpha: isDark ? 0.18 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: primary.withValues(alpha: 0.38),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.menu_book_rounded,
                                    size: 14,
                                    color: primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _selectedEdition.shortName,
                                    style: AppTypography.font(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: primary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: textPrimary.withValues(alpha: 0.65),
                          ),
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // التنقل الأفقي بين آيات السورة
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: widget.totalAyahs,
                      physics: const BouncingScrollPhysics(),
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, index) {
                        final ayahNum = index + 1;
                        final verses =
                            QuranService.getUthmaniVerses(widget.surahNumber);
                        final ayahText = (verses.isNotEmpty && index < verses.length)
                            ? verses[index]
                            : '';

                        return _buildAyahPage(
                          ayahNum: ayahNum,
                          ayahText: ayahText,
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
          ),
        ),
      ),
    );
  }

  Widget _buildAyahPage({
    required int ayahNum,
    required String ayahText,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final cachedSync = TafsirService.getAyahTafsirSync(
      widget.surahNumber,
      ayahNum,
      _selectedEdition,
    );

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // نص الآية بخط عثماني واضح داخل إطار هادئ
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.12 : 0.065),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.30 : 0.18),
              ),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: ayahText.isNotEmpty ? ayahText : 'الآية $ayahNum',
                    style: GoogleFonts.amiri(
                      fontSize: 21,
                      height: 2.05,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  TextSpan(
                    text: ' ﴿${QuranService.toArabicDigits(ayahNum)}﴾ ',
                    style: GoogleFonts.amiri(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
            ),
          ),
          const SizedBox(height: 14),

          // نص التفسير
          if (cachedSync != null)
            _buildTafsirBlock(
              ayahText: ayahText,
              tafsirText: cachedSync,
              isDark: isDark,
              primary: primary,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            )
          else
            FutureBuilder<String>(
              key: ValueKey('${_selectedEdition.id}_${widget.surahNumber}_$ayahNum'),
              future: TafsirService.getAyahTafsirAsync(
                widget.surahNumber,
                ayahNum,
                _selectedEdition,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'جاري تحميل ${_selectedEdition.name} للآية $ayahNum...',
                          style: AppTypography.font(
                            fontSize: 13,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final text =
                    snapshot.data ?? 'لا يتوفر تفسير لهذه الآية حالياً.';
                return _buildTafsirBlock(
                  ayahText: ayahText,
                  tafsirText: text,
                  isDark: isDark,
                  primary: primary,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                );
              },
            ),

          const SizedBox(height: 14),
          Center(
            child: Text(
              'اسحب يميناً أو يساراً للتنقل بين آيات السورة (${widget.totalAyahs} آية)',
              style: AppTypography.font(
                fontSize: 11.2,
                color: textSecondary.withValues(alpha: 0.72),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTafsirBlock({
    required String ayahText,
    required String tafsirText,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.auto_stories_rounded, color: primary, size: 17),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                _selectedEdition.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _copyAyahAndTafsir(ayahText, tafsirText),
              icon: Icon(Icons.copy_rounded, size: 15, color: primary),
              label: Text(
                'نسخ',
                style: AppTypography.font(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Divider(
          height: 1,
          color: primary.withValues(alpha: isDark ? 0.20 : 0.12),
        ),
        const SizedBox(height: 12),
        SelectableText(
          tafsirText,
          style: AppTypography.font(
            fontSize: 15.2,
            height: 1.9,
            color: textPrimary,
          ),
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
        ),
      ],
    );
  }
}
