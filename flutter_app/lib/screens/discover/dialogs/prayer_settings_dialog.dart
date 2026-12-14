import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/prayer_calculation_settings.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/adhan_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// نافذة إعدادات المواقيت والموقع الجغرافي بالتصميم الزجاجي العائم الموحّد:
/// اختيار المدينة أو GPS، طريقة الحساب الفلكي والمذهب، وتعديل الدقائق لكل صلاة.
class PrayerSettingsDialog extends StatefulWidget {
  final bool isDark;

  const PrayerSettingsDialog({super.key, required this.isDark});

  static Future<void> show(BuildContext context, {required bool isDark}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PrayerSettingsDialog(isDark: isDark),
    );
  }

  @override
  State<PrayerSettingsDialog> createState() => _PrayerSettingsDialogState();
}

class _PrayerSettingsDialogState extends State<PrayerSettingsDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _activeTab = 0; // 0: المدينة والموقع، 1: طريقة الحساب، 2: تعديل الدقائق
  String _searchQuery = '';
  String _selectedCategory = 'الكل';
  bool _isLocatingGps = false;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleGpsClick() async {
    setState(() => _isLocatingGps = true);
    try {
      final success = await AdhanService.instance.setLocationToGps();
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم تحديد موقعك الحالي (${AdhanService.instance.cityName}) وتحديث المواقيت',
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذر جلب الموقع عبر GPS، تحقق من تفعيل خدمة الموقع ومنح الإذن',
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocatingGps = false);
    }
  }

  List<PrayerCity> _getFilteredCities() {
    final List<PrayerCity> list = switch (_selectedCategory) {
      'سوريا' => PrayerCitiesData.syrianCities,
      'السعودية والخليج' => PrayerCitiesData.saudiAndGulfCities,
      'مصر وبلاد الشام' => PrayerCitiesData.levantAndEgyptCities,
      'العراق واليمن' => PrayerCitiesData.iraqAndYemenCities,
      'تركيا' => PrayerCitiesData.turkeyCities,
      'عالمياً' => PrayerCitiesData.worldwideCities,
      _ => PrayerCitiesData.allCities,
    };

    if (_searchQuery.isEmpty) return list;
    return list.where((c) {
      return c.nameAr.toLowerCase().contains(_searchQuery) ||
          c.countryAr.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final service = AdhanService.instance;
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final dividerColor = primary.withValues(alpha: isDark ? 0.22 : 0.14);
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 540,
              maxHeight: screenHeight * 0.88,
            ),
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              decoration: BoxDecoration(
                color: MihrabGlass.cardFill(context),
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

                    // الترويسة
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: MihrabGlass.cardFill(
                                context,
                                tint: primary,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: primary.withValues(
                                  alpha: isDark ? 0.55 : 0.40,
                                ),
                              ),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              color: primary,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'إعدادات المواقيت والموقع',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                ValueListenableBuilder<String>(
                                  valueListenable: service.cityNameNotifier,
                                  builder: (context, cityName, _) {
                                    return Text(
                                      cityName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 11.8,
                                        fontWeight: FontWeight.w600,
                                        color: textSecondary,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'إغلاق',
                            icon: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: textPrimary.withValues(alpha: 0.65),
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),

                    // شريط التبويبات الزجاجية الهادئة
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: _GlassTabPill(
                              label: 'الموقع',
                              icon: Icons.location_on_outlined,
                              selected: _activeTab == 0,
                              isDark: isDark,
                              onTap: () => setState(() => _activeTab = 0),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: _GlassTabPill(
                              label: 'الحساب',
                              icon: Icons.calculate_outlined,
                              selected: _activeTab == 1,
                              isDark: isDark,
                              onTap: () => setState(() => _activeTab = 1),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: _GlassTabPill(
                              label: 'الدقائق',
                              icon: Icons.more_time_rounded,
                              selected: _activeTab == 2,
                              isDark: isDark,
                              onTap: () => setState(() => _activeTab = 2),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Divider(height: 1, thickness: 1, color: dividerColor),

                    // محتوى التبويب النشط
                    Expanded(
                      child: switch (_activeTab) {
                        0 => _buildLocationTab(context, isDark),
                        1 => _buildCalculationTab(context, isDark),
                        _ => _buildAdjustmentsTab(context, isDark),
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationTab(BuildContext context, bool isDark) {
    final service = AdhanService.instance;
    final primary = Theme.of(context).colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final filteredCities = _getFilteredCities();

    const categories = [
      'الكل',
      'سوريا',
      'السعودية والخليج',
      'مصر وبلاد الشام',
      'العراق واليمن',
      'تركيا',
      'عالمياً',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // زر تحديد الموقع التلقائي GPS بتصميم زجاجي مضيء
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _isLocatingGps ? null : _handleGpsClick,
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, highlighted: true),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: MihrabGlass.glowingBorder(
                      context,
                      highlighted: true,
                    ),
                    width: 1.35,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: _isLocatingGps
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: primary,
                              ),
                            )
                          : Icon(
                              Icons.my_location_rounded,
                              color: primary,
                              size: 19,
                            ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isLocatingGps
                                ? 'جارٍ تحديد الموقع...'
                                : 'تحديد موقعي تلقائياً (GPS)',
                            style: AppTypography.font(
                              fontSize: 13.4,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'يضبط أوقات الأذان والقبلة حسب إحداثياتك',
                            style: AppTypography.font(
                              fontSize: 11.2,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_left_rounded,
                      size: 18,
                      color: primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // البحث
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: TextField(
            controller: _searchCtrl,
            style: AppTypography.font(fontSize: 13.5, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'ابحث عن مدينتك...',
              prefixIcon: Icons.search_rounded,
            ).copyWith(
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () => _searchCtrl.clear(),
                    )
                  : null,
            ),
          ),
        ),

        // تصنيفات المناطق
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
          child: Row(
            children: [
              for (int i = 0; i < categories.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                _RegionChip(
                  label: categories[i],
                  selected: _selectedCategory == categories[i],
                  isDark: isDark,
                  onTap: () =>
                      setState(() => _selectedCategory = categories[i]),
                ),
              ],
            ],
          ),
        ),

        // قائمة المدن
        Expanded(
          child: filteredCities.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد مدينة مطابقة للبحث',
                    style: AppTypography.font(
                      fontSize: 13.2,
                      color: textSecondary,
                    ),
                  ),
                )
              : ValueListenableBuilder<String>(
                  valueListenable: service.cityNameNotifier,
                  builder: (context, currentCityName, _) {
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                      itemCount: filteredCities.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 7),
                      itemBuilder: (context, idx) {
                        final city = filteredCities[idx];
                        final isSelected = !service.isGpsLocation &&
                            (currentCityName == city.displayName ||
                                currentCityName == city.nameAr);

                        return AdminCalmCard(
                          borderRadius: 14,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: () async {
                            await service.setCity(city);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تم اختيار ${city.displayName} وحساب المواقيت',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                              Navigator.of(context).pop();
                            }
                          },
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_city_rounded,
                                size: 18,
                                color: isSelected ? primary : textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      city.nameAr,
                                      style: AppTypography.font(
                                        fontSize: 13.8,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        color: isSelected
                                            ? primary
                                            : textPrimary,
                                      ),
                                    ),
                                    Text(
                                      city.countryAr,
                                      style: AppTypography.font(
                                        fontSize: 11.4,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: primary,
                                  size: 20,
                                ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCalculationTab(BuildContext context, bool isDark) {
    final service = AdhanService.instance;
    final primary = Theme.of(context).colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      children: [
        Text(
          'مذهب صلاة العصر',
          style: AppTypography.font(
            fontSize: 14.2,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<Madhab>(
          valueListenable: service.madhabNotifier,
          builder: (context, activeMadhab, _) {
            return Column(
              children: [
                for (int i = 0; i < MadhabInfo.all.length; i++) ...[
                  if (i > 0) const SizedBox(height: 7),
                  Builder(
                    builder: (context) {
                      final info = MadhabInfo.all[i];
                      final isSelected = activeMadhab == info.madhab;
                      return AdminCalmCard(
                        borderRadius: 14,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        onTap: () => service.setMadhab(info.madhab),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    info.titleAr,
                                    style: AppTypography.font(
                                      fontSize: 13.6,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w700,
                                      color:
                                          isSelected ? primary : textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    info.descriptionAr,
                                    style: AppTypography.font(
                                      fontSize: 11.4,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                color: primary,
                                size: 20,
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        Text(
          'طريقة الحساب الفلكي',
          style: AppTypography.font(
            fontSize: 14.2,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<CalculationMethod>(
          valueListenable: service.calculationMethodNotifier,
          builder: (context, activeMethod, _) {
            return Column(
              children: [
                for (int i = 0; i < CalculationMethodInfo.all.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Builder(
                    builder: (context) {
                      final info = CalculationMethodInfo.all[i];
                      final isSelected = activeMethod == info.method;
                      return AdminCalmCard(
                        borderRadius: 15,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 11,
                        ),
                        onTap: () => service.setCalculationMethod(info.method),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        info.titleAr,
                                        style: AppTypography.font(
                                          fontSize: 13.6,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                          color: isSelected
                                              ? primary
                                              : textPrimary,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: primary.withValues(
                                            alpha: isSelected
                                                ? (isDark ? 0.22 : 0.14)
                                                : (isDark ? 0.10 : 0.06),
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          info.regionAr,
                                          style: AppTypography.font(
                                            fontSize: 10.6,
                                            fontWeight: FontWeight.w700,
                                            color: isSelected
                                                ? primary
                                                : textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    info.descriptionAr,
                                    style: AppTypography.font(
                                      fontSize: 11.4,
                                      height: 1.4,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.check_circle_rounded,
                                color: primary,
                                size: 20,
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildAdjustmentsTab(BuildContext context, bool isDark) {
    final service = AdhanService.instance;
    final primary = Theme.of(context).colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    const prayers = ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

    return ValueListenableBuilder<Map<String, int>>(
      valueListenable: service.manualAdjustmentsNotifier,
      builder: (context, adjustments, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          children: [
            Text(
              'قدّم أو أخّر أي صلاة بالدقائق لتطابق أذان مسجدك بدقة:',
              style: AppTypography.font(
                fontSize: 12.4,
                height: 1.45,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < prayers.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final prayer = prayers[i];
                  final offset = adjustments[prayer] ?? 0;
                  final isModified = offset != 0;
                  return AdminCalmCard(
                    borderRadius: 14,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            prayer,
                            style: AppTypography.font(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: isModified
                                ? primary.withValues(
                                    alpha: isDark ? 0.18 : 0.11,
                                  )
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            offset == 0
                                ? '0 د'
                                : (offset > 0 ? '+$offset د' : '$offset د'),
                            style: AppTypography.font(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isModified ? primary : textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AdminCardIconAction(
                          icon: Icons.remove_rounded,
                          tooltip: 'إنقاص دقيقة',
                          color: textSecondary,
                          onPressed: () =>
                              service.setPrayerAdjustment(prayer, offset - 1),
                        ),
                        const SizedBox(width: 6),
                        AdminCardIconAction(
                          icon: Icons.add_rounded,
                          tooltip: 'زيادة دقيقة',
                          color: primary,
                          onPressed: () =>
                              service.setPrayerAdjustment(prayer, offset + 1),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () async {
                await service.resetAdjustments();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تمت إعادة ضبط جميع الدقائق إلى الصفر'),
                      duration: Duration(seconds: 2),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.restart_alt_rounded, size: 17),
              label: Text(
                'إعادة ضبط الدقائق إلى الصفر',
                style: AppTypography.font(
                  fontSize: 12.8,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: BorderSide(
                  color: Colors.redAccent.withValues(alpha: 0.55),
                ),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GlassTabPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _GlassTabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: selected),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: selected),
              width: selected ? 1.35 : 0.95,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: selected ? primary : textSecondary),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.2,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected
                        ? (isDark ? Colors.white : primary)
                        : textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _RegionChip({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: selected),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: selected),
              width: selected ? 1.3 : 0.9,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.font(
              fontSize: 11.8,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected
                  ? (isDark ? Colors.white : primary)
                  : textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
