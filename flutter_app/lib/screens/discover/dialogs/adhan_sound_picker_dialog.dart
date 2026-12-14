import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/adhan_sound.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/adhan_audio_cache_manager.dart';
import '../../../services/adhan_data.dart';
import '../../../services/adhan_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// نافذة اختيار صوت الأذان بالتصميم الزجاجي العائم الموحّد:
/// تصفح وبحث ومعاينة وتنزيل أصوات المؤذنين بلا ألوان صاخبة أو إيموجيات.
class AdhanSoundPickerDialog extends StatefulWidget {
  final bool isDark;

  const AdhanSoundPickerDialog({super.key, required this.isDark});

  static Future<AdhanSound?> show(
    BuildContext context, {
    required bool isDark,
  }) {
    return showModalBottomSheet<AdhanSound>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AdhanSoundPickerDialog(isDark: isDark),
    );
  }

  @override
  State<AdhanSoundPickerDialog> createState() => _AdhanSoundPickerDialogState();
}

class _AdhanSoundPickerDialogState extends State<AdhanSoundPickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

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

  List<AdhanSound> _getFilteredSounds() {
    if (_searchQuery.isEmpty) return AdhanData.allSounds;
    return AdhanData.allSounds.where((sound) {
      return sound.title.toLowerCase().contains(_searchQuery) ||
          sound.muezzinOrLocation.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final okColor =
        isDark ? const Color(0xFF5EB892) : const Color(0xFF2D8561);
    final dividerColor = primary.withValues(alpha: isDark ? 0.22 : 0.14);
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;

    final service = AdhanService.instance;
    final cacheManager = AdhanAudioCacheManager.instance;
    final filtered = _getFilteredSounds();

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 540,
              maxHeight: MediaQuery.sizeOf(context).height * 0.84,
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
                              Icons.record_voice_over_rounded,
                              color: primary,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'أصوات الأذان',
                                  style: AppTypography.font(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(
                                      alpha: isDark ? 0.18 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${AdhanData.allSounds.length} صوت',
                                    style: AppTypography.font(
                                      fontSize: 11.2,
                                      fontWeight: FontWeight.w800,
                                      color: primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'إغلاق',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: textPrimary.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // البحث
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                      child: TextField(
                        controller: _searchCtrl,
                        style: AppTypography.font(
                          fontSize: 13.5,
                          color: textPrimary,
                        ),
                        decoration: adminInputDecoration(
                          context,
                          label: 'ابحث باسم المؤذن أو المسجد...',
                          prefixIcon: Icons.search_rounded,
                        ).copyWith(
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon:
                                      const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () => _searchCtrl.clear(),
                                )
                              : null,
                        ),
                      ),
                    ),

                    Divider(height: 1, thickness: 1, color: dividerColor),

                    // قائمة الأصوات
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Text(
                                'لم يُعثر على أذان مطابق',
                                style: AppTypography.font(
                                  fontSize: 13.5,
                                  color: textSecondary,
                                ),
                              ),
                            )
                          : ListenableBuilder(
                              listenable: Listenable.merge([
                                service.selectedSoundNotifier,
                                service.currentPlayingSoundNotifier,
                                service.isPlayingNotifier,
                                service.isBufferingNotifier,
                                cacheManager.downloadedSoundIdsNotifier,
                                cacheManager.activeDownloadingIdsNotifier,
                                cacheManager.downloadProgressNotifier,
                              ]),
                              builder: (context, _) {
                                final currentSelected =
                                    service.selectedSoundNotifier.value;
                                final playingSound =
                                    service.currentPlayingSoundNotifier.value;
                                final downloadingIds = cacheManager
                                    .activeDownloadingIdsNotifier.value;
                                final progressMap =
                                    cacheManager.downloadProgressNotifier.value;

                                return ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    10,
                                    14,
                                    14,
                                  ),
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, idx) {
                                    final sound = filtered[idx];
                                    final isSelected =
                                        sound.id == currentSelected.id;
                                    final isDownloaded =
                                        cacheManager.isSoundDownloaded(sound.id);
                                    final isDownloading =
                                        downloadingIds.contains(sound.id);
                                    final progress =
                                        progressMap[sound.id] ?? 0.0;
                                    final isThisPlaying =
                                        playingSound?.id == sound.id;
                                    final activePlay = isThisPlaying &&
                                        service.isPlayingNotifier.value;
                                    final activeBuffer = isThisPlaying &&
                                        service.isBufferingNotifier.value;

                                    return AdminCalmCard(
                                      borderRadius: 15,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 10,
                                      ),
                                      onTap: () =>
                                          _handleSelectSound(context, sound),
                                      child: Row(
                                        children: [
                                          // زر المعاينة
                                          Material(
                                            color: Colors.transparent,
                                            child: InkWell(
                                              onTap: () =>
                                                  service.playPreview(sound),
                                              customBorder:
                                                  const CircleBorder(),
                                              child: Container(
                                                width: 40,
                                                height: 40,
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(
                                                  color: activePlay
                                                      ? primary
                                                      : primary.withValues(
                                                          alpha: isDark
                                                              ? 0.20
                                                              : 0.12,
                                                        ),
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: primary.withValues(
                                                      alpha: isDark
                                                          ? 0.55
                                                          : 0.35,
                                                    ),
                                                  ),
                                                ),
                                                child: activeBuffer
                                                    ? SizedBox(
                                                        width: 17,
                                                        height: 17,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: activePlay
                                                              ? Colors.white
                                                              : primary,
                                                        ),
                                                      )
                                                    : Icon(
                                                        activePlay
                                                            ? Icons
                                                                .pause_rounded
                                                            : Icons
                                                                .play_arrow_rounded,
                                                        color: activePlay
                                                            ? Colors.white
                                                            : primary,
                                                        size: 22,
                                                      ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        sound.title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            AppTypography.font(
                                                          fontSize: 13.8,
                                                          fontWeight: isSelected
                                                              ? FontWeight.w800
                                                              : FontWeight.w700,
                                                          color: isSelected
                                                              ? (isDark
                                                                  ? Colors.white
                                                                  : primary)
                                                              : textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                    if (isDownloaded &&
                                                        cacheManager
                                                            .supportsDownloads)
                                                      Container(
                                                        margin:
                                                            const EdgeInsets.only(
                                                          right: 6,
                                                        ),
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 6.5,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: okColor
                                                              .withValues(
                                                            alpha: isDark
                                                                ? 0.18
                                                                : 0.11,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(7),
                                                        ),
                                                        child: Text(
                                                          'محلي',
                                                          style: AppTypography
                                                              .font(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: okColor,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        sound.muezzinOrLocation,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            AppTypography.font(
                                                          fontSize: 11.6,
                                                          color: textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      _formatDuration(
                                                        sound.durationSeconds,
                                                      ),
                                                      style: AppTypography.font(
                                                        fontSize: 11,
                                                        color: textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          _buildTrailing(
                                            sound: sound,
                                            isSelected: isSelected,
                                            isDownloaded: isDownloaded,
                                            isDownloading: isDownloading,
                                            progress: progress,
                                            primary: primary,
                                            textSecondary: textSecondary,
                                            context: context,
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrailing({
    required AdhanSound sound,
    required bool isSelected,
    required bool isDownloaded,
    required bool isDownloading,
    required double progress,
    required Color primary,
    required Color textSecondary,
    required BuildContext context,
  }) {
    if (isDownloading) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              value: progress > 0 ? progress : null,
              strokeWidth: 2,
              color: primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${(progress * 100).toInt()}%',
            style: AppTypography.font(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isDownloaded && AdhanAudioCacheManager.instance.supportsDownloads)
          IconButton(
            tooltip: 'تحميل وحفظ على الجهاز',
            icon: Icon(
              Icons.download_rounded,
              size: 19,
              color: textSecondary,
            ),
            visualDensity: VisualDensity.compact,
            onPressed: () => _handleDownloadOnly(context, sound),
          ),
        Icon(
          isSelected
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          color: isSelected ? primary : textSecondary.withValues(alpha: 0.45),
          size: 22,
        ),
      ],
    );
  }

  void _handleDownloadOnly(BuildContext context, AdhanSound sound) {
    final cacheManager = AdhanAudioCacheManager.instance;
    if (cacheManager.isSoundDownloaded(sound.id)) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'جاري تحميل أذان ${sound.title} وحفظه على جهازك — يكمل تلقائياً ولو انقطع الاتصال',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    unawaited(cacheManager.downloadSound(sound: sound));
  }

  Future<void> _handleSelectSound(BuildContext context, AdhanSound sound) async {
    final cacheManager = AdhanAudioCacheManager.instance;
    final service = AdhanService.instance;

    if (!cacheManager.supportsDownloads ||
        cacheManager.isSoundDownloaded(sound.id)) {
      await service.setSelectedSound(sound);
      if (context.mounted) {
        Navigator.of(context).pop(sound);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              cacheManager.supportsDownloads
                  ? 'تم تعيين أذان ${sound.title} (محفوظ بلا إنترنت)'
                  : 'تم تعيين أذان ${sound.title}',
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    await cacheManager.queuePendingDownload(sound.id, isTargetSound: true);
    unawaited(cacheManager.downloadSound(sound: sound));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'بدأ تحميل أذان ${sound.title} بالخلفية وسيُفعّل فور اكتماله',
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
      Navigator.of(context).pop(sound);
    }
  }
}
