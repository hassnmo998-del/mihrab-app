import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../services/data_service.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'competition/tabs/competition_leaderboard_tab.dart';

/// شاشة «الأبطال» الصافية بالتصميم الموحّد الجديد:
/// - ترويسة ديناميكية بتدرّج الشاشة تحمل العنوان «الأبطال» وبجانبه زرا البحث والفرز الزجاجيان.
/// - منصة تتويج احترافية للمراكز الثلاثة الأولى وبطاقات مريحة وواسعة لباقي الترتيب.
/// - نافذة فرز زجاجية واحدة تشمل (الترتيب العام / الدورات / المبادرات / الفترة / المسجد / الحلقة).
class CompetitionScreen extends StatefulWidget {
  final String? initialCompetitionId;
  final double bottomPadding;

  const CompetitionScreen({
    super.key,
    this.initialCompetitionId,
    this.bottomPadding = 20,
  });

  @override
  State<CompetitionScreen> createState() => _CompetitionScreenState();
}

class _CompetitionScreenState extends State<CompetitionScreen> {
  late CompetitionFilterState _filter;
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchOpen = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _filter = CompetitionFilterState(
      courseOrInitId: widget.initialCompetitionId ?? 'all',
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      if (_searchOpen) {
        _searchCtrl.clear();
        _searchQuery = '';
        _searchOpen = false;
        _searchFocus.unfocus();
      } else {
        _searchOpen = true;
      }
    });
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _dismissEmptySearch() {
    if (_searchOpen && _searchQuery.isEmpty) {
      _searchFocus.unfocus();
      setState(() => _searchOpen = false);
    }
  }

  Future<void> _openFilterSheet(DataService data, String gender) async {
    final result = await showCompetitionFilterSheet(
      context: context,
      data: data,
      gender: gender,
      current: _filter,
    );
    if (result != null && mounted) {
      setState(() => _filter = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final session = data.currentSession;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    // الفرع يُستنتج من الجلسة فقط حمايةً لخصوصية القسم النسائي
    final userGender = data.branchOfSession(session);

    final header = Container(
      decoration: MihrabGlass.pageTopGradient(context),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الأبطال',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: textPrimary,
                  ),
                ),
              ),
              AdminHeaderIconPill(
                key: const ValueKey('competitionSearchButton'),
                tooltip: 'بحث عن طالب',
                icon: Icons.search_rounded,
                active: _searchOpen || _searchQuery.isNotEmpty,
                onTap: _toggleSearch,
              ),
              const SizedBox(width: 8),
              AdminHeaderIconPill(
                key: const ValueKey('competitionFilterButton'),
                tooltip: 'فرز الأبطال',
                icon: Icons.tune_rounded,
                active: _filter.hasActiveFilter,
                showActiveDot: _filter.hasActiveFilter,
                onTap: () => _openFilterSheet(data, userGender),
              ),
            ],
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: _searchOpen
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                key: const ValueKey('competitionSearchField'),
                controller: _searchCtrl,
                focusNode: _searchFocus,
                style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
                decoration: adminInputDecoration(
                  context,
                  label: 'ابحث باسم الطالب أو الحلقة...',
                  prefixIcon: Icons.search_rounded,
                ).copyWith(
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: primary,
                          ),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _dismissEmptySearch,
      child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(child: header),
        ],
        body: CompetitionLeaderboardTab(
          gender: userGender,
          isDark: isDark,
          externalFilter: _filter,
          searchQuery: _searchQuery,
          onClearFilter: () =>
              setState(() => _filter = const CompetitionFilterState()),
          bottomPadding: widget.bottomPadding,
        ),
      ),
    );
  }
}
