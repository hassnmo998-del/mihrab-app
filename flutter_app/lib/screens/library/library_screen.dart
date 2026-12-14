import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/library_book.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../services/library_service.dart';
import 'library_navigation.dart';
import 'widgets/library_grid_card.dart';
import 'widgets/realistic_book_cover.dart';

/// شاشة المكتبة الشاملة.
///
/// - تدرّج علوي مدمج يحمل العنوان فقط مع أيقونة البحث القابل للفتح وأيقونة الفرز.
/// - بلا تصفية: رفوف، رف لكل تصنيف يعرض كل كتبه صفاً تحت صف.
/// - مع بحث أو تصنيف مختار: شبكة بكل النتائج.
///
/// الرفوف والشبكة تُبنيان عند الظهور فقط، والتصنيفات تأتي من الفهرس نفسه،
/// فكتاب أو تصنيف جديد يُضاف في Supabase يظهر هنا بلا تعديل في التطبيق.
class LibraryScreen extends StatefulWidget {
  final bool isDark;

  /// مسافة سفلية لحساب الشريط السفلي العائم على الهاتف.
  final double bottomPadding;

  const LibraryScreen({
    super.key,
    this.isDark = false,
    this.bottomPadding = 28,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  static const String _all = 'all';
  static const String _favorites = 'fav';
  static const String _onDevice = 'downloaded';

  /// أقصى عرض للمحتوى؛ ما زاد من الشاشة هوامش.
  static const double _maxContentWidth = 1240;

  final LibraryService _libraryService = LibraryService();
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  String _selected = _all;
  String _searchQuery = '';
  bool _searchOpen = false;

  /// نص البحث المطبَّع لكل كتاب، يُحسب عند أول بحث ويُعاد حسابه إن تغيّر الفهرس.
  List<LibraryBook>? _indexedBooks;
  final Map<String, String> _searchText = {};

  List<LibraryBook>? _groupedCatalog;
  Map<String, List<LibraryBook>> _grouped = {};

  @override
  void initState() {
    super.initState();
    _libraryService.init().then((_) => _libraryService.refreshIfStale());
    _searchCtrl.addListener(() {
      final query = _fold(_searchCtrl.text.trim());
      if (query != _searchQuery) setState(() => _searchQuery = query);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      if (_searchOpen && _searchCtrl.text.trim().isEmpty) {
        _searchOpen = false;
        _searchFocus.unfocus();
      } else {
        _searchOpen = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _searchOpen) _searchFocus.requestFocus();
        });
      }
    });
  }

  void _dismissSearchIfEmpty() {
    if (_searchOpen && _searchCtrl.text.trim().isEmpty) {
      setState(() => _searchOpen = false);
      _searchFocus.unfocus();
    } else {
      _searchFocus.unfocus();
    }
  }

  /// يطابق بلا تشكيل وبتوحيد صور الألف والياء والتاء المربوطة.
  static String _fold(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ً-ْٰـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');

  bool _matchesSearch(LibraryBook book, List<LibraryBook> catalog) {
    if (!identical(_indexedBooks, catalog)) {
      _indexedBooks = catalog;
      _searchText.clear();
    }
    final text = _searchText[book.id] ??= _fold(
      '${book.title} ${book.shortTitle} ${book.author} ${book.categoryName} ${book.description}',
    );
    return text.contains(_searchQuery);
  }

  List<LibraryBook> _filter(List<LibraryBook> catalog) {
    return catalog.where((book) {
      if (_selected == _favorites) {
        if (!_libraryService.isFavorite(book.id)) return false;
      } else if (_selected == _onDevice) {
        if (!_libraryService.isDownloaded(book.id)) return false;
      } else if (_selected != _all && book.category != _selected) {
        return false;
      }
      return _searchQuery.isEmpty || _matchesSearch(book, catalog);
    }).toList();
  }

  LibraryBook? _mostRecentlyRead(List<LibraryBook> books) {
    LibraryBook? candidate;
    DateTime? candidateDate;
    for (final b in books) {
      final date = _libraryService.getLastReadDate(b.id);
      if (date == null || _libraryService.getLastReadPage(b.id) <= 1) continue;
      if (candidateDate == null || date.isAfter(candidateDate)) {
        candidate = b;
        candidateDate = date;
      }
    }
    return candidate;
  }

  void _select(String key) {
    if (_selected != key) setState(() => _selected = key);
  }

  String _selectedLabel(List<LibraryCategory> categories) {
    if (_selected == _all) return 'الكل';
    if (_selected == _favorites) return 'المفضلة';
    if (_selected == _onDevice) return 'على جهازي';
    for (final c in categories) {
      if (c.id == _selected) return c.name;
    }
    return 'الكل';
  }

  Future<void> _showFilterSheet(
    BuildContext context,
    bool isDark,
    List<LibraryBook> catalog,
    List<LibraryCategory> categories,
  ) async {
    final primary = Theme.of(context).colorScheme.primary;
    final favCount = catalog.where((b) => _libraryService.isFavorite(b.id)).length;
    final downloadedCount = catalog.where((b) => _libraryService.isDownloaded(b.id)).length;

    final options = <({String key, String label, int count, IconData? icon})>[
      (key: _all, label: 'جميع الكتب', count: catalog.length, icon: Icons.local_library_rounded),
      (key: _favorites, label: 'المفضلة', count: favCount, icon: Icons.star_rounded),
      (key: _onDevice, label: 'على جهازي', count: downloadedCount, icon: Icons.download_done_rounded),
      for (final c in categories)
        (key: c.id, label: c.name, count: c.count, icon: null),
    ];

    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.72,
            ),
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(sheetCtx, highlighted: false),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: MihrabGlass.glowingBorder(sheetCtx),
                width: 1.2,
              ),
              boxShadow: MihrabGlass.glowShadows(sheetCtx, floating: true),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: Row(
                    children: [
                      Text(
                        'فرز الكتب',
                        style: AppTypography.font(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : AppColors.lightTextPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (_selected != _all)
                        TextButton(
                          onPressed: () => Navigator.pop(sheetCtx, _all),
                          child: Text(
                            'عرض الكل',
                            style: AppTypography.font(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Divider(height: 1, color: primary.withValues(alpha: 0.14)),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    itemCount: options.length,
                    separatorBuilder: (_, idx) => idx == 2
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                            child: Divider(height: 1, color: primary.withValues(alpha: 0.16)),
                          )
                        : const SizedBox(height: 4),
                    itemBuilder: (ctx, i) {
                      final opt = options[i];
                      final isSelected = _selected == opt.key;
                      return Material(
                        color: isSelected
                            ? primary.withValues(alpha: isDark ? 0.22 : 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: ValueKey('libraryFilterOption_${opt.key}'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.pop(sheetCtx, opt.key),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            child: Row(
                              children: [
                                if (opt.icon != null) ...[
                                  Icon(
                                    opt.icon,
                                    size: 18,
                                    color: isSelected
                                        ? primary
                                        : (isDark ? Colors.white60 : Colors.black54),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Text(
                                    opt.label,
                                    style: AppTypography.font(
                                      fontSize: 14,
                                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                      color: isSelected
                                          ? primary
                                          : (isDark ? Colors.white : AppColors.lightTextPrimary),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(alpha: isSelected ? 0.18 : 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${opt.count}',
                                    style: AppTypography.font(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? primary
                                          : (isDark ? Colors.white70 : Colors.black54),
                                    ),
                                  ),
                                ),
                                if (isSelected) ...[
                                  const SizedBox(width: 8),
                                  Icon(Icons.check_rounded, size: 18, color: primary),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null && mounted) {
      _select(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return AnimatedBuilder(
      animation: _libraryService,
      builder: (context, _) {
        final catalog = _libraryService.books;
        final categories = _libraryService.categories;
        // تصنيف اختفى من الفهرس بعد مزامنة: نعود إلى الرفوف
        if (_selected != _all &&
            _selected != _favorites &&
            _selected != _onDevice &&
            !categories.any((c) => c.id == _selected)) {
          _selected = _all;
        }
        final showShelves = _selected == _all && _searchQuery.isEmpty;
        final results = showShelves ? const <LibraryBook>[] : _filter(catalog);
        final recent = _mostRecentlyRead(catalog);
        final isFiltered = _selected != _all;

        // فهرس كثيف: تكبير خط النظام يُحترم إلى حدّ لا يكسر الرفوف
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: LibraryShelfMetrics.maxTextScale,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _dismissSearchIfEmpty,
            child: RefreshIndicator(
              onRefresh: _libraryService.syncWithSupabase,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final side = ((constraints.maxWidth - _maxContentWidth) / 2).clamp(12.0, double.infinity);
                  final contentWidth = constraints.maxWidth - side * 2;
                  final metrics = LibraryShelfMetrics.forWidth(contentWidth, MediaQuery.textScalerOf(context));
                  final padding = EdgeInsets.symmetric(horizontal: side);

                  return CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // التدرّج العلوي المدمج بعرض الشاشة: العنوان فقط + زر الفرز + زر البحث القابل للفتح
                      SliverToBoxAdapter(
                        child: Container(
                          key: const ValueKey('libraryHeaderGradient'),
                          decoration: MihrabGlass.pageTopGradient(context),
                          padding: EdgeInsets.fromLTRB(side, 14, side, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'المكتبة الشاملة',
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
                                        if (_libraryService.isLoadingRemote) ...[
                                          const SizedBox(width: 10),
                                          SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: primary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _LibraryHeaderIconPill(
                                    key: const ValueKey('libraryFilterButton'),
                                    tooltip: 'فرز الكتب',
                                    active: isFiltered,
                                    onTap: () => _showFilterSheet(context, isDark, catalog, categories),
                                    child: Icon(
                                      Icons.tune_rounded,
                                      size: 20,
                                      color: isFiltered ? Colors.white : primary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _LibraryHeaderIconPill(
                                    key: const ValueKey('librarySearchToggle'),
                                    tooltip: 'بحث في الكتب',
                                    active: _searchOpen || _searchQuery.isNotEmpty,
                                    onTap: _toggleSearch,
                                    child: Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: (_searchOpen || _searchQuery.isNotEmpty)
                                          ? Colors.white
                                          : primary,
                                    ),
                                  ),
                                ],
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: _searchOpen
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: _buildSearchField(isDark),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      ),

                      SliverPadding(
                        padding: padding,
                        sliver: SliverList.list(
                          children: [
                            if (isFiltered) ...[
                              _buildActiveFilterStrip(isDark, categories, results.length),
                              const SizedBox(height: 8),
                            ] else if (_searchQuery.isNotEmpty) ...[
                              _buildResultsHeader(isDark, results.length),
                              const SizedBox(height: 4),
                            ],
                            if (recent != null && showShelves) ...[
                              _ResumeCard(book: recent, isDark: isDark),
                              const SizedBox(height: 10),
                            ],
                            if (!showShelves && results.isEmpty) _buildEmptyState(isDark),
                          ],
                        ),
                      ),

                      if (showShelves)
                        SliverPadding(
                          padding: padding,
                          sliver: _buildShelves(categories, catalog, metrics, isDark),
                        )
                      else if (results.isNotEmpty)
                        SliverPadding(
                          padding: padding,
                          sliver: _buildResultsGrid(results, metrics, isDark),
                        ),
                      SliverToBoxAdapter(child: SizedBox(height: widget.bottomPadding)),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchField(bool isDark) {
    final primary = Theme.of(context).colorScheme.primary;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: MihrabGlass.glowingBorder(context), width: 1.15),
    );
    return TextField(
      key: const ValueKey('librarySearchField'),
      controller: _searchCtrl,
      focusNode: _searchFocus,
      textInputAction: TextInputAction.search,
      style: AppTypography.font(
        fontSize: 13.5,
        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      ),
      decoration: InputDecoration(
        hintText: 'ابحث عن كتاب أو مؤلف...',
        hintStyle: AppTypography.font(fontSize: 12.8, color: isDark ? Colors.white54 : Colors.black45),
        prefixIcon: Icon(Icons.search_rounded, size: 20, color: primary),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: 'مسح البحث',
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() {});
                },
              ),
        filled: true,
        fillColor: MihrabGlass.cardFill(context),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildActiveFilterStrip(bool isDark, List<LibraryCategory> categories, int count) {
    final primary = Theme.of(context).colorScheme.primary;
    final label = _selectedLabel(categories);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: MihrabGlass.cardFill(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.45 : 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      '$label • $count',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    key: const ValueKey('libraryClearFilterButton'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _select(_all),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: isDark ? Colors.white70 : primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsHeader(bool isDark, int count) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Text(
        '$count نتيجة',
        style: AppTypography.font(
          fontSize: 12.2,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white60 : Colors.black54,
        ),
      ),
    );
  }

  /// كتب كل تصنيف بترتيب الفهرس، تُحسب مرة لكل فهرس.
  Map<String, List<LibraryBook>> _booksByCategory(List<LibraryBook> catalog) {
    if (!identical(_groupedCatalog, catalog)) {
      _groupedCatalog = catalog;
      _grouped = {};
      for (final b in catalog) {
        (_grouped[b.category] ??= []).add(b);
      }
    }
    return _grouped;
  }

  /// الرفوف كلها قائمة واحدة: لكل تصنيف عنوانه ثم صفوف كتبه كاملةً، صف تحت صف.
  /// كل عنوان وكل صف عنصر مستقل يُبنى عند ظهوره، فتصنيف من مئات الكتب لا يثقل.
  Widget _buildShelves(
    List<LibraryCategory> categories,
    List<LibraryBook> catalog,
    LibraryShelfMetrics metrics,
    bool isDark,
  ) {
    final grouped = _booksByCategory(catalog);
    // (التصنيف، رقم الصف) — الصف -1 هو العنوان
    final items = <(LibraryCategory, int)>[
      for (final category in categories) ...[
        (category, -1),
        for (var row = 0; row < (category.count / metrics.columns).ceil(); row++) (category, row),
      ],
    ];

    return SliverList.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final (category, row) = items[i];
        if (row < 0) {
          return Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 2),
            child: _ShelfHeader(title: category.name, count: category.count, isDark: isDark),
          );
        }
        final books = grouped[category.id] ?? const <LibraryBook>[];
        final first = row * metrics.columns;
        return Row(
          children: [
            for (var col = 0; col < metrics.columns; col++)
              Expanded(
                child: LibraryGridCard(
                  key: ValueKey(first + col < books.length ? books[first + col].id : 'empty-${category.id}-$col'),
                  book: first + col < books.length ? books[first + col] : null,
                  isDark: isDark,
                  metrics: metrics,
                  isRowStart: col == 0,
                  isRowEnd: col == metrics.columns - 1,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildResultsGrid(List<LibraryBook> results, LibraryShelfMetrics metrics, bool isDark) {
    // خانات فارغة تكمل الصف الأخير ليمتد الرف إلى آخره
    final slots = (results.length / metrics.columns).ceil() * metrics.columns;
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: metrics.columns,
        mainAxisExtent: metrics.extent,
        mainAxisSpacing: 4,
      ),
      itemCount: slots,
      itemBuilder: (context, i) => LibraryGridCard(
        key: ValueKey(i < results.length ? results[i].id : 'empty-$i'),
        book: i < results.length ? results[i] : null,
        isDark: isDark,
        metrics: metrics,
        isRowStart: i % metrics.columns == 0,
        isRowEnd: i % metrics.columns == metrics.columns - 1,
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    final (icon, title, hint) = switch (_selected) {
      _favorites when _searchQuery.isEmpty => (
          Icons.star_border_rounded,
          'لا كتب في المفضلة بعد',
          'اضغط النجمة على غلاف أي كتاب ليظهر هنا',
        ),
      _ => (
          Icons.search_off_rounded,
          'لا توجد كتب مطابقة',
          'جرّب كلمة أخرى أو تصنيفاً آخر',
        ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
      child: Column(
        children: [
          Icon(icon, size: 46, color: isDark ? Colors.white24 : Colors.black26),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.font(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: AppTypography.font(fontSize: 12, color: isDark ? Colors.white38 : Colors.black38),
          ),
        ],
      ),
    );
  }
}

/// زر أيقونة زجاجي مربع الزوايا لشريط المكتبة العلوي (الفرز والبحث).
class _LibraryHeaderIconPill extends StatelessWidget {
  final String tooltip;
  final bool active;
  final VoidCallback onTap;
  final Widget child;

  const _LibraryHeaderIconPill({
    super.key,
    required this.tooltip,
    required this.active,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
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
              color: active ? primary : MihrabGlass.cardFill(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active ? primary : MihrabGlass.glowingBorder(context),
                width: 1.2,
              ),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.30),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// "تابع القراءة": آخر كتاب قُرئ بروح الكروت الزجاجية الموحّدة.
class _ResumeCard extends StatelessWidget {
  final LibraryBook book;
  final bool isDark;

  const _ResumeCard({required this.book, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final library = LibraryService();
    final lastPage = library.getLastReadPage(book.id);
    final progress = library.getProgress(book.id, book.totalPages);
    final primary = Theme.of(context).colorScheme.primary;

    return MihrabGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(12),
      onTap: () => openLibraryBook(context, book),
      child: Row(
        children: [
          RealisticBookCover(
            book: book,
            width: 48,
            height: 48 / RealisticBookCover.aspectRatio,
            showRibbon: false,
            elevation: 3,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تابع القراءة',
                  style: AppTypography.font(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  book.shortTitle,
                  style: AppTypography.font(
                    fontSize: 14.5,
                    height: 1.35,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: isDark ? Colors.white12 : Colors.black12,
                    valueColor: AlwaysStoppedAnimation<Color>(primary),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'صفحة $lastPage من ${book.totalPages} • ${(progress * 100).round()}%',
                  style: AppTypography.font(
                    fontSize: 10.5,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// عنوان رف: اسم التصنيف وعدد كتبه بلمسة ثيم محراب الموحّدة.
class _ShelfHeader extends StatelessWidget {
  final String title;
  final int count;
  final bool isDark;

  const _ShelfHeader({
    required this.title,
    required this.count,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    return Row(
      children: [
        Container(
          width: 4,
          height: 19,
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.circular(3),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.45),
                blurRadius: 6,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        // العنوان يأخذ ما يحتاجه حتى حدود المتاح، والعدّاد ملاصق له
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  style: AppTypography.font(
                    fontSize: 16,
                    height: 1.35,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.35 : 0.24),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '$count',
                  style: AppTypography.font(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white.withValues(alpha: 0.90) : primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
