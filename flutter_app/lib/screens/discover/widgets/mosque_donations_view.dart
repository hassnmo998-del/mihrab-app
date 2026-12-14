import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../../presentation/widgets/unified_badge.dart';
import '../../../services/data_service.dart';
import '../../../services/sync/discover_search.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// هيدر صفحة التبرع الإلكتروني (العنوان + الوصف + أيقونة وحقل البحث القابل للطي):
/// قابل للاستخدام فوق القبة المسطحة الثابتة في [DiscoverScreen] أو داخل [MosqueDonationsView] المستقل.
class MosqueDonationsHeader extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isOpen;
  final String query;
  final bool searching;
  final bool searchFailed;
  final VoidCallback onToggleSearch;
  final VoidCallback onClearSearch;
  final VoidCallback onCollapseSearch;

  const MosqueDonationsHeader({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isOpen,
    required this.query,
    required this.searching,
    required this.searchFailed,
    required this.onToggleSearch,
    required this.onClearSearch,
    required this.onCollapseSearch,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;
    final showSearchBox = isOpen || query.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            TapRegion(
              groupId: 'donationSearchGroup',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const ValueKey('donationSearchToggle'),
                  onTap: onToggleSearch,
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: showSearchBox
                          ? primaryColor.withValues(alpha: isDark ? 0.26 : 0.16)
                          : MihrabGlass.cardFill(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: MihrabGlass.glowingBorder(
                          context,
                          highlighted: showSearchBox,
                        ),
                        width: 1.25,
                      ),
                    ),
                    child: Icon(Icons.search_rounded, size: 20, color: primaryColor),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'التبرع الإلكتروني ودعم بيوت الله',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.font(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'يمكنكم التبرع بسهولة عبر مسح باركود (شام كاش) أو نسخ أرقام الحسابات المعتمدة مباشرة لكل مسجد.',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.font(
            fontSize: 12.5,
            height: 1.45,
            color: isDark ? Colors.white.withValues(alpha: 0.78) : AppColors.lightTextSecondary,
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: showSearchBox
              ? TapRegion(
                  groupId: 'donationSearchGroup',
                  onTapOutside: (_) => onCollapseSearch(),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const ValueKey('donationSearchField'),
                          controller: controller,
                          focusNode: focusNode,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'ابحث باسم المسجد أو المدينة للتبرع...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: primaryColor,
                            ),
                            suffixIcon: query.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded, size: 18),
                                    tooltip: 'مسح البحث',
                                    onPressed: onClearSearch,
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
                                width: 1.2,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                color: MihrabGlass.glowingBorder(context),
                                width: 1.2,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: primaryColor, width: 1.6),
                            ),
                          ),
                        ),
                        if (searching)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: LinearProgressIndicator(minHeight: 2),
                          )
                        else if (searchFailed)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'تعذّر البحث في السحابة الآن؛ تُعرض النتائج المتاحة على جهازك.',
                              style: TextStyle(fontSize: 11.5, color: Colors.orange.shade800),
                            ),
                          ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// شاشة التبرع الإلكتروني للمساجد:
/// - تدرّج علوي مدمج في ظهر الشاشة مباشرة (بلا كرت تعريفي ضخم)
/// - العنوان والوصف وأيقونة البحث التي تفتح شريط البحث عند النقر وتطويه عند النقر خارجه وهو فارغ
/// - عند تضمينها تحت القبة الثابتة في [DiscoverScreen] يُمرَّر [showHeader] = false و[externalSearchQuery].
class MosqueDonationsView extends StatefulWidget {
  final bool isDark;

  /// شريط القبة المسطحة اختياري عند العرض المستقل.
  final Widget? domeTabs;

  /// مسافة سفلية إضافية على الهاتف كي لا يغطّي الشريط السفلي العائم آخر كرت.
  final double bottomPadding;

  /// إظهار الهيدر العلوي داخل هذه الويدجت (يُعطَّل عند وضعه فوق القبة الثابتة في شاشة الفعاليات).
  final bool showHeader;

  /// نص بحث خارجي يُستخدم عند تعطيل [showHeader].
  final String? externalSearchQuery;

  const MosqueDonationsView({
    super.key,
    this.isDark = false,
    this.domeTabs,
    this.bottomPadding = 24,
    this.showHeader = true,
    this.externalSearchQuery,
  });

  @override
  State<MosqueDonationsView> createState() => _MosqueDonationsViewState();
}

class _MosqueDonationsViewState extends State<MosqueDonationsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  String _searchQuery = '';

  Timer? _searchDebounce;
  bool _searching = false;
  bool _searchFailed = false;
  late final DataService _data;

  @override
  void initState() {
    super.initState();
    _data = Provider.of<DataService>(context, listen: false);
    _searchCtrl.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    scheduleMicrotask(_data.clearDiscoverSearch);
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

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    final text = _searchCtrl.text.trim();
    final searchable = DiscoverSearch.isSearchable(text);
    setState(() {
      _searchQuery = text;
      if (!searchable) {
        _searching = false;
        _searchFailed = false;
      }
    });
    if (!searchable) {
      _data.clearDiscoverSearch();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      final asked = text;
      setState(() {
        _searching = true;
        _searchFailed = false;
      });
      final ok = await _data.searchDiscover(asked);
      if (!mounted || _searchQuery != asked) return;
      setState(() {
        _searching = false;
        _searchFailed = !ok;
      });
    });
  }

  void _copyToClipboard(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم نسخ $label إلى الحافظة بنجاح: $text'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget? _buildSafeBarcode(Mosque mosque, double size) {
    final imgUrl = mosque.donationImageUrl;
    if (imgUrl == null || imgUrl.trim().isEmpty) {
      return null;
    }
    if (imgUrl.startsWith('data:image')) {
      try {
        final commaIndex = imgUrl.indexOf(',');
        final base64String = commaIndex != -1 ? imgUrl.substring(commaIndex + 1) : imgUrl;
        final bytes = base64Decode(base64String);
        return Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Center(
            child: Icon(Icons.broken_image_rounded, color: Colors.grey),
          ),
        );
      } catch (_) {
        return null;
      }
    }
    if (imgUrl.startsWith('http://') || imgUrl.startsWith('https://')) {
      return Image.network(
        imgUrl,
        width: size,
        height: size,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            width: size,
            height: size,
            child: const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(Icons.broken_image_rounded, color: Colors.grey),
        ),
      );
    }
    if (!kIsWeb) {
      try {
        final file = File(imgUrl);
        if (file.existsSync()) {
          return Image.file(
            file,
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Center(
              child: Icon(Icons.broken_image_rounded, color: Colors.grey),
            ),
          );
        }
      } catch (_) {}
    }
    return null;
  }

  void _showFullScreenBarcode(BuildContext context, Mosque mosque) {
    if (mosque.donationImageUrl == null || mosque.donationImageUrl!.trim().isEmpty) {
      return;
    }
    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

        return MihrabGlassSheetContainer(
          title: 'باركود التبرع الإلكتروني',
          icon: Icons.qr_code_2_rounded,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                mosque.name,
                textAlign: TextAlign.center,
                style: AppTypography.font(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: primary.withValues(alpha: 0.40),
                      width: 1.5,
                    ),
                  ),
                  child: _buildSafeBarcode(mosque, 220) ?? const SizedBox.shrink(),
                ),
              ),
              if (mosque.donationAccountNumber != null &&
                  mosque.donationAccountNumber!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: primary.withValues(alpha: 0.30)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          mosque.donationAccountNumber!,
                          style: AppTypography.font(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'نسخ رقم الحساب',
                        icon: Icon(Icons.copy_rounded, size: 19, color: primary),
                        onPressed: () => _copyToClipboard(
                          context,
                          mosque.donationAccountNumber!,
                          'رقم الحساب',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
              ),
              icon: const Icon(Icons.share_rounded, size: 17),
              label: Text(
                'مشاركة بطاقة التبرع',
                style: AppTypography.font(
                  fontSize: 13.2,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              onPressed: () {
                final shareText = '''
تبرع لمسجد ${mosque.name}:
اسم الحساب: ${mosque.donationAccountName ?? mosque.name}
رقم الحساب / شام كاش: ${mosque.donationAccountNumber ?? "غير محدد"}
الوصف: ${mosque.donationDescription ?? "صدقة جارية وبناء لبيوت الله"}
— تم النشر عبر منصة محراب
'''.trim();
                Share.share(shareText);
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final mosques = data.getVisibleMosques();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.colorScheme.primary;
    final dividerColor = primaryColor.withValues(alpha: isDark ? 0.28 : 0.20);

    final activeQuery = widget.showHeader ? _searchQuery : (widget.externalSearchQuery ?? '');
    final filteredMosques = mosques.where((m) {
      if (activeQuery.isEmpty) return true;
      return DiscoverSearch.matchesMosque(m, activeQuery);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader)
          // ── الهيدر المتدرّج المدمج في ظهر الشاشة مباشرة (بلا كرت منفصل) ──
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: MosqueDonationsHeader(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              isOpen: _searchOpen,
              query: _searchQuery,
              searching: _searching,
              searchFailed: _searchFailed,
              onToggleSearch: _toggleSearch,
              onClearSearch: () {
                _searchCtrl.clear();
                _collapseSearchIfEmpty();
              },
              onCollapseSearch: _collapseSearchIfEmpty,
            ),
          ),

        if (widget.domeTabs != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: widget.domeTabs!,
          ),
          const SizedBox(height: 12),
        ],

        // ── قائمة كروت المساجد (نفس الترتيب السابق بروح الكرت الزجاجي المضيء الجديد) ──
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, widget.bottomPadding),
          child: filteredMosques.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      activeQuery.isEmpty
                          ? 'اكتب اسم المسجد أو مدينته في خانة البحث ليظهر هنا'
                          : 'لا توجد مساجد تطابق «$activeQuery»',
                      textAlign: TextAlign.center,
                      style: AppTypography.verveSubtitle(context),
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: MihrabResponsiveGrid(
                      maxColumns: 2,
                      twoColAt: 740,
                      horizontalGap: 14,
                      verticalGap: 12,
                      children: [
                        for (final mosque in filteredMosques)
                          Builder(
                            builder: (context) {
                              final hasActive = mosque.hasActiveDonation;
                              final hasBarcodeImage =
                                  mosque.donationImageUrl != null &&
                                  mosque.donationImageUrl!.trim().isNotEmpty;

                              return MihrabGlassCard(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 20,
                      highlighted: hasActive,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // الرأس
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: primaryColor.withValues(alpha: isDark ? 0.20 : 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: primaryColor.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Icon(Icons.mosque_rounded, color: primaryColor, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      mosque.name,
                                      style: AppTypography.font(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5,
                                        color: isDark ? Colors.white : AppColors.lightTextPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${mosque.city} • ${mosque.address ?? "العنوان"}',
                                      style: AppTypography.font(
                                        fontSize: 12,
                                        color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              UnifiedBadge(
                                label: hasActive ? 'التبرع متاح' : 'بانتظار التفعيل',
                                backgroundColor: hasActive
                                    ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.24 : 0.14)
                                    : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06)),
                                textColor: hasActive
                                    ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857))
                                    : (isDark ? Colors.white60 : Colors.black54),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          if (hasActive) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.black.withValues(alpha: 0.18)
                                    : Colors.white.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: dividerColor),
                              ),
                              child: Row(
                                children: [
                                  if (hasBarcodeImage) ...[
                                    InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _showFullScreenBarcode(context, mosque),
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Container(
                                            width: 74,
                                            height: 74,
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: primaryColor.withValues(alpha: 0.4),
                                              ),
                                            ),
                                            child: _buildSafeBarcode(mosque, 62) ?? const SizedBox.shrink(),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Colors.black45,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.fullscreen_rounded,
                                              color: Colors.white,
                                              size: 17,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mosque.donationAccountName ?? 'حساب التبرعات المعتمد',
                                          style: AppTypography.font(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        if (mosque.donationAccountNumber != null &&
                                            mosque.donationAccountNumber!.isNotEmpty)
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  mosque.donationAccountNumber!,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                    color: primaryColor,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              InkWell(
                                                onTap: () => _copyToClipboard(
                                                  context,
                                                  mosque.donationAccountNumber!,
                                                  'رقم الحساب',
                                                ),
                                                child: Icon(
                                                  Icons.copy_rounded,
                                                  size: 15,
                                                  color: primaryColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        if (mosque.donationDescription != null &&
                                            mosque.donationDescription!.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            mosque.donationDescription!,
                                            style: AppTypography.font(
                                              fontSize: 11.5,
                                              color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                if (hasBarcodeImage) ...[
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(color: primaryColor),
                                        shape: const StadiumBorder(),
                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                      ),
                                      icon: Icon(
                                        Icons.qr_code_scanner_rounded,
                                        size: 16,
                                        color: primaryColor,
                                      ),
                                      label: Text(
                                        'تكبير الباركود',
                                        style: AppTypography.font(
                                          color: primaryColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      onPressed: () => _showFullScreenBarcode(context, mosque),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryColor,
                                      foregroundColor: Colors.white,
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                    ),
                                    icon: const Icon(Icons.copy_all_rounded, size: 16),
                                    label: Text(
                                      'نسخ الحساب',
                                      style: AppTypography.font(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    onPressed: () {
                                      if (mosque.donationAccountNumber != null &&
                                          mosque.donationAccountNumber!.isNotEmpty) {
                                        _copyToClipboard(
                                          context,
                                          mosque.donationAccountNumber!,
                                          'رقم الحساب',
                                        );
                                      } else {
                                        _copyToClipboard(context, mosque.name, 'اسم المسجد');
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            Text(
                              'لم تقم إدارة هذا المسجد بإدراج باركود التبرع الإلكتروني حتى الآن.',
                              style: AppTypography.font(
                                fontSize: 12,
                                color: isDark ? Colors.white60 : AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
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
  }
}
