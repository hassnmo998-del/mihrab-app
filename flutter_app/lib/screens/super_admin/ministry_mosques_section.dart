import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/datasources/ministry_remote.dart';
import '../../presentation/widgets/mihrab_responsive.dart';
import '../../services/data_service.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import 'ministry_mosque_card.dart';
import 'ministry_overview_card.dart';

/// قسم الإحصائيات والمساجد في لوحة المشرف العام بالتصميم الزجاجي الموحّد.
class MinistryMosquesSection extends StatefulWidget {
  final List<Map<String, dynamic>> history;
  final Listenable? refresh;
  final MinistryRemote? remote;

  /// إظهار بطاقة إحصائيات المنصة الشاملة (تُحجب في لوحة المشرف العام حتى يُدخل المالك رمز الإظهار).
  final bool showOverview;

  const MinistryMosquesSection({
    super.key,
    required this.history,
    this.refresh,
    this.remote,
    this.showOverview = true,
  });

  @override
  State<MinistryMosquesSection> createState() => _MinistryMosquesSectionState();
}

enum _Mode { loading, server, legacy, unauthorized, failed }

class _MinistryMosquesSectionState extends State<MinistryMosquesSection> {
  static const int _pageSize = 40;

  late final MinistryRemote _remote;
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  _Mode _mode = _Mode.loading;
  MinistryOverview? _overview;
  List<MinistryMosqueRow> _rows = [];
  int _total = 0;
  String? _city;
  bool _loadingMore = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _remote = widget.remote ??
        MinistryRemote(context.read<DataService>().remoteDataSource);
    widget.refresh?.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    widget.refresh?.removeListener(_reload);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final gen = ++_generation;
    if (_rows.isEmpty) setState(() => _mode = _Mode.loading);

    final results = await Future.wait([
      _remote.overview(),
      _remote.mosques(search: _search.text, city: _city, limit: _pageSize),
    ]);
    if (!mounted || gen != _generation) return;

    final ov = results[0] as MinistryResult<MinistryOverview>;
    final page = results[1] as MinistryResult<MinistryPage>;

    if (ov.status == MinistryStatus.unsupported ||
        page.status == MinistryStatus.unsupported) {
      setState(() => _mode = _Mode.legacy);
      return;
    }
    if (ov.status == MinistryStatus.unauthorized ||
        page.status == MinistryStatus.unauthorized) {
      setState(() => _mode = _Mode.unauthorized);
      return;
    }
    if (!ov.ok || !page.ok) {
      setState(() => _mode = _Mode.failed);
      return;
    }
    setState(() {
      _overview = ov.data;
      _rows = List.of(page.data!.rows);
      _total = page.data!.total;
      _mode = _Mode.server;
    });
  }

  Future<void> _requery() async {
    final gen = ++_generation;
    final page = await _remote.mosques(
      search: _search.text,
      city: _city,
      limit: _pageSize,
    );
    if (!mounted || gen != _generation) return;
    if (!page.ok) {
      setState(
        () => _mode = page.status == MinistryStatus.unauthorized
            ? _Mode.unauthorized
            : _Mode.failed,
      );
      return;
    }
    setState(() {
      _rows = List.of(page.data!.rows);
      _total = page.data!.total;
      _mode = _Mode.server;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _rows.length >= _total) return;
    setState(() => _loadingMore = true);
    final gen = _generation;
    final page = await _remote.mosques(
      search: _search.text,
      city: _city,
      limit: _pageSize,
      offset: _rows.length,
    );
    if (!mounted || gen != _generation) return;
    setState(() {
      _loadingMore = false;
      if (page.ok) {
        final known = {for (final r in _rows) r.id};
        _rows.addAll(page.data!.rows.where((r) => !known.contains(r.id)));
        _total = page.data!.total;
      }
    });
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (_mode == _Mode.legacy || _mode == _Mode.failed) {
        setState(() {});
      } else {
        _requery();
      }
    });
  }

  void _setCity(String? city) {
    setState(() => _city = city);
    if (_mode == _Mode.server) _requery();
  }

  ({String? date, String token}) _regInfo(MinistryMosqueRow r) {
    for (final h in widget.history) {
      final code =
          (h['mosqueAccessCode'] ?? '').toString().trim().toUpperCase();
      final name = (h['mosqueName'] ?? '').toString().trim();
      final mine = (r.accessCode ?? '').trim().toUpperCase();
      if ((code.isNotEmpty && code == mine) ||
          (name.isNotEmpty && name == r.name.trim())) {
        final raw = (h['timestamp'] ?? '').toString().trim();
        final date =
            raw.isEmpty ? null : (raw.contains('T') ? raw.split('T')[0] : raw);
        return (date: date, token: (h['token'] ?? '').toString().trim());
      }
    }
    return (date: null, token: '');
  }

  Widget _card(MinistryMosqueRow r, {VoidCallback? onDeleted}) {
    final reg = _regInfo(r);
    return MinistryMosqueCard(
      key: ValueKey(r.id),
      row: r,
      regDate: reg.date,
      usedToken: reg.token,
      onDeleted: onDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return switch (_mode) {
      _Mode.loading => const Padding(
          padding: EdgeInsets.symmetric(vertical: 36),
          child: Center(child: CircularProgressIndicator()),
        ),
      _Mode.unauthorized => _message(
          context,
          Icons.lock_outline_rounded,
          'هذا الحساب غير مسجَّل كمشرف عام على الخادم، فلا تُعرض أرقام المنصة.',
          isDark,
        ),
      _Mode.failed => _legacy(context, isDark, offline: true),
      _Mode.legacy => _legacy(context, isDark),
      _Mode.server => _server(context, isDark),
    };
  }

  Widget _message(
    BuildContext context,
    IconData icon,
    String text,
    bool isDark, {
    bool retry = false,
  }) {
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return AdminCalmCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(icon, size: 30, color: textSecondary),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTypography.font(fontSize: 13.2, color: textSecondary),
          ),
          if (retry) ...[
            const SizedBox(height: 10),
            AdminHeaderActionPill(
              label: 'إعادة المحاولة',
              icon: Icons.refresh_rounded,
              onTap: _reload,
            ),
          ],
        ],
      ),
    );
  }

  Widget _searchField(BuildContext context, bool isDark) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    return TextField(
      controller: _search,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      style: AppTypography.font(fontSize: 13.5, color: textPrimary),
      decoration: adminInputDecoration(
        context,
        label: 'ابحث باسم الجامع أو المدينة أو العنوان',
        prefixIcon: Icons.search_rounded,
      ).copyWith(
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.clear_rounded, size: 18),
                onPressed: () {
                  _search.clear();
                  _onSearchChanged('');
                },
              ),
      ),
    );
  }

  Widget _server(BuildContext context, bool isDark) {
    final data = context.read<DataService>();
    final primary = Theme.of(context).colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final remaining = _total - _rows.length;

    final events = data.getCommunityEvents();
    final publicCount = events.where((e) => e.eventStatus != 'archived').length;
    final archivedCount =
        events.where((e) => e.eventStatus == 'archived').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showOverview && _overview != null) ...[
          MinistryOverviewCard(
            overview: _overview!,
            selectedCity: _city,
            onCity: _setCity,
            publicLessonsCount: publicCount > 0 ? publicCount : null,
            archivedLessonsCount: archivedCount > 0 ? archivedCount : null,
          ),
          const SizedBox(height: 18),
        ],
        Row(
          children: [
            Icon(Icons.mosque_outlined, size: 20, color: primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'المساجد المسجلة في المنصة ($_total)',
                style: AppTypography.font(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
            ),
            if (_city != null)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _setCity(null),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: isDark ? 0.18 : 0.11),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'المدينة: $_city ✕',
                      style: AppTypography.font(
                        fontSize: 11.4,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _searchField(context, isDark),
        const SizedBox(height: 12),
        if (_rows.isEmpty)
          _message(context, Icons.search_off_rounded, 'لا توجد مساجد مطابقة.',
              isDark)
        else
          MihrabResponsiveGrid(
            maxColumns: 2,
            twoColAt: 720,
            horizontalGap: 12,
            verticalGap: 11,
            children: [
              for (final r in _rows)
                _card(
                  r,
                  onDeleted: () {
                    setState(() {
                      _rows.removeWhere((x) => x.id == r.id);
                      _total = (_total - 1).clamp(0, 1 << 31);
                    });
                    _reload();
                  },
                ),
            ],
          ),
        if (remaining > 0) ...[
          const SizedBox(height: 4),
          Center(
            child: AdminHeaderActionPill(
              label: _loadingMore
                  ? 'جارٍ التحميل...'
                  : 'تحميل المزيد ($remaining متبقٍ)',
              icon: Icons.expand_more_rounded,
              onTap: _loadingMore ? () {} : _loadMore,
            ),
          ),
        ],
      ],
    );
  }

  Widget _legacy(BuildContext context, bool isDark, {bool offline = false}) {
    final data = context.read<DataService>();
    final primary = Theme.of(context).colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final warnColor =
        isDark ? const Color(0xFFD8AE62) : const Color(0xFFA6782A);

    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
        final q = _search.text.trim().toLowerCase();
        final all = data.getMosques();
        final mosques = all.where((m) {
          if (q.isNotEmpty &&
              !(m.name.toLowerCase().contains(q) ||
                  m.city.toLowerCase().contains(q) ||
                  (m.address ?? '').toLowerCase().contains(q))) {
            return false;
          }
          return _city == null || m.city == _city;
        }).toList();

        final rows = [
          for (final m in mosques)
            MinistryMosqueRow(
              id: m.id,
              name: m.name,
              city: m.city,
              address: m.address,
              gender: m.gender,
              parentMosqueId: m.parentMosqueId,
              accessCode: m.isWomenSection ? null : m.accessCode,
              halaqatCount: data.getHalaqat(mosqueId: m.id).length,
              sheikhsCount: data.getSheikhs(mosqueId: m.id).length,
              studentsCount: data.getStudents(mosqueId: m.id).length,
            ),
        ];

        final orphans = widget.history.where((h) {
          final hCode =
              (h['mosqueAccessCode'] ?? '').toString().trim().toUpperCase();
          final hName = (h['mosqueName'] ?? '').toString().trim();
          return !all.any(
            (m) =>
                (hCode.isNotEmpty &&
                    m.accessCode.trim().toUpperCase() == hCode) ||
                (hName.isNotEmpty && m.name.trim() == hName),
          );
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (offline) ...[
              AdminCalmCard(
                borderRadius: 14,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  children: [
                    Icon(Icons.cloud_off_outlined, size: 18, color: warnColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تعذّر جلب أرقام المنصة من الخادم الآن؛ تُعرض النسخة المحفوظة على هذا الجهاز.',
                        style: AppTypography.font(
                          fontSize: 11.8,
                          color: textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _reload,
                      child: Text(
                        'أعد المحاولة',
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
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Icon(Icons.mosque_outlined, size: 20, color: primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'المساجد المسجلة في المنصة (${all.length})',
                    style: AppTypography.font(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _searchField(context, isDark),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              _message(
                context,
                Icons.search_off_rounded,
                'لا توجد مساجد مسجلة في المنصة حالياً',
                isDark,
              )
            else
              MihrabResponsiveGrid(
                maxColumns: 2,
                twoColAt: 720,
                horizontalGap: 12,
                verticalGap: 11,
                children: [
                  for (final r in rows) _card(r),
                ],
              ),
            if (orphans.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'سجلات تسجيل سابقة أخرى (${orphans.length})',
                style: AppTypography.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              for (final h in orphans.reversed) ...[
                AdminCalmCard(
                  borderRadius: 14,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    (h['mosqueName'] ?? 'مسجد سابق').toString(),
                    style: AppTypography.font(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
        );
      },
    );
  }
}
