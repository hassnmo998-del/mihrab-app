import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/quran_data.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/quran_audio_service.dart';
import '../../../services/quran_search_service.dart';
import '../../../services/quran_service.dart';
import 'ayah_gesture_recognizer.dart';
import 'quran_audio_bar.dart';
import 'quran_ayah_tafsir_sheet.dart';
import 'quran_surah_story_view.dart';

/// Authentic Page-by-Page Madinah Mushaf Viewer (604 Pages).
/// Features RTL swipe, Tajweed letter-joining, Surah headers, and page bookmarking.
class QuranPageMushafView extends StatefulWidget {
  final int initialPage;
  final int? initialAyah;
  final bool isDark;
  final VoidCallback onClose;
  final void Function(int page, int surahNum, String surahName, int ayah) onSaveBookmark;
  final int? bookmarkedPage;

  /// قراءة بملء الشاشة: صفحة المصحف وحدها، بلا فهرس ولا شريط سماع ولا شريط صفحات.
  /// تُفتح من الزر المجاور لـ«الفهرس» فوق الشاشة العادية، وما يتغيّر فيها (الصفحة، حجم
  /// الخط، ألوان التجويد) يعود إلى الشاشة العادية عبر [_onReadingChanged].
  final bool _isFullscreen;
  final double? _initialFontSize;
  final bool _initialTajweedMode;
  final String? _initialHighlightKey;
  final void Function(int page, double fontSize, bool tajweedMode)? _onReadingChanged;

  const QuranPageMushafView({
    super.key,
    required this.initialPage,
    this.initialAyah,
    required this.isDark,
    required this.onClose,
    required this.onSaveBookmark,
    this.bookmarkedPage,
  })  : _isFullscreen = false,
        _initialFontSize = null,
        _initialTajweedMode = false,
        _initialHighlightKey = null,
        _onReadingChanged = null;

  const QuranPageMushafView._fullscreen({
    required this.initialPage,
    required this.isDark,
    required this.onClose,
    required this.onSaveBookmark,
    required this.bookmarkedPage,
    required double fontSize,
    required bool tajweedMode,
    required String? highlightKey,
    required void Function(int page, double fontSize, bool tajweedMode) onReadingChanged,
  })  : initialAyah = null,
        _isFullscreen = true,
        _initialFontSize = fontSize,
        _initialTajweedMode = tajweedMode,
        _initialHighlightKey = highlightKey,
        _onReadingChanged = onReadingChanged;

  @override
  State<QuranPageMushafView> createState() => _QuranPageMushafViewState();
}

class _QuranPageMushafViewState extends State<QuranPageMushafView> {
  late int _currentPage;
  late PageController _pageController;
  bool _isTajweedMode = false;
  double _fontSize = 21.0;

  static const double _minFontSize = 16;
  static const double _maxFontSize = 36;

  // Search
  bool _searchOpen = false;
  final TextEditingController _searchCtrl = TextEditingController();
  List<QuranSearchResult> _searchResults = const [];

  /// Ayah picked from search results, highlighted until audio moves on.
  String? _highlightKey;

  /// الصفحة المعلَّمة كما تُعرض هنا: تتبع الأب، وتُحدَّث فوراً حين تُحفظ العلامة من
  /// شاشة ملء الشاشة (الأب تحتها لا يعيد بناءها).
  int? _bookmarkedPage;

  /// شاشة ملء الشاشة مفتوحة فوق هذه: هي التي تتبع الصوت، وما وصلت إليه يُطبَّق هنا عند العودة.
  bool _fullscreenOpen = false;
  int? _pageFromFullscreen;

  bool get _hidesSystemBars => widget._isFullscreen && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, 604);
    _pageController = PageController(initialPage: _currentPage - 1);
    _bookmarkedPage = widget.bookmarkedPage;
    _fontSize = widget._initialFontSize ?? _fontSize;
    _isTajweedMode = widget._initialTajweedMode;
    _highlightKey = widget._initialHighlightKey;
    // ملء الشاشة على الهاتف: شريطا النظام يختفيان، ويعودان عند الخروج كما كانا
    if (_hidesSystemBars) SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // Auto page-flip when audio advances or plays
    QuranAudioService.instance.activePageNotifier.addListener(_onActivePageChanged);
    QuranAudioService.instance.activeAyahNotifier.addListener(_onActiveAyahChanged);
    QuranAudioService.instance.isPlayingNotifier.addListener(_onIsPlayingChanged);
  }

  @override
  void didUpdateWidget(covariant QuranPageMushafView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bookmarkedPage != oldWidget.bookmarkedPage) _bookmarkedPage = widget.bookmarkedPage;
  }

  @override
  void dispose() {
    if (_hidesSystemBars) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    }
    QuranAudioService.instance.activePageNotifier.removeListener(_onActivePageChanged);
    QuranAudioService.instance.activeAyahNotifier.removeListener(_onActiveAyahChanged);
    QuranAudioService.instance.isPlayingNotifier.removeListener(_onIsPlayingChanged);
    _pageController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onActiveAyahChanged() {
    if (_highlightKey != null && mounted) setState(() => _highlightKey = null);
    _syncAudioPageIfNeeded();
  }

  void _onActivePageChanged() {
    _syncAudioPageIfNeeded();
  }

  void _onIsPlayingChanged() {
    if (QuranAudioService.instance.isPlayingNotifier.value) {
      _syncAudioPageIfNeeded();
    }
  }

  /// يغصب الانتقال فوراً للصفحة التي تُتلى آياتها طالما الصوت يعمل
  void _syncAudioPageIfNeeded() {
    if (!mounted) return;
    if (_fullscreenOpen) return;
    if (!QuranAudioService.instance.isPlayingNotifier.value) return;

    final tag = QuranAudioService.instance.activeTagNotifier.value;
    final page = tag?.pageNumber ?? QuranAudioService.instance.activePageNotifier.value;
    if (page != null && page != _currentPage) {
      _goToPage(page);
    }
  }

  void _goToPage(int page) {
    final clamped = page.clamp(1, 604);
    if (_currentPage == clamped) return;
    setState(() => _currentPage = clamped);
    _reportReading();
    if (_pageController.hasClients) {
      final cur = _pageController.page?.round() ?? (_currentPage - 1);
      final diff = (clamped - 1 - cur).abs();
      if (diff == 1) {
        _pageController.animateToPage(
          clamped - 1,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeInOutCubic,
        );
      } else {
        _pageController.jumpToPage(clamped - 1);
      }
    }
  }

  String _idleTitle() {
    final names = QuranService.getPage(_currentPage)?.surahNames ?? const [];
    return names.isNotEmpty ? 'سورة ${names.first}' : 'صفحة $_currentPage';
  }

  void _startFromCurrentPage() {
    final ayahs = QuranService.getPage(_currentPage)?.ayahs ?? const [];
    if (ayahs.isEmpty) return;
    final first = ayahs.first;
    QuranAudioService.instance.playAyah(first.surahNumber, first.ayahNumberInSurah, pageNumber: _currentPage);
  }

  void _openSearch() {
    setState(() => _searchOpen = true);
    // Build the search index now rather than on the first keystroke.
    WidgetsBinding.instance.addPostFrameCallback((_) => QuranSearchService.warmUp());
  }

  void _closeSearch() {
    FocusScope.of(context).unfocus();
    setState(() {
      _searchOpen = false;
      _searchCtrl.clear();
      _searchResults = const [];
    });
  }

  void _onSearchChanged(String query) {
    setState(() => _searchResults = QuranSearchService.search(query));
  }

  void _openSearchResult(int page, {String? ayahKey}) {
    _closeSearch();
    setState(() => _highlightKey = ayahKey);
    _goToPage(page);
  }

  void _bookmarkPage(int page) {
    final pageData = QuranService.getPage(page);
    final firstAyah = pageData?.ayahs.isNotEmpty == true ? pageData!.ayahs.first : null;
    _saveBookmark(
      page,
      firstAyah?.surahNumber ?? 1,
      firstAyah?.surahName ?? 'الفاتحة',
      firstAyah?.ayahNumberInSurah ?? 1,
    );
  }

  void _saveBookmark(int page, int surahNum, String surahName, int ayah) {
    setState(() => _bookmarkedPage = page);
    widget.onSaveBookmark(page, surahNum, surahName, ayah);
  }

  /// يبلّغ الشاشة العادية بما صارت عليه القراءة في ملء الشاشة.
  void _reportReading() => widget._onReadingChanged?.call(_currentPage, _fontSize, _isTajweedMode);

  void _toggleTajweed() {
    setState(() => _isTajweedMode = !_isTajweedMode);
    _reportReading();
  }

  /// يفتح صفحة المصحف وحدها بملء الشاشة، من حيث يقف القارئ وبإعداداته. ما يجري فيها كما
  /// هنا: النقر على آية يتلوها، والتظليل والتمرير وقلب الصفحة تتبع التلاوة. وعند العودة
  /// تقف هذه الشاشة حيث انتهت تلك.
  Future<void> _openFullscreen() async {
    if (_searchOpen) _closeSearch();
    _fullscreenOpen = true;
    _pageFromFullscreen = null;
    await Navigator.of(context).push<void>(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => QuranPageMushafView._fullscreen(
          initialPage: _currentPage,
          isDark: widget.isDark,
          onClose: widget.onClose,
          onSaveBookmark: _saveBookmark,
          bookmarkedPage: _bookmarkedPage,
          fontSize: _fontSize,
          tajweedMode: _isTajweedMode,
          highlightKey: _highlightKey,
          onReadingChanged: (page, fontSize, tajweedMode) {
            _pageFromFullscreen = page;
            _fontSize = fontSize;
            _isTajweedMode = tajweedMode;
          },
        ),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
      ),
    );
    _fullscreenOpen = false;
    if (!mounted) return;
    final page = _pageFromFullscreen;
    setState(() {
      if (page != null) _currentPage = page;
    });
    // بلا حركة قلب: الشاشة تظهر على الصفحة التي كان يقرؤها
    if (page != null && _pageController.hasClients) _pageController.jumpToPage(page - 1);
  }

  Future<void> _openSurahStory(int surahNum) async {
    final newSurah = await QuranSurahStoryView.open(
      context: context,
      initialSurahNumber: surahNum,
      isDark: widget.isDark,
    );
    if (newSurah != null && mounted) {
      final startPage = QuranService.getSurahStartPage(newSurah);
      _goToPage(startPage);
    }
  }

  void _zoom(double delta) {
    final next = (_fontSize + delta).clamp(_minFontSize, _maxFontSize);
    if (next == _fontSize) return;
    setState(() => _fontSize = next);
    _reportReading();
  }

  /// شريط علوي رشيق وهادئ متناغم مع ستايل محراب:
  /// الفهرس + ملء الشاشة + البحث + رقم الصفحة الخفيف (بديلاً عن شريط التمرير السفلي الزائد).
  Widget _buildTopRow(bool isDark) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final pillFill = MihrabGlass.cardFill(context);
    final pillBorder = primary.withValues(alpha: isDark ? 0.34 : 0.24);

    Widget glassIconBtn({
      Key? key,
      required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
    }) =>
        Tooltip(
          message: tooltip,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: key,
              onTap: onTap,
              borderRadius: BorderRadius.circular(11),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: pillFill,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: pillBorder, width: 1.0),
                ),
                child: Icon(icon, size: 18, color: primary),
              ),
            ),
          ),
        );

    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Tooltip(
            message: 'العودة لفهرس القرآن الكريم',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onClose,
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: pillFill,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: pillBorder, width: 1.0),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 15.5,
                        color: primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'الفهرس',
                        style: AppTypography.font(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          glassIconBtn(
            key: const ValueKey('mushafFullscreenButton'),
            icon: Icons.fullscreen_rounded,
            tooltip: 'قراءة بملء الشاشة',
            onTap: _openFullscreen,
          ),
          const SizedBox(width: 5),
          if (!_searchOpen) ...[
            glassIconBtn(
              icon: Icons.search_rounded,
              tooltip: 'بحث',
              onTap: _openSearch,
            ),
            const SizedBox(width: 6),
            // مؤشر رقم الصفحة الخفيف في الزاوية اليسرى بدل الشريط السفلي الضخم (والنقر عليه يفتح البحث للقفز لصفحة)
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Tooltip(
                  message: 'انتقال سريع إلى صفحة',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _openSearch,
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.center,
                        constraints: const BoxConstraints(maxWidth: 86),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: pillBorder, width: 0.9),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$_currentPage / 604',
                            maxLines: 1,
                            style: AppTypography.font(
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              color: isDark ? AppColors.goldLight : primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ] else
            Expanded(
              child: TapRegion(
                onTapOutside: (_) {
                  if (_searchCtrl.text.trim().isEmpty) _closeSearch();
                },
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'كلمة من آية أو رقم صفحة',
                    filled: true,
                    fillColor: pillFill,
                    prefixIcon: Icon(Icons.search_rounded, size: 19, color: primary),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.close_rounded, size: 19),
                      tooltip: 'إغلاق البحث',
                      onPressed: _closeSearch,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: pillBorder, width: 1.0),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: pillBorder, width: 1.0),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: primary, width: 1.4),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Search results laid over the page; a typed page number is offered first.
  Widget _buildSearchResults(bool isDark) {
    final query = _searchCtrl.text.trim();
    final page = QuranSearchService.pageNumberOf(query);
    final results = _searchResults;
    final gold = isDark ? AppColors.goldLight : AppColors.goldDark;
    final muted = isDark ? Colors.white54 : Colors.black54;
    final count = (page != null ? 1 : 0) + results.length;

    return Material(
      color: isDark ? AppColors.darkCard : const Color(0xFFFFFDF8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: AppColors.gold.withValues(alpha: 0.45), width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: count == 0
          ? Center(child: Text('لا نتائج', style: TextStyle(color: muted)))
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: count,
              separatorBuilder: (_, __) => Divider(height: 1, color: AppColors.gold.withValues(alpha: 0.15)),
              itemBuilder: (context, i) {
                if (page != null && i == 0) {
                  return ListTile(
                    dense: true,
                    leading: Icon(Icons.menu_book_rounded, color: gold, size: 20),
                    title: Text('الصفحة $page', style: const TextStyle(fontWeight: FontWeight.bold)),
                    onTap: () => _openSearchResult(page),
                  );
                }
                final r = results[i - (page != null ? 1 : 0)];
                return InkWell(
                  onTap: () => _openSearchResult(r.pageNumber, ayahKey: r.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text(
                              'سورة ${r.surahName} · ${r.ayahNumber}',
                              style: GoogleFonts.amiri(fontSize: 13, fontWeight: FontWeight.bold, color: gold),
                            ),
                            const Spacer(),
                            Text('ص ${r.pageNumber}', style: TextStyle(fontSize: 11, color: muted)),
                          ],
                        ),
                        Text(
                          r.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          style: GoogleFonts.amiri(fontSize: 15, height: 1.7),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  /// صفحات المصحف الـ604: هي نفسها في الشاشة العادية وفي ملء الشاشة.
  Widget _buildPages(bool isDark, bool isMobile) {
    return PageView.builder(
      controller: _pageController,
      itemCount: 604,
      reverse: false, // Reversing page flip direction
      onPageChanged: (idx) {
        setState(() => _currentPage = idx + 1);
        _reportReading();
      },
      itemBuilder: (context, idx) {
        final pageNum = idx + 1;
        final pageData = QuranService.getPage(pageNum);
        if (pageData == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _MushafPageCard(
          key: ValueKey('mushaf_page_$pageNum'),
          page: pageData,
          isDark: isDark,
          isMobile: isMobile,
          fontSize: _fontSize,
          isTajweedMode: _isTajweedMode,
          onSaveBookmark: _saveBookmark,
          onZoomIn: () => _zoom(2),
          onZoomOut: () => _zoom(-2),
          onBookmark: () => _bookmarkPage(pageNum),
          isBookmarked: _bookmarkedPage == pageNum,
          highlightKey: _highlightKey,
          onToggleTajweed: _toggleTajweed,
          onOpenSurahStory: _openSurahStory,
          onExitFullscreen: widget._isFullscreen ? () => Navigator.of(context).maybePop() : null,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isMobile = MediaQuery.of(context).size.width < 600;
    final showResults = _searchOpen &&
        (QuranSearchService.pageNumberOf(_searchCtrl.text) != null ||
            QuranSearchService.skeleton(_searchCtrl.text).length >= 2);

    if (widget._isFullscreen) {
      return Scaffold(
        body: SafeArea(
          child: CallbackShortcuts(
            bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop()},
            child: Focus(
              autofocus: true,
              child: Padding(
                padding: isMobile ? const EdgeInsets.all(4) : const EdgeInsets.all(10),
                child: _buildPages(isDark, isMobile),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopRow(isDark),
        SizedBox(height: isMobile ? 3 : 5),

        // Fixed audio bar with collapsible listening options
        QuranAudioBar(
          isDark: isDark,
          idleTitle: _idleTitle(),
          onStart: _startFromCurrentPage,
          currentPage: _currentPage,
        ),
        SizedBox(height: isMobile ? 5 : 8),

        // 604-Page PageView — يملأ كامل المساحة المتبقية للقراءة بعد إزالة الشريط السفلي
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _buildPages(isDark, isMobile)),
              if (showResults) Positioned.fill(child: _buildSearchResults(isDark)),
            ],
          ),
        ),
      ],
    );
  }
}

class _PageSurahSegment {
  final int surahNumber;
  final String surahName;
  final List<QuranAyah> ayahs;

  const _PageSurahSegment({
    required this.surahNumber,
    required this.surahName,
    required this.ayahs,
  });
}

class _MushafPageCard extends StatefulWidget {
  final QuranPage page;
  final bool isDark;
  final bool isMobile;
  final double fontSize;
  final bool isTajweedMode;
  final void Function(int page, int surahNum, String surahName, int ayah) onSaveBookmark;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onBookmark;
  final bool isBookmarked;
  final VoidCallback onToggleTajweed;
  final void Function(int surahNum)? onOpenSurahStory;

  /// في ملء الشاشة فقط: زر في رأس الصفحة يعيد إلى الشاشة العادية.
  final VoidCallback? onExitFullscreen;

  /// Ayah picked from search results (`surah:ayah`), highlighted like the playing ayah.
  final String? highlightKey;

  const _MushafPageCard({
    super.key,
    required this.page,
    required this.isDark,
    required this.isMobile,
    required this.fontSize,
    required this.isTajweedMode,
    required this.onSaveBookmark,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onBookmark,
    required this.isBookmarked,
    required this.onToggleTajweed,
    this.onOpenSurahStory,
    this.onExitFullscreen,
    this.highlightKey,
  });

  @override
  State<_MushafPageCard> createState() => _MushafPageCardState();
}

class _MushafPageCardState extends State<_MushafPageCard> {
  final List<GestureRecognizer> _recognizers = [];
  final Map<String, GlobalKey> _ayahKeys = {};
  final GlobalKey _scrollKey = GlobalKey();

  /// الآية الحالية المظلّلة — تُحدَّث فوراً عند النقر ثم تتابع الصوت
  String? _activeAyahKey;

  /// ScrollController لحفظ موضع التمرير عند إعادة البناء
  final ScrollController _scrollController = ScrollController();

  void _openAyahTafsir(int surahNum, String surahName, int ayahNum) {
    final surahInfo = quranSurahsInfo.firstWhere(
      (s) => s.number == surahNum,
      orElse: () => SurahInfo(number: surahNum, name: surahName, ayahCount: 7, startJuz: 1),
    );
    QuranAyahTafsirSheet.show(
      context: context,
      surahNumber: surahNum,
      surahName: surahName,
      initialAyahNumber: ayahNum,
      totalAyahs: surahInfo.ayahCount,
      isDark: widget.isDark,
    );
  }

  @override
  void initState() {
    super.initState();
    // Listen to audio service to keep highlight in sync when audio advances automatically
    QuranAudioService.instance.activeAyahNotifier.addListener(_onAudioAyahChanged);
    // Sync initial state if audio is already playing
    _activeAyahKey = QuranAudioService.instance.activeAyahNotifier.value;
  }

  @override
  void dispose() {
    QuranAudioService.instance.activeAyahNotifier.removeListener(_onAudioAyahChanged);
    _scrollController.dispose();
    _clearRecognizers();
    _ayahKeys.clear();
    super.dispose();
  }

  /// Called when audio service advances to next ayah — syncs highlight and auto-scrolls down if needed
  void _onAudioAyahChanged() {
    final key = QuranAudioService.instance.activeAyahNotifier.value;
    if (mounted && _activeAyahKey != key) {
      setState(() => _activeAyahKey = key);
    }
    if (key != null) {
      _scrollToAyahIfNeeded(key);
    }
  }

  /// Automatically scrolls down smoothly to the active ayah if it moves out of view at the bottom
  void _scrollToAyahIfNeeded(String ayahKey) {
    if (!QuranAudioService.instance.isPlayingNotifier.value) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!QuranAudioService.instance.isPlayingNotifier.value) return;
      if (_activeAyahKey != ayahKey) return;

      final key = _ayahKeys[ayahKey];
      final ayahContext = key?.currentContext;
      if (ayahContext == null || !ayahContext.mounted) return;

      final renderBox = ayahContext.findRenderObject() as RenderBox?;
      final scrollBox = _scrollKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox == null || scrollBox == null) return;

      final offset = renderBox.localToGlobal(Offset.zero, ancestor: scrollBox);
      final itemY = offset.dy;
      final viewportHeight = scrollBox.size.height;

      // If active ayah is below view (near or past bottom of the card) or above top
      if (itemY > viewportHeight - 75 || itemY < 15) {
        Scrollable.ensureVisible(
          ayahContext,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOutCubic,
          alignment: 0.28,
        );
      }
    });
  }

  /// Instantly highlights an ayah and fires playback — zero perceived lag
  void _tapAyah(int surahNum, int ayahNum, {int? pageNumber}) {
    final key = '$surahNum:$ayahNum';
    setState(() => _activeAyahKey = key);
    QuranAudioService.instance.playAyah(surahNum, ayahNum, pageNumber: pageNumber);
    _scrollToAyahIfNeeded(key);
  }



  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  List<_PageSurahSegment> _getSegments(List<QuranAyah> ayahs) {
    final segments = <_PageSurahSegment>[];
    if (ayahs.isEmpty) return segments;

    int? currentSurah;
    String currentSurahName = '';
    List<QuranAyah> currentAyahs = [];

    for (final a in ayahs) {
      if (currentSurah == null || a.surahNumber != currentSurah) {
        if (currentAyahs.isNotEmpty) {
          segments.add(_PageSurahSegment(
            surahNumber: currentSurah!,
            surahName: currentSurahName,
            ayahs: List.unmodifiable(currentAyahs),
          ));
          currentAyahs = [];
        }
        currentSurah = a.surahNumber;
        currentSurahName = a.surahName;
      }
      currentAyahs.add(a);
    }

    if (currentAyahs.isNotEmpty) {
      segments.add(_PageSurahSegment(
        surahNumber: currentSurah!,
        surahName: currentSurahName,
        ayahs: List.unmodifiable(currentAyahs),
      ));
    }

    return segments;
  }

  /// Builds a single inline Quranic text widget for one Surah segment on this page.
  /// Each Ayah is inline (like a real Mushaf) with:
  /// - Gold `backgroundColor` on the ENTIRE Ayah text when it is actively playing.
  /// - TapGestureRecognizer per Ayah for instant tap-to-play with zero perceived lag.
  Widget _buildSegmentText({
    required BuildContext context,
    required _PageSurahSegment segment,
    required QuranPage page,
    required bool isDark,
    required double fontSize,
    required bool isTajweedMode,
  }) {
    final spans = <InlineSpan>[];

    for (final a in segment.ayahs) {
      final ayahKey = '${a.surahNumber}:${a.ayahNumberInSurah}';
      final isActive = _activeAyahKey == ayahKey || widget.highlightKey == ayahKey;

      // Background color for the active Ayah — renders across all lines naturally
      final activeBg = isActive
          ? AppColors.gold.withValues(alpha: isDark ? 0.22 : 0.15)
          : null;

      // Anchor key for precise auto-scroll tracking
      final anchorKey = _ayahKeys.putIfAbsent(ayahKey, () => GlobalKey());
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: SizedBox(
          key: anchorKey,
          width: 0,
          height: 0,
        ),
      ));

      if (isTajweedMode) {
        // Tajweed mode — tap for audio + long press for tafsir
        final tajweedChildren = QuranService.buildTajweedSpans(
          a.tajweedText,
          fontSize: fontSize,
          isDark: isDark,
        );
        final tapRec = AyahTapAndLongPressGestureRecognizer();
        tapRec.onTap = () => _tapAyah(a.surahNumber, a.ayahNumberInSurah, pageNumber: page.pageNumber);
        tapRec.onLongPress = () => _openAyahTafsir(a.surahNumber, a.surahName, a.ayahNumberInSurah);
        _recognizers.add(tapRec);

        spans.add(TextSpan(
          children: tajweedChildren.map((ts) {
            final span = ts as TextSpan; // ignore: unnecessary_cast
            return TextSpan(
              text: span.text,
              style: span.style?.copyWith(backgroundColor: activeBg) ??
                  TextStyle(backgroundColor: activeBg),
              recognizer: tapRec,
            );
          }).toList(),
        ));
      } else {
        // Normal Uthmani mode — tap for audio + long press for tafsir
        final tapRec = AyahTapAndLongPressGestureRecognizer();
        tapRec.onTap = () => _tapAyah(a.surahNumber, a.ayahNumberInSurah, pageNumber: page.pageNumber);
        tapRec.onLongPress = () => _openAyahTafsir(a.surahNumber, a.surahName, a.ayahNumberInSurah);
        _recognizers.add(tapRec);

        spans.add(TextSpan(
          text: a.uthmaniText,
          style: GoogleFonts.amiri(
            fontSize: fontSize,
            height: 2.15,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            fontWeight: FontWeight.normal,
            backgroundColor: activeBg,
          ),
          recognizer: tapRec,
        ));
      }

      // Ayah ornament ﴿١﴾ — tap for audio + long press for tafsir
      final ornamentTap = AyahTapAndLongPressGestureRecognizer();
      ornamentTap.onTap = () => _tapAyah(a.surahNumber, a.ayahNumberInSurah, pageNumber: page.pageNumber);
      ornamentTap.onLongPress = () => _openAyahTafsir(a.surahNumber, a.surahName, a.ayahNumberInSurah);
      _recognizers.add(ornamentTap);

      spans.add(TextSpan(
        text: ' ${QuranService.formatAyahBracket(a.ayahNumberInSurah)} ',
        style: GoogleFonts.amiri(
          fontSize: fontSize * 0.88,
          fontWeight: FontWeight.bold,
          color: isActive ? AppColors.goldDark : (isDark ? AppColors.goldLight : AppColors.goldDark),
          backgroundColor: activeBg,
        ),
        recognizer: ornamentTap,
      ));
    }

    // GestureDetector wraps the whole segment for long-press bookmark on last active ayah
    // (TextSpan.recognizer only supports one gesture per span)
    return GestureDetector(
      onLongPress: () {
        // Long press → bookmark the first ayah of this segment as default
        final firstAyah = segment.ayahs.first;
        widget.onSaveBookmark(
          page.pageNumber,
          firstAyah.surahNumber,
          firstAyah.surahName,
          firstAyah.ayahNumberInSurah,
        );
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            'تم حفظ علامة القراءة: سورة ${firstAyah.surahName} - الآية ${QuranService.toArabicDigits(firstAyah.ayahNumberInSurah)}',
          ),
          duration: const Duration(seconds: 2),
        ));
      },
      child: Text.rich(
        TextSpan(children: spans),
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();

    final page = widget.page;
    final isDark = widget.isDark;
    final isMobile = widget.isMobile;
    final fontSize = widget.fontSize;
    final isTajweedMode = widget.isTajweedMode;

    // Header title for single or multiple Surahs
    final surahTitle = page.surahNames.isNotEmpty
        ? page.surahNames.map((s) => 'سورة $s').join(' • ')
        : '';

    final segments = _getSegments(page.ayahs);

    final primary = Theme.of(context).colorScheme.primary;
    final pageBorderColor = Color.lerp(AppColors.gold, primary, 0.25)!
        .withValues(alpha: isDark ? 0.36 : 0.34);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: isMobile ? 1 : 2),
      padding: EdgeInsets.fromLTRB(
        isMobile ? 10 : 14,
        isMobile ? 8 : 12,
        isMobile ? 10 : 14,
        isMobile ? 6 : 10,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: pageBorderColor, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: isDark ? 0.08 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Mushaf Page Top Header
          _buildHeader(page, isDark, surahTitle),
          const SizedBox(height: 6),

          // Scrollable page content
          Expanded(
            child: SingleChildScrollView(
              key: _scrollKey,
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final seg in segments) ...[
                    // Surah Header Banner if Surah starts on this page (ayah 1)
                    if (seg.ayahs.first.ayahNumberInSurah == 1) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Theme.of(context).primaryColor.withValues(alpha: 0.15),
                              AppColors.gold.withValues(alpha: 0.15),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          'سُورَةُ ${QuranService.getSurahName(seg.surahNumber)}',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.amiri(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.goldLight : AppColors.goldDark,
                          ),
                        ),
                      ),
                      // Standalone Basmalah (all surahs except At-Tawbah 9 and Al-Fatiha 1)
                      if (seg.surahNumber != 9 && seg.surahNumber != 1) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.amiri(
                              fontSize: fontSize * 0.95,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                          ),
                        ),
                      ],
                    ],

                    // One inline Text.rich for the whole segment — authentic Quranic flow
                    _buildSegmentText(
                      context: context,
                      segment: seg,
                      page: page,
                      isDark: isDark,
                      fontSize: fontSize,
                      isTajweedMode: isTajweedMode,
                    ),
                    if (seg != segments.last) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),

          // Mushaf Page Bottom Footer (نفس ستايل الهيدر العلوي تماماً)
          _buildFooter(page, isDark),
        ],
      ),
    );
  }

  Widget _buildHeader(QuranPage page, bool isDark, String surahTitle) {
    final gold = isDark ? AppColors.goldLight : AppColors.goldDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.gold.withValues(alpha: 0.3), width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                surahTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.amiri(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: gold,
                ),
              ),
            ),
          ),
          _headerChip(Icons.text_decrease_rounded, 'تصغير الخط', widget.onZoomOut, isDark),
          const SizedBox(width: 5),
          _headerChip(Icons.text_increase_rounded, 'تكبير الخط', widget.onZoomIn, isDark),
          const SizedBox(width: 5),
          _headerChip(
            widget.isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            'حفظ علامة القراءة',
            widget.onBookmark,
            isDark,
            active: widget.isBookmarked,
          ),
          const SizedBox(width: 5),
          _headerChip(
            Icons.auto_stories_rounded,
            'قصة السورة ومقاصدها',
            () {
              final surahNum = page.surahNumbers.isNotEmpty ? page.surahNumbers.first : 1;
              widget.onOpenSurahStory?.call(surahNum);
            },
            isDark,
          ),
          if (widget.onExitFullscreen != null) ...[
            const SizedBox(width: 5),
            _headerChip(Icons.fullscreen_exit_rounded, 'الخروج من ملء الشاشة', widget.onExitFullscreen!, isDark),
          ],
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                'الجزء ${page.juzNumber}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.amiri(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: gold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Icon-only chip for the top of the page, styled calmly in harmony with the new design.
  Widget _headerChip(IconData icon, String tooltip, VoidCallback onTap, bool isDark, {bool active = false}) {
    final accent = isDark ? AppColors.goldLight : AppColors.goldDark;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.gold.withValues(alpha: active ? 0.22 : 0.09),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: AppColors.gold.withValues(alpha: active ? 0.55 : 0.22),
              width: 0.8,
            ),
          ),
          child: Icon(icon, size: 15, color: accent),
        ),
      ),
    );
  }

  /// Mushaf Page Bottom Footer — styled exactly like _buildHeader
  Widget _buildFooter(QuranPage page, bool isDark) {
    final gold = isDark ? AppColors.goldLight : AppColors.goldDark;
    final hizbNum = (((page.hizbQuarter - 1) ~/ 4) + 1);
    final quarterNum = (((page.hizbQuarter - 1) % 4) + 1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.gold.withValues(alpha: 0.3), width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'الحزب $hizbNum',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.amiri(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: gold,
                    ),
                  ),
                ),
              ),
              _buildTajweedChip(isDark),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    'الربع $quarterNum',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.amiri(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: gold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (widget.isTajweedMode) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 2),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  _legendItem(const Color(0xFFDC2626), 'مد لازم ومتصل', isDark),
                  _legendItem(const Color(0xFFEA580C), 'مد جائز وعارض', isDark),
                  _legendItem(const Color(0xFF059669), 'غنة وإخفاء وإدغام', isDark),
                  _legendItem(const Color(0xFF0284C7), 'قلقلة', isDark),
                  _legendItem(const Color(0xFFD97706), 'إقلاب', isDark),
                  _legendItem(isDark ? Colors.white38 : Colors.black38, 'لا يُلفظ', isDark),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTajweedChip(bool isDark) {
    final gold = isDark ? AppColors.goldLight : AppColors.goldDark;
    final isOn = widget.isTajweedMode;
    return Tooltip(
      message: isOn ? 'إخفاء ألوان ودليل التجويد' : 'تفعيل ألوان أحكام التجويد',
      child: InkWell(
        onTap: widget.onToggleTajweed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.gold.withValues(alpha: isOn ? 0.22 : 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isOn ? AppColors.goldDark : AppColors.gold.withValues(alpha: 0.25),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isOn ? Icons.palette_rounded : Icons.palette_outlined,
                size: 14,
                color: gold,
              ),
              const SizedBox(width: 4),
              Text(
                'أحكام التجويد',
                style: GoogleFonts.amiri(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: gold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legendItem(Color color, String label, bool isDark) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.amiri(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white70 : Colors.black87,
          ),
        ),
      ],
    );
  }
}

