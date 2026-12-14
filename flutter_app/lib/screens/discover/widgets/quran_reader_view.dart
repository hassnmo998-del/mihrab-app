import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../../services/quran_audio_service.dart';
import '../../../services/quran_service.dart';
import '../../../services/surah_story_service.dart';
import '../../../services/tafsir_service.dart';
import 'quran_data_constants.dart';
import 'quran_dome_tabs.dart';
import 'quran_page_mushaf_view.dart';
import 'quran_surah_reader_view.dart';

/// منسّق قسم القرآن الكريم (الفهرس الموحّد + قارئ المصحف):
/// - الفهرس: تدرّج علوي بلا وصف مع زر الرجوع وأيقونة البحث، وقبة مسطحة نصّية
///   (السور | الأجزاء | الصفحات) ثابتة أفقياً وديناميكية مع السكرول العمودي،
///   وكروت موحّدة هادئة الإضاءة ومريحة للعين، وبلا شريط صوت (يبقى الصوت في القراءة فقط).
/// - وضع القراءة: مصحف المدينة 604 صفحات بكل ميزاته بلا شريط تمرير سفلي زائد.
class QuranReaderView extends StatefulWidget {
  final bool isDark;

  /// Leaves the Quran section (back to Discover).
  final VoidCallback onExit;

  const QuranReaderView({super.key, this.isDark = false, required this.onExit});

  @override
  State<QuranReaderView> createState() => _QuranReaderViewState();
}

class _QuranReaderViewState extends State<QuranReaderView> {
  late final PageController _indexPageController = PageController(initialPage: 0);
  int _selectedTabIndex = 0; // 0: السور، 1: الأجزاء، 2: الصفحات

  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  String _searchQuery = '';

  // Active view: 'index', 'mushaf_page', 'surah_scroll'
  String _viewMode = 'index';
  int _targetPage = 1;
  int? _targetAyah;
  Map<String, dynamic>? _targetSurah;

  bool _isLoadingQuran = !QuranService.isLoaded;

  // Persistent Bookmark
  int? _bookmarkedPage;
  int? _bookmarkedSurahNumber;
  String? _bookmarkedSurahName;
  int? _bookmarkedAyah;
  String? _bookmarkedDate;

  @override
  void initState() {
    super.initState();
    _loadBookmark();
    _initQuranData();
    _searchCtrl.addListener(() {
      final q = _searchCtrl.text.trim();
      if (q != _searchQuery) {
        setState(() => _searchQuery = q);
      }
    });
  }

  Future<void> _initQuranData() async {
    if (!QuranService.isLoaded) {
      setState(() => _isLoadingQuran = true);
      await QuranService.ensureLoaded();
      if (mounted) setState(() => _isLoadingQuran = false);
    }
    // Pre-warm Tafsir and Surah Stories in background
    TafsirService.ensureLoaded();
    SurahStoryService.ensureLoaded();
  }

  @override
  void dispose() {
    _indexPageController.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen && _searchCtrl.text.trim().isEmpty) {
        _searchFocus.unfocus();
      }
    });
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _collapseSearchIfEmpty() {
    if (_searchOpen && _searchCtrl.text.trim().isEmpty) {
      _searchFocus.unfocus();
      setState(() => _searchOpen = false);
    }
  }

  double _currentIndexProgress() {
    if (_indexPageController.hasClients && _indexPageController.positions.length == 1) {
      return _indexPageController.page ?? _selectedTabIndex.toDouble();
    }
    return _selectedTabIndex.toDouble();
  }

  void _selectIndexTab(int index) {
    if (index == _selectedTabIndex) return;
    setState(() => _selectedTabIndex = index);
    if (_indexPageController.hasClients) {
      _indexPageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final page = prefs.getInt('quran_bookmark_page');
    final surahNum = prefs.getInt('quran_bookmark_surah_num');
    final surahName = prefs.getString('quran_bookmark_surah_name');
    final ayah = prefs.getInt('quran_bookmark_ayah') ?? 1;
    final date = prefs.getString('quran_bookmark_date');

    if (!mounted) return;
    setState(() {
      _bookmarkedPage = page;
      _bookmarkedSurahNumber = surahNum;
      _bookmarkedSurahName = surahName;
      _bookmarkedAyah = ayah;
      _bookmarkedDate = date;

      // If user has a saved bookmark, jump directly to that page
      if (page != null && page >= 1 && page <= 604 && _viewMode == 'index') {
        _targetPage = page;
        _targetAyah = ayah;
        _viewMode = 'mushaf_page';
      }
    });
  }

  Future<void> _saveBookmark(int page, int surahNum, String surahName, int ayah) async {
    final prefs = await SharedPreferences.getInstance();
    final nowStr =
        '${DateTime.now().year}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().day.toString().padLeft(2, '0')}';
    await prefs.setInt('quran_bookmark_page', page);
    await prefs.setInt('quran_bookmark_surah_num', surahNum);
    await prefs.setString('quran_bookmark_surah_name', surahName);
    await prefs.setInt('quran_bookmark_ayah', ayah);
    await prefs.setString('quran_bookmark_date', nowStr);

    if (!mounted) return;
    setState(() {
      _bookmarkedPage = page;
      _bookmarkedSurahNumber = surahNum;
      _bookmarkedSurahName = surahName;
      _bookmarkedAyah = ayah;
      _bookmarkedDate = nowStr;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم حفظ علامة التلاوة: صفحة $page - سورة $surahName (الآية $ayah) ✨'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openPage(int page, {int? jumpToAyah}) {
    setState(() {
      _targetPage = page.clamp(1, 604);
      _targetAyah = jumpToAyah;
      _viewMode = 'mushaf_page';
    });
  }

  void _openSurah(Map<String, dynamic> surah) {
    final surahNum = surah['number'] as int;
    final startPage = QuranService.getSurahStartPage(surahNum);
    _openPage(startPage);
  }

  void _openSurahContinuous(Map<String, dynamic> surah) {
    setState(() {
      _targetSurah = surah;
      _viewMode = 'surah_scroll';
    });
  }

  void _closeReading() {
    setState(() {
      _viewMode = 'index';
      _targetSurah = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final padding = switch (_viewMode) {
      'mushaf_page' => isMobile
          ? const EdgeInsets.fromLTRB(6, 4, 6, 4)
          : const EdgeInsets.fromLTRB(12, 8, 12, 8),
      'surah_scroll' => const EdgeInsets.fromLTRB(12, 8, 12, 8),
      _ => EdgeInsets.zero, // الفهرس يمتد بتدرّجه العلوي من الحافة إلى الحافة
    };

    // System back: reading view → index → leave the section.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_viewMode == 'index') {
          widget.onExit();
        } else {
          _closeReading();
        }
      },
      child: Padding(
        padding: padding,
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoadingQuran) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              const Text(
                'جاري تحميل المصحف الشريف وأحكام التجويد...',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    if (_viewMode == 'mushaf_page') {
      return QuranPageMushafView(
        initialPage: _targetPage,
        initialAyah: _targetAyah,
        isDark: widget.isDark,
        onClose: _closeReading,
        onSaveBookmark: _saveBookmark,
        bookmarkedPage: _bookmarkedPage,
      );
    }

    if (_viewMode == 'surah_scroll' && _targetSurah != null) {
      return SingleChildScrollView(
        child: QuranSurahReaderView(
          surah: _targetSurah!,
          isDark: widget.isDark,
          onClose: _closeReading,
          onSaveBookmark: (sNum, sName, aNum) =>
              _saveBookmark(QuranService.getSurahStartPage(sNum), sNum, sName, aNum),
          bookmarkedSurahNumber: _bookmarkedSurahNumber,
          onOpenSurah: _openSurahContinuous,
        ),
      );
    }

    // Ensure audio engine is initialized when entering Quran section
    QuranAudioService.instance.init();

    return _buildIndexView(context);
  }

  Widget _buildIndexView(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final hasBookmark = _bookmarkedPage != null ||
        (_bookmarkedSurahNumber != null && _bookmarkedSurahName != null);
    final showSearchBox = _searchOpen || _searchQuery.isNotEmpty;

    Widget buildTopHeader() => Container(
          decoration: MihrabGlass.pageTopGradient(context),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // صف العنوان: زر الرجوع + «القرآن الكريم» (بلا وصف) + أيقونة البحث بالستايل المعتاد
              Row(
                children: [
                  _QuranHeaderIconPill(
                    tooltip: 'رجوع',
                    onTap: widget.onExit,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'القرآن الكريم',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        color: isDark ? Colors.white : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                  TapRegion(
                    groupId: 'quranIndexSearchGroup',
                    child: _QuranHeaderIconPill(
                      key: const ValueKey('quranIndexSearchToggle'),
                      tooltip: 'بحث في الفهرس',
                      highlighted: showSearchBox,
                      onTap: _toggleSearch,
                      child: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),

              // حقل البحث القابل للفتح والطي تلقائياً عند النقر خارجه وهو فارغ
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: showSearchBox
                    ? TapRegion(
                        groupId: 'quranIndexSearchGroup',
                        onTapOutside: (_) => _collapseSearchIfEmpty(),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: TextField(
                            key: const ValueKey('quranIndexSearchField'),
                            controller: _searchCtrl,
                            focusNode: _searchFocus,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'ابحث باسم السورة، الجزء، أو رقم الصفحة...',
                              prefixIcon: Icon(Icons.search_rounded, size: 20, color: primary),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded, size: 18),
                                      tooltip: 'مسح البحث',
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        _collapseSearchIfEmpty();
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: MihrabGlass.cardFill(context),
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: MihrabGlass.glowingBorder(context),
                                  width: 1.15,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: MihrabGlass.glowingBorder(context),
                                  width: 1.15,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(color: primary, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),

              // شريط علامة آخر تلاوة بشكل هادئ ومختصر ومتناغم
              if (hasBookmark) ...[
                const SizedBox(height: 10),
                _buildCalmBookmarkStrip(context, isDark, primary),
              ],
            ],
          ),
        );

    Widget buildDome() => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: AnimatedBuilder(
                animation: _indexPageController,
                builder: (context, _) => QuranDomeTabs(
                  pageProgress: _currentIndexProgress(),
                  onSelect: _selectIndexTab,
                ),
              ),
            ),
          ),
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildTopHeader(),
              buildDome(),
              const SizedBox(height: 10),
              switch (_selectedTabIndex) {
                1 => _buildJuzesList(context, isDark, shrinkWrap: true),
                2 => _buildPagesList(context, isDark, shrinkWrap: true),
                _ => _buildSurahsList(context, isDark, shrinkWrap: true),
              },
            ],
          );
        }

        // NestedScrollView:
        // - عند السكرول العمودي يصعد التدرّج العلوي والقبة بسلاسة مع القائمة
        // - عند السكرول العرضي بين «السور | الأجزاء | الصفحات» تبقى القبة ثابتة وتنزلق إضاءتها بنعومة
        return NestedScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildTopHeader(),
                  buildDome(),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ],
          body: PageView(
            controller: _indexPageController,
            onPageChanged: (idx) {
              if (_selectedTabIndex != idx) {
                setState(() => _selectedTabIndex = idx);
              }
            },
            children: [
              _buildSurahsList(context, isDark),
              _buildJuzesList(context, isDark),
              _buildPagesList(context, isDark),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCalmBookmarkStrip(BuildContext context, bool isDark, Color primary) {
    final bookmarkSubtitle = _bookmarkedPage != null
        ? 'صفحة $_bookmarkedPage • سورة ${_bookmarkedSurahName ?? ""} (آية $_bookmarkedAyah)'
        : 'سورة $_bookmarkedSurahName (آية $_bookmarkedAyah)';

    return _QuranCalmCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      onTap: () => _openPage(
        _bookmarkedPage ?? QuranService.getSurahStartPage(_bookmarkedSurahNumber ?? 1),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.20 : 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.36 : 0.26),
                width: 0.9,
              ),
            ),
            child: Icon(Icons.bookmark_rounded, color: primary, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'علامة آخر تلاوة',
                      style: AppTypography.font(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                    if (_bookmarkedDate != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        '• $_bookmarkedDate',
                        style: AppTypography.font(
                          fontSize: 10.5,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  bookmarkSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.26 : 0.14),
              borderRadius: BorderRadius.circular(AppRadius.rPill),
              border: Border.all(color: primary.withValues(alpha: 0.55), width: 1),
            ),
            child: Text(
              'متابعة',
              style: AppTypography.font(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSurahsList(BuildContext context, bool isDark, {bool shrinkWrap = false}) {
    final filtered = kQuranSurahs.where((s) {
      if (_searchQuery.isEmpty) return true;
      return s['name'].toString().contains(_searchQuery) ||
          s['number'].toString().contains(_searchQuery) ||
          s['english'].toString().toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    if (filtered.isEmpty) {
      return _buildEmptySearch(isDark, 'لا توجد سورة تطابق «$_searchQuery»');
    }

    return MihrabResponsiveListView(
      key: const PageStorageKey<String>('quran_index_surahs'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap
          ? const NeverScrollableScrollPhysics()
          : const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      maxColumns: 3,
      twoColAt: 640,
      threeColAt: 980,
      maxContentWidth: 1180,
      horizontalGap: 10,
      verticalGap: 8,
      itemCount: filtered.length,
      itemBuilder: (context, idx) {
        final s = filtered[idx];
        final surahNum = s['number'] as int;
        final isMeccan = s['type'] == 'meccan';
        final startPage = QuranService.getSurahStartPage(surahNum);

        return _QuranIndexCard(
          isDark: isDark,
          title: 'سورة ${s['name']}',
          titleBadge: _RevelationMicroTag(isMeccan: isMeccan, isDark: isDark),
          subtitle: '${s['verses']} آية • الجزء ${s['juz']}',
          trailingMeta: 'ص $startPage',
          onTap: () => _openSurah(s),
        );
      },
    );
  }

  Widget _buildJuzesList(BuildContext context, bool isDark, {bool shrinkWrap = false}) {
    final filtered = kQuranJuzes.where((juz) {
      if (_searchQuery.isEmpty) return true;
      return juz['number'].toString().contains(_searchQuery) ||
          juz['startText'].toString().contains(_searchQuery) ||
          juz['surahName'].toString().contains(_searchQuery) ||
          'الجزء ${juz['number']}'.contains(_searchQuery);
    }).toList();

    if (filtered.isEmpty) {
      return _buildEmptySearch(isDark, 'لا يوجد جزء يطابق «$_searchQuery»');
    }

    return MihrabResponsiveListView(
      key: const PageStorageKey<String>('quran_index_juzes'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap
          ? const NeverScrollableScrollPhysics()
          : const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      maxColumns: 3,
      twoColAt: 640,
      threeColAt: 980,
      maxContentWidth: 1180,
      horizontalGap: 10,
      verticalGap: 8,
      itemCount: filtered.length,
      itemBuilder: (context, idx) {
        final juz = filtered[idx];
        final juzNum = juz['number'] as int;
        final ayahNum = juz['ayah'] as int;
        final surah = kQuranSurahs.firstWhere(
          (su) => su['name'] == juz['surahName'],
          orElse: () => kQuranSurahs.first,
        );
        final surahNum = surah['number'] as int;
        final startPage = QuranService.getAyah(surahNum, ayahNum)?.pageNumber ??
            QuranService.getSurahStartPage(surahNum);

        return _QuranIndexCard(
          isDark: isDark,
          title: 'الجزء $juzNum • ${juz['startText']}',
          subtitle: 'يبدأ من سورة ${juz['surahName']} • آية $ayahNum',
          trailingMeta: 'ص $startPage',
          onTap: () => _openPage(startPage, jumpToAyah: ayahNum),
        );
      },
    );
  }

  Widget _buildPagesList(BuildContext context, bool isDark, {bool shrinkWrap = false}) {
    final pages = List.generate(604, (i) => i + 1).where((p) {
      if (_searchQuery.isEmpty) return true;
      if (p.toString() == _searchQuery) return true;
      final pageData = QuranService.getPage(p);
      if (pageData == null) return false;
      return pageData.surahNames.any((name) => name.contains(_searchQuery)) ||
          'جزء ${pageData.juzNumber}'.contains(_searchQuery);
    }).toList();

    if (pages.isEmpty) {
      return _buildEmptySearch(isDark, 'لا توجد صفحة تطابق «$_searchQuery»');
    }

    return MihrabResponsiveListView(
      key: const PageStorageKey<String>('quran_index_pages'),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap
          ? const NeverScrollableScrollPhysics()
          : const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      maxColumns: 3,
      twoColAt: 640,
      threeColAt: 980,
      maxContentWidth: 1180,
      horizontalGap: 10,
      verticalGap: 8,
      itemCount: pages.length,
      itemBuilder: (context, idx) {
        final pageNum = pages[idx];
        final pageData = QuranService.getPage(pageNum);
        final surahTitle = pageData?.surahNames.isNotEmpty == true
            ? 'سورة ${pageData!.surahNames.join(' • ')}'
            : 'صفحة $pageNum';
        final juzNum = pageData?.juzNumber ?? 1;
        final hizbNum = ((pageData?.hizbQuarter ?? 1) - 1) ~/ 4 + 1;

        return _QuranIndexCard(
          isDark: isDark,
          leadingNumber: '$pageNum',
          title: surahTitle,
          subtitle: 'الجزء $juzNum • الحزب $hizbNum',
          onTap: () => _openPage(pageNum),
        );
      },
    );
  }

  Widget _buildEmptySearch(bool isDark, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTypography.font(
            fontSize: 13.5,
            color: isDark ? Colors.white60 : Colors.black54,
          ),
        ),
      ),
    );
  }
}

/// كرت موحّد وهادئ للعين يُستخدم بالتساوي في السور والأجزاء والصفحات:
/// - نفس الروح الزجاجية لكن بإضاءة ناعمة غير صاخبة تريح العين أثناء التصفح الطويل.
/// - بلا ترقيم للسور والأجزاء، مع ترقيم صغير هادئ للصفحات فقط ([leadingNumber]).
class _QuranIndexCard extends StatelessWidget {
  final bool isDark;
  final String? leadingNumber;
  final String title;
  final Widget? titleBadge;
  final String subtitle;
  final String? trailingMeta;
  final VoidCallback onTap;

  const _QuranIndexCard({
    required this.isDark,
    this.leadingNumber,
    required this.title,
    this.titleBadge,
    required this.subtitle,
    this.trailingMeta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final subColor = isDark
        ? Colors.white.withValues(alpha: 0.62)
        : AppColors.lightTextSecondary;

    return _QuranCalmCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      onTap: onTap,
      child: Row(
        children: [
          if (leadingNumber != null) ...[
            Container(
              width: 40,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.30 : 0.22),
                  width: 0.9,
                ),
              ),
              child: Text(
                leadingNumber!,
                style: AppTypography.font(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white.withValues(alpha: 0.92) : primary,
                ),
              ),
            ),
            const SizedBox(width: 11),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          color: isDark ? Colors.white : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                    if (titleBadge != null) ...[
                      const SizedBox(width: 7),
                      titleBadge!,
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 11.8,
                    height: 1.25,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (trailingMeta != null) ...[
            Text(
              trailingMeta!,
              style: AppTypography.font(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? primary.withValues(alpha: 0.90)
                    : primary.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(width: 3),
          ],
          Icon(
            Icons.chevron_left_rounded,
            size: 18,
            color: primary.withValues(alpha: isDark ? 0.68 : 0.60),
          ),
        ],
      ),
    );
  }
}

/// وسم هادئ وراقٍ للمكية والمدنية (بلا إيموجي وبلا صخب لوني).
class _RevelationMicroTag extends StatelessWidget {
  final bool isMeccan;
  final bool isDark;

  const _RevelationMicroTag({
    required this.isMeccan,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isMeccan
        ? (isDark ? const Color(0xFFF5B971) : const Color(0xFFB45309))
        : (isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.11 : 0.08),
        borderRadius: BorderRadius.circular(AppRadius.rPill),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.28 : 0.22),
          width: 0.75,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.85),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            isMeccan ? 'مكية' : 'مدنية',
            style: AppTypography.font(
              fontSize: 10.2,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// سطح زجاجي هادئ الإضاءة لقوائم الفهرس الطويلة (متناغم مع نظام محراب ومريح للعين).
class _QuranCalmCard extends StatelessWidget {
  final bool isDark;
  final EdgeInsetsGeometry padding;
  final VoidCallback onTap;
  final Widget child;

  const _QuranCalmCard({
    required this.isDark,
    required this.padding,
    required this.onTap,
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
    final border = primary.withValues(alpha: isDark ? 0.26 : 0.20);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 1.0),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// زر أيقونة زجاجي علوي مطابق لستايل شاشة الفعاليات.
class _QuranHeaderIconPill extends StatelessWidget {
  final String tooltip;
  final bool highlighted;
  final VoidCallback onTap;
  final Widget child;

  const _QuranHeaderIconPill({
    super.key,
    required this.tooltip,
    this.highlighted = false,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlighted
                  ? primary.withValues(alpha: isDark ? 0.26 : 0.16)
                  : MihrabGlass.cardFill(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: MihrabGlass.glowingBorder(context, highlighted: highlighted),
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
