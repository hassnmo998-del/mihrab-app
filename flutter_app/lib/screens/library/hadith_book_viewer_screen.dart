import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/library_book.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../services/hadith_service.dart';
import '../../services/library_service.dart';

/// عارض كتب الحديث بالتصميم المتصل الصافي (بلا كروت، وبلا تدرّج أو كرت تعريفي أو تكبير خط):
/// - يشمل: صحيح البخاري، صحيح مسلم، رياض الصالحين، الأربعون النووية، والأحاديث القدسية.
/// - تمرير متصل لا نهائي عبر الكتاب كله؛ اختيار باب/قسم ينقلك إليه مع بقاء باقي الكتاب
///   قابلاً للتمرير، ويتبدّل اسم القسم الظاهر بجانب زر الفرز تلقائياً كلما عبرت إلى قسم جديد.
/// - بين كل حديث وآخر فاصل أنيق يحمل رقم الحديث وزر النسخ فقط بلا أي زوائد أخرى،
///   ومع الإبقاء على «الفوائد التربوية» فقط حيث وُجدت (رياض الصالحين، الأربعون النووية، القدسية).
class HadithBookViewerScreen extends StatefulWidget {
  final LibraryBook book;

  const HadithBookViewerScreen({super.key, required this.book});

  @override
  State<HadithBookViewerScreen> createState() => _HadithBookViewerScreenState();
}

class _HadithJumpEntry {
  final String label;
  final int firstIndex;
  final int count;

  const _HadithJumpEntry({
    required this.label,
    required this.firstIndex,
    required this.count,
  });
}

class _HadithBookViewerScreenState extends State<HadithBookViewerScreen> {
  static const double _readingLine = 0.14;

  final LibraryService _libraryService = LibraryService();
  final ItemScrollController _itemScroll = ItemScrollController();
  final ItemPositionsListener _positions = ItemPositionsListener.create();
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ValueNotifier<String> _activeSection = ValueNotifier<String>('');

  late final String _bookKey;
  List<NawawiHadith> _allHadiths = const [];
  List<_HadithJumpEntry> _jumpEntries = const [];
  bool _isMultiChapter = false;
  bool _isLoading = false;
  bool _searchOpen = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _bookKey = _resolveHadithBookKey(widget.book);
    _positions.itemPositions.addListener(_onPositionsChanged);
    _searchCtrl.addListener(_onSearchChanged);
    _loadBook();
  }

  @override
  void dispose() {
    _positions.itemPositions.removeListener(_onPositionsChanged);
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _activeSection.dispose();
    super.dispose();
  }

  String _resolveHadithBookKey(LibraryBook b) {
    if (b.hadithBookKey != null && b.hadithBookKey!.isNotEmpty) {
      return b.hadithBookKey!;
    }
    switch (b.id) {
      case 'sahih_bukhari':
        return 'bukhari';
      case 'sahih_muslim':
        return 'muslim';
      case 'riyad_salihin':
        return 'riyad';
      case 'arbaeen_nawawi':
        return 'nawawi';
      case 'qudsi_hadiths':
        return 'qudsi';
      default:
        return 'bukhari';
    }
  }

  Future<void> _loadBook() async {
    if (!HadithService.isBookLoaded(_bookKey)) {
      setState(() => _isLoading = true);
      try {
        await HadithService.ensureBookLoaded(_bookKey);
      } finally {
        if (mounted) {
          _hydrateHadiths();
          setState(() => _isLoading = false);
        }
      }
    } else {
      _hydrateHadiths();
    }
  }

  void _hydrateHadiths() {
    final list = HadithService.getHadithsByBook(_bookKey);
    _allHadiths = list;

    final distinctChapters = <String>[];
    final chapterFirstIdx = <String, int>{};
    final chapterCounts = <String, int>{};

    for (var i = 0; i < list.length; i++) {
      final ch = list[i].chapter.trim();
      if (!chapterFirstIdx.containsKey(ch)) {
        distinctChapters.add(ch);
        chapterFirstIdx[ch] = i;
      }
      chapterCounts[ch] = (chapterCounts[ch] ?? 0) + 1;
    }

    _isMultiChapter = distinctChapters.length > 1;
    if (_isMultiChapter) {
      _jumpEntries = [
        for (final ch in distinctChapters)
          _HadithJumpEntry(
            label: ch,
            firstIndex: chapterFirstIdx[ch]!,
            count: chapterCounts[ch] ?? 0,
          ),
      ];
    } else {
      // للكتب ذات القسم الواحد مثل الأربعين النووية: الفرز والتنقّل بحسب عنوان كل حديث
      _jumpEntries = [
        for (var i = 0; i < list.length; i++)
          _HadithJumpEntry(
            label: '${list[i].number}. ${list[i].title}',
            firstIndex: i,
            count: 1,
          ),
      ];
    }

    if (_jumpEntries.isNotEmpty) {
      _activeSection.value = _jumpEntries.first.label;
    }
  }

  String _sectionLabelOf(NawawiHadith h) {
    if (_isMultiChapter) return h.chapter.trim();
    return '${h.number}. ${h.title}';
  }

  void _onPositionsChanged() {
    if (_searchQuery.isNotEmpty || _allHadiths.isEmpty) return;
    final positions = _positions.itemPositions.value;
    if (positions.isEmpty) return;

    ItemPosition? top;
    for (final p in positions) {
      if (p.itemTrailingEdge <= _readingLine) continue;
      if (top == null || p.index < top.index) top = p;
    }
    top ??= positions.reduce((a, b) => a.index < b.index ? a : b);

    final idx = top.index.clamp(0, _allHadiths.length - 1);
    final nextLabel = _sectionLabelOf(_allHadiths[idx]);
    if (nextLabel != _activeSection.value) {
      _activeSection.value = nextLabel;
    }
  }

  void _onSearchChanged() {
    final next = _fold(_searchCtrl.text.trim());
    if (next != _searchQuery) {
      setState(() => _searchQuery = next);
    }
  }

  static String _fold(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ً-ْٰـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');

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

  void _jumpToEntry(_HadithJumpEntry entry) {
    _activeSection.value = entry.label;
    if (_searchQuery.isNotEmpty || _searchOpen) {
      _searchCtrl.clear();
      setState(() {
        _searchQuery = '';
        _searchOpen = false;
      });
      _searchFocus.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _itemScroll.isAttached) {
          _itemScroll.jumpTo(index: entry.firstIndex);
        }
      });
      return;
    }
    if (_itemScroll.isAttached) {
      _itemScroll.jumpTo(index: entry.firstIndex);
    }
  }

  void _copyHadith(NawawiHadith h) {
    HapticFeedback.lightImpact();
    final buf = StringBuffer()
      ..writeln('${widget.book.shortTitle} — حديث ${h.number}')
      ..writeln(h.matn.trim());
    if (h.fawaid.trim().isNotEmpty) {
      buf.writeln('\nفوائد تربوية: ${h.fawaid.trim()}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString().trim()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم نسخ الحديث رقم ${h.number}',
          style: AppTypography.font(fontSize: 13, color: Colors.white),
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showSectionsSheet(BuildContext context, bool isDark) async {
    if (_jumpEntries.isEmpty) return;
    final primary = Theme.of(context).colorScheme.primary;
    final currentLabel = _activeSection.value;

    final chosen = await showModalBottomSheet<_HadithJumpEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.74,
            ),
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(sheetCtx),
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
                      Expanded(
                        child: Text(
                          _isMultiChapter ? 'أبواب وفصول الكتاب' : 'فهرس الأحاديث',
                          style: AppTypography.font(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${_jumpEntries.length}',
                          style: AppTypography.font(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: primary.withValues(alpha: 0.15)),
                Flexible(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    itemCount: _jumpEntries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                    itemBuilder: (ctx, i) {
                      final entry = _jumpEntries[i];
                      final isSelected = entry.label == currentLabel;
                      return Material(
                        color: isSelected
                            ? primary.withValues(alpha: isDark ? 0.22 : 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          key: ValueKey('hadithSectionOption_$i'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.pop(sheetCtx, entry),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.label,
                                    style: AppTypography.font(
                                      fontSize: 13.8,
                                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                      color: isSelected
                                          ? primary
                                          : (isDark ? Colors.white : AppColors.lightTextPrimary),
                                    ),
                                  ),
                                ),
                                if (_isMultiChapter) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '${entry.count}',
                                    style: AppTypography.font(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? primary
                                          : (isDark ? Colors.white54 : Colors.black45),
                                    ),
                                  ),
                                ],
                                if (isSelected) ...[
                                  const SizedBox(width: 6),
                                  Icon(Icons.check_rounded, size: 17, color: primary),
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
      _jumpToEntry(chosen);
    }
  }

  List<NawawiHadith> _searchResults() {
    final q = _searchQuery;
    if (q.isEmpty) return _allHadiths;
    return _allHadiths.where((h) {
      if (h.number.toString() == q) return true;
      return _fold(h.matn).contains(q) ||
          _fold(h.title).contains(q) ||
          _fold(h.chapter).contains(q) ||
          (h.fawaid.isNotEmpty && _fold(h.fawaid).contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final authorShort = widget.book.author.split('(').first.trim();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.book.shortTitle,
              style: AppTypography.font(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (authorShort.isNotEmpty)
              Text(
                authorShort,
                style: AppTypography.font(
                  fontSize: 11,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        actions: [
          AnimatedBuilder(
            animation: _libraryService,
            builder: (context, _) {
              final isFav = _libraryService.isFavorite(widget.book.id);
              return IconButton(
                key: const ValueKey('hadithFavoriteButton'),
                icon: Icon(
                  isFav ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isFav ? AppColors.goldBright : null,
                ),
                tooltip: isFav ? 'في المفضلة' : 'إضافة للمفضلة',
                onPressed: () => _libraryService.toggleFavorite(widget.book.id),
              );
            },
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _dismissSearchIfEmpty,
        child: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // شريط التحكم العلوي المدمج (بلا كرت تعريفي، بلا تدرّج، بلا تكبير خط):
                  // زر الفرز وبجانبه اسم القسم الحالي يتبدّل حياً مع التمرير + أيقونة البحث
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: const ValueKey('hadithChapterFilterButton'),
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: _jumpEntries.isEmpty
                                      ? null
                                      : () => _showSectionsSheet(context, isDark),
                                  child: Container(
                                    height: 40,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    decoration: BoxDecoration(
                                      color: MihrabGlass.cardFill(context),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: primary.withValues(alpha: isDark ? 0.42 : 0.30),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.tune_rounded, size: 17, color: primary),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: ValueListenableBuilder<String>(
                                            valueListenable: _activeSection,
                                            builder: (context, label, _) => Text(
                                              label.isEmpty ? widget.book.shortTitle : label,
                                              key: const ValueKey('hadithActiveSectionLabel'),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.font(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: isDark
                                                    ? Colors.white.withValues(alpha: 0.94)
                                                    : AppColors.lightTextPrimary,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 18,
                                          color: primary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: 'بحث في الأحاديث',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: const ValueKey('hadithSearchToggle'),
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: _toggleSearch,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: 40,
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: (_searchOpen || _searchQuery.isNotEmpty)
                                          ? primary
                                          : MihrabGlass.cardFill(context),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: (_searchOpen || _searchQuery.isNotEmpty)
                                            ? primary
                                            : primary.withValues(alpha: isDark ? 0.42 : 0.30),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: (_searchOpen || _searchQuery.isNotEmpty)
                                          ? Colors.white
                                          : primary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: _searchOpen
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: _buildSearchField(isDark, primary),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),

                  // جسم القراءة المتصل بلا كروت وبلا حد تحميل (تمرير لا نهائي)
                  Expanded(child: _buildReaderBody(isDark, primary)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(bool isDark, Color primary) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: primary.withValues(alpha: isDark ? 0.45 : 0.32)),
    );
    return TextField(
      key: const ValueKey('hadithSearchField'),
      controller: _searchCtrl,
      focusNode: _searchFocus,
      textInputAction: TextInputAction.search,
      style: AppTypography.font(
        fontSize: 13.5,
        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      ),
      decoration: InputDecoration(
        hintText: 'ابحث برقم الحديث أو نصه...',
        hintStyle: AppTypography.font(
          fontSize: 12.8,
          color: isDark ? Colors.white54 : Colors.black45,
        ),
        prefixIcon: Icon(Icons.search_rounded, size: 19, color: primary),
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildReaderBody(bool isDark, Color primary) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: primary),
            const SizedBox(height: 14),
            Text(
              'جاري فتح ${widget.book.shortTitle}...',
              style: AppTypography.font(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      );
    }

    if (_searchQuery.isNotEmpty) {
      final matches = _searchResults();
      if (matches.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Text(
              'لا توجد أحاديث مطابقة للبحث',
              style: AppTypography.font(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
            child: Text(
              '${matches.length} نتيجة',
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
              itemCount: matches.length,
              itemBuilder: (context, idx) {
                final h = matches[idx];
                return _ContinuousHadithBlock(
                  hadith: h,
                  isDark: isDark,
                  primary: primary,
                  chapterHeading: null,
                  isLast: idx == matches.length - 1,
                  onCopy: () => _copyHadith(h),
                );
              },
            ),
          ),
        ],
      );
    }

    if (_allHadiths.isEmpty) {
      return Center(
        child: Text(
          'لا تتوفر أحاديث حالياً',
          style: AppTypography.font(
            fontSize: 14,
            color: isDark ? Colors.white54 : Colors.black54,
          ),
        ),
      );
    }

    return ScrollablePositionedList.builder(
      itemScrollController: _itemScroll,
      itemPositionsListener: _positions,
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 36),
      itemCount: _allHadiths.length,
      itemBuilder: (context, idx) {
        final h = _allHadiths[idx];
        final showChapter = _isMultiChapter &&
            (idx == 0 || _allHadiths[idx - 1].chapter != h.chapter);
        return _ContinuousHadithBlock(
          hadith: h,
          isDark: isDark,
          primary: primary,
          chapterHeading: showChapter ? h.chapter.trim() : null,
          showClosingBeforeChapter: showChapter && idx > 0,
          isLast: idx == _allHadiths.length - 1,
          onCopy: () => _copyHadith(h),
        );
      },
    );
  }
}

/// حديث واحد مفرود على الشاشة مباشرة (بلا كرت) بين فاصلين أنيقين؛
/// يحمل الفاصل العلوي رقم الحديث وزر النسخ فقط، وتظهر «الفوائد التربوية» فقط إن وُجدت.
class _ContinuousHadithBlock extends StatelessWidget {
  final NawawiHadith hadith;
  final bool isDark;
  final Color primary;
  final String? chapterHeading;
  final bool showClosingBeforeChapter;
  final bool isLast;
  final VoidCallback onCopy;

  const _ContinuousHadithBlock({
    required this.hadith,
    required this.isDark,
    required this.primary,
    required this.chapterHeading,
    this.showClosingBeforeChapter = false,
    required this.isLast,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDark
        ? Colors.white.withValues(alpha: 0.94)
        : AppColors.lightTextPrimary;
    final fawaid = hadith.fawaid.trim();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
        if (showClosingBeforeChapter)
          _HadithClosingDivider(isDark: isDark, primary: primary),
        if (chapterHeading != null && chapterHeading!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 6),
            child: Text(
              chapterHeading!,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: AppTypography.font(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                height: 1.5,
                color: primary,
              ),
            ),
          ),

        // الفاصل العلوي الأنيق: رقم الحديث + زر النسخ فقط
        _HadithOrnamentDivider(
          key: ValueKey('hadithDividerTop_${hadith.number}'),
          number: hadith.number,
          isDark: isDark,
          primary: primary,
          onCopy: onCopy,
        ),

        // متن الحديث كاملاً على عرض الشاشة (يتبع خط الثيم المختار)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            hadith.matn.trim(),
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: AppTypography.font(
              fontSize: 18,
              height: 1.95,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ),

        // الفوائد التربوية فقط حيث وُجدت (رياض الصالحين، الأربعون النووية، القدسية)
        if (fawaid.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 2, bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.085 : 0.05),
              borderRadius: BorderRadius.circular(12),
              border: BorderDirectional(
                start: BorderSide(
                  color: primary.withValues(alpha: isDark ? 0.65 : 0.55),
                  width: 3,
                ),
              ),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'فوائد تربوية: ',
                    style: AppTypography.font(
                      fontSize: 13.5,
                      height: 1.7,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                  TextSpan(
                    text: fawaid,
                    style: AppTypography.font(
                      fontSize: 13.5,
                      height: 1.75,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.84)
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.justify,
              textDirection: TextDirection.rtl,
            ),
          ),

        // الفاصل الختامي بعد آخر حديث حتى يكون لكل حديث فاصل فوقه وتحته
        if (isLast)
          _HadithClosingDivider(
            key: const ValueKey('hadithDividerBottomLast'),
            isDark: isDark,
            primary: primary,
          ),
          ],
        ),
      ),
    );
  }
}

/// فاصل زخرفي ناعم فوق كل حديث يحمل رقم الحديث وزر النسخ فقط.
class _HadithOrnamentDivider extends StatelessWidget {
  final int number;
  final bool isDark;
  final Color primary;
  final VoidCallback onCopy;

  const _HadithOrnamentDivider({
    super.key,
    required this.number,
    required this.isDark,
    required this.primary,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = primary.withValues(alpha: isDark ? 0.34 : 0.24);
    final fadeColor = primary.withValues(alpha: 0.0);

    Widget rule({required bool fadeStart, required bool fadeEnd}) => Container(
          height: 1.1,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: [
                fadeStart ? fadeColor : lineColor,
                lineColor,
                fadeEnd ? fadeColor : lineColor,
              ],
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Row(
        children: [
          SizedBox(width: 18, child: rule(fadeStart: true, fadeEnd: false)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.38 : 0.26),
                width: 0.9,
              ),
            ),
            child: Text(
              'حديث $number',
              style: AppTypography.font(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: isDark ? Colors.white.withValues(alpha: 0.92) : primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: rule(fadeStart: false, fadeEnd: false)),
          const SizedBox(width: 8),
          Tooltip(
            message: 'نسخ الحديث',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('hadithCopy_$number'),
                onTap: onCopy,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.12 : 0.07),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.32 : 0.22),
                      width: 0.85,
                    ),
                  ),
                  child: Icon(
                    Icons.copy_rounded,
                    size: 15,
                    color: isDark ? Colors.white.withValues(alpha: 0.86) : primary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 18, child: rule(fadeStart: false, fadeEnd: true)),
        ],
      ),
    );
  }
}

class _HadithClosingDivider extends StatelessWidget {
  final bool isDark;
  final Color primary;

  const _HadithClosingDivider({
    super.key,
    required this.isDark,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = primary.withValues(alpha: isDark ? 0.30 : 0.22);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: [primary.withValues(alpha: 0), lineColor],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Transform.rotate(
              angle: 0.785398,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.65 : 0.50),
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: [lineColor, primary.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
