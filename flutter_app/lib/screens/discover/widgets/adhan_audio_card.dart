import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/adhan_sound.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/adhan_data.dart';
import '../../../services/adhan_service.dart';
import '../../../services/app_notification_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../dialogs/adhan_permissions_dialog.dart';
import '../dialogs/adhan_sound_picker_dialog.dart';

/// بطاقة صوت الأذان والمؤذن بالتصميم الزجاجي الموحّد (مع إمكانية تضمين شريط الموقع بداخلها).
///
/// مثل شريط القرآن تماماً: على الهاتف صف مضغوط (تشغيل، اسم المؤذن، زر الترس) والخيارات
/// مطوية تحته تُفتح بالزر؛ وعلى الشاشات العريضة (600 فأكثر) مفتوح دائماً.
class AdhanAudioCard extends StatefulWidget {
  final bool isDark;
  final EdgeInsetsGeometry margin;

  /// يتجاوز الكشف التلقائي (العرض < 600 هاتف)، كما في شريط القرآن.
  final bool? isMobile;

  /// شريط الموقع والإعدادات المُضمّن داخل بطاقة المؤذن (اختياري).
  final Widget? locationFooter;

  /// إظهار شريط إسكات الأذان داخل البطاقة (يُخفى عندما تتولاه الشاشة الرئيسية منعاً للتكرار).
  final bool showLiveBanner;

  const AdhanAudioCard({
    super.key,
    required this.isDark,
    this.margin = const EdgeInsets.only(bottom: 16),
    this.isMobile,
    this.locationFooter,
    this.showLiveBanner = true,
  });

  @override
  State<AdhanAudioCard> createState() => _AdhanAudioCardState();
}

class _AdhanAudioCardState extends State<AdhanAudioCard> {
  /// مطوي افتراضياً على الهاتف ليبقى المجال لمواقيت الصلاة
  bool _isExpanded = false;

  bool get isDark => widget.isDark;
  EdgeInsetsGeometry get margin => widget.margin;

  @override
  Widget build(BuildContext context) {
    final service = AdhanService.instance;
    final theme = Theme.of(context);
    final dark = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    return ValueListenableBuilder<AdhanSound>(
      valueListenable: service.selectedSoundNotifier,
      builder: (context, selectedSound, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: service.isEnabledNotifier,
          builder: (context, isEnabled, _) {
            return ValueListenableBuilder<String?>(
              valueListenable: service.liveFiringPrayerNotifier,
              builder: (context, livePrayer, _) {
                final isLiveFiring = livePrayer != null;
                final showInlineBanner = isLiveFiring && widget.showLiveBanner;

                return Container(
                  margin: margin,
                  decoration: BoxDecoration(
                    color: MihrabGlass.cardFill(context, highlighted: isLiveFiring),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: MihrabGlass.glowingBorder(context, highlighted: isLiveFiring),
                      width: isLiveFiring ? 1.5 : 1.1,
                    ),
                    boxShadow: MihrabGlass.glowShadows(context, highlighted: isLiveFiring),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(19),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showInlineBanner)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: dark ? 0.20 : 0.10),
                              border: Border(
                                bottom: BorderSide(
                                  color: primary.withValues(alpha: 0.22),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.volume_up_rounded, size: 18, color: primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'يصدح الآن أذان $livePrayer',
                                    style: AppTypography.font(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.8,
                                      color: dark ? Colors.white : AppColors.lightTextPrimary,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () => service.silenceAdhan(),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    backgroundColor: primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.volume_off_rounded, size: 15),
                                  label: Text(
                                    'إسكات',
                                    style: AppTypography.font(
                                      fontSize: 11.8,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isMobile =
                                  widget.isMobile ?? (MediaQuery.sizeOf(context).width < 600);
                              final singleLine = constraints.maxWidth >= 720;

                              final transport = [
                                _playButton(context, selectedSound, primary),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: _soundTitle(context, selectedSound, dark, primary),
                                ),
                              ];

                              final options = Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                alignment: singleLine ? WrapAlignment.end : WrapAlignment.start,
                                children: [
                                  _pickerPill(context, selectedSound, dark, primary),
                                  _enableTogglePill(context, isEnabled, dark, primary),
                                  _stickyNotificationPill(context, dark, primary),
                                  _iqamaSettingsPill(context, dark, primary),
                                  _volumePill(context, dark, primary),
                                ],
                              );

                              if (isMobile) {
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        ...transport,
                                        const SizedBox(width: 6),
                                        _expandToggleButton(dark, primary),
                                      ],
                                    ),
                                    _buildCollapsibleOptions(options, dark, primary),
                                  ],
                                );
                              }

                              if (singleLine) {
                                return Row(
                                  children: [
                                    ...transport,
                                    const SizedBox(width: 12),
                                    Flexible(flex: 3, child: options),
                                  ],
                                );
                              }

                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(children: transport),
                                  const SizedBox(height: 10),
                                  options,
                                ],
                              );
                            },
                          ),
                        ),

                        // شريط الموقع المدمج بداخل بطاقة المؤذن إن وُجد
                        if (widget.locationFooter != null) ...[
                          Divider(
                            height: 1,
                            thickness: 0.8,
                            indent: 14,
                            endIndent: 14,
                            color: primary.withValues(alpha: dark ? 0.22 : 0.16),
                          ),
                          widget.locationFooter!,
                        ],

                        // خط التقدم أثناء المعاينة
                        _progressLine(primary),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  /// زر الترس والسهم: يطوي الخيارات ويفتحها (نفس زر شريط القرآن)
  Widget _expandToggleButton(bool dark, Color primary) {
    return Tooltip(
      message: _isExpanded ? 'إخفاء خيارات الأذان' : 'خيارات الأذان',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: _isExpanded
                  ? primary.withValues(alpha: dark ? 0.22 : 0.12)
                  : primary.withValues(alpha: dark ? 0.10 : 0.06),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: _isExpanded
                    ? primary.withValues(alpha: 0.72)
                    : primary.withValues(alpha: dark ? 0.30 : 0.22),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.settings_rounded, size: 16, color: primary),
                const SizedBox(width: 2),
                Icon(
                  _isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsibleOptions(Widget options, bool dark, Color primary) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: _isExpanded
          ? Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(
                    height: 1,
                    thickness: 0.8,
                    color: primary.withValues(alpha: dark ? 0.22 : 0.16),
                  ),
                  const SizedBox(height: 10),
                  options,
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _playButton(BuildContext context, AdhanSound sound, Color primary) {
    final service = AdhanService.instance;

    return ValueListenableBuilder<AdhanSound?>(
      valueListenable: service.currentPlayingSoundNotifier,
      builder: (context, playingSound, _) {
        final isThis = playingSound?.id == sound.id;

        return ValueListenableBuilder<bool>(
          valueListenable: service.isBufferingNotifier,
          builder: (context, isBuffering, _) {
            return ValueListenableBuilder<bool>(
              valueListenable: service.isPlayingNotifier,
              builder: (context, isPlaying, _) {
                final activePlay = isThis && isPlaying;
                final activeBuffer = isThis && isBuffering;

                return Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: Ink(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          primary,
                          Color.alphaBlend(Colors.black.withValues(alpha: 0.18), primary),
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: activePlay ? 0.42 : 0.24),
                          blurRadius: activePlay ? 12 : 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: InkWell(
                      onTap: () => service.playPreview(sound),
                      child: Center(
                        child: activeBuffer
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                activePlay
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _soundTitle(BuildContext context, AdhanSound sound, bool dark, Color primary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          sound.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.font(
            fontSize: 14.2,
            fontWeight: FontWeight.w800,
            color: dark ? Colors.white : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          sound.muezzinOrLocation,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.font(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: dark ? Colors.white70 : primary,
          ),
        ),
      ],
    );
  }

  BoxDecoration _pillDecoration(bool dark, Color primary, {bool active = false, Color? accent}) {
    final c = accent ?? primary;
    return BoxDecoration(
      color: active
          ? c.withValues(alpha: dark ? 0.20 : 0.11)
          : primary.withValues(alpha: dark ? 0.08 : 0.045),
      borderRadius: BorderRadius.circular(11),
      border: Border.all(
        color: active
            ? c.withValues(alpha: dark ? 0.58 : 0.44)
            : primary.withValues(alpha: dark ? 0.24 : 0.18),
        width: 0.9,
      ),
    );
  }

  Widget _pickerPill(BuildContext context, AdhanSound sound, bool dark, Color primary) {
    final displayName = sound.title.isNotEmpty ? sound.title : sound.muezzinOrLocation;

    return Tooltip(
      message: 'تغيير المؤذن (${AdhanData.allSounds.length} صوتاً)',
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () => AdhanSoundPickerDialog.show(context, isDark: dark),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: _pillDecoration(dark, primary),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.record_voice_over_rounded, size: 14.5, color: primary),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: dark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.expand_more_rounded, size: 15, color: primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _enableTogglePill(BuildContext context, bool isEnabled, bool dark, Color primary) {
    final service = AdhanService.instance;
    final activeAccent = dark ? const Color(0xFF34D399) : const Color(0xFF059669);

    return Tooltip(
      message: isEnabled ? 'إيقاف تنبيه الأذان' : 'تفعيل تنبيه الأذان',
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () async {
          if (!isEnabled) {
            final status = await service.checkPermissionsStatus();
            if (!status.isFullyGuaranteed) {
              if (context.mounted) {
                final approved = await AdhanPermissionsDialog.show(
                  context,
                  isDark: dark,
                );
                if (approved) {
                  final newStatus = await service.checkPermissionsStatus();
                  if (!newStatus.notificationsGranted) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'يرجى منح إذن الإشعارات أولاً لتفعيل تنبيه الأذان',
                            style: AppTypography.font(fontSize: 12.5, color: Colors.white),
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                    return;
                  }
                  await service.setAdhanEnabled(true);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'تم تفعيل تنبيهات الأذان بنجاح',
                          style: AppTypography.font(fontSize: 12.5, color: Colors.white),
                        ),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                }
              }
              return;
            }
            final newStatus = await service.checkPermissionsStatus();
            if (!newStatus.notificationsGranted) {
              if (context.mounted) {
                await AdhanPermissionsDialog.show(context, isDark: dark);
              }
              return;
            }
            await service.setAdhanEnabled(true);
          } else {
            await service.setAdhanEnabled(false);
          }
        },
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: _pillDecoration(dark, primary, active: isEnabled, accent: activeAccent),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isEnabled
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_outlined,
                size: 14.5,
                color: isEnabled ? activeAccent : (dark ? Colors.white54 : Colors.black45),
              ),
              const SizedBox(width: 5),
              Text(
                isEnabled ? 'الأذان مفعّل' : 'الأذان صامت',
                style: AppTypography.font(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isEnabled ? activeAccent : (dark ? Colors.white70 : Colors.black54),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stickyNotificationPill(BuildContext context, bool dark, Color primary) {
    final notifService = AppNotificationService.instance;

    return ValueListenableBuilder<bool>(
      valueListenable: notifService.isStickyEnabledNotifier,
      builder: (context, isSticky, _) {
        return Tooltip(
          message: isSticky ? 'إلغاء شريط المواقيت الدائم' : 'تثبيت المواقيت بشريط الإشعارات',
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: () async {
              if (!isSticky) {
                final granted = await notifService.checkPermissionStatus();
                if (!granted) {
                  final reqResult = await notifService.requestNotificationPermission();
                  if (!reqResult) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'يرجى منح إذن الإشعارات لتثبيت شريط المواقيت',
                            style: AppTypography.font(fontSize: 12.5, color: Colors.white),
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                    return;
                  }
                }
                await notifService.setStickyNotificationEnabled(true);
                await AdhanService.instance.refreshStickyNotification();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'تم تثبيت شريط المواقيت في الإشعارات',
                        style: AppTypography.font(fontSize: 12.5, color: Colors.white),
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              } else {
                await notifService.setStickyNotificationEnabled(false);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'تم إزالة شريط المواقيت من الإشعارات',
                        style: AppTypography.font(fontSize: 12.5, color: Colors.white),
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              }
            },
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: _pillDecoration(dark, primary, active: isSticky),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSticky ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    size: 14.5,
                    color: isSticky ? primary : (dark ? Colors.white54 : Colors.black45),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isSticky ? 'الشريط مثبّت' : 'تثبيت بالشريط',
                    style: AppTypography.font(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: isSticky
                          ? (dark ? Colors.white : primary)
                          : (dark ? Colors.white70 : Colors.black54),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _iqamaSettingsPill(BuildContext context, bool dark, Color primary) {
    final service = AdhanService.instance;

    return PopupMenuButton<String>(
      tooltip: 'تخصيص مدة الإقامة',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      color: MihrabGlass.cardFill(context),
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 32,
          child: Text(
            'مدة الإقامة بعد الأذان',
            style: AppTypography.font(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: dark ? Colors.white60 : Colors.black54,
            ),
          ),
        ),
        for (final p in ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'])
          PopupMenuItem<String>(
            value: p,
            height: 42,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(p, style: AppTypography.font(fontSize: 13, fontWeight: FontWeight.w600)),
                Text(
                  '${service.getIqamaMinutes(p)} دقيقة',
                  style: AppTypography.font(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ],
            ),
          ),
      ],
      onSelected: (prayer) => _showIqamaDurationPicker(context, prayer, dark, primary),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: _pillDecoration(dark, primary),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timelapse_rounded, size: 14.5, color: primary),
            const SizedBox(width: 5),
            Text(
              'أوقات الإقامة',
              style: AppTypography.font(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: dark ? Colors.white : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 15, color: primary),
          ],
        ),
      ),
    );
  }

  void _showIqamaDurationPicker(BuildContext context, String prayer, bool dark, Color primary) {
    final service = AdhanService.instance;
    final currentMin = service.getIqamaMinutes(prayer);

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        int selected = currentMin;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isDarkSheet = dark || Theme.of(ctx).brightness == Brightness.dark;
            final textSecondary =
                isDarkSheet ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
            return MihrabGlassSheetContainer(
              title: 'مدة إقامة صلاة $prayer',
              icon: Icons.timer_outlined,
              body: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'حدد الدقائق بين الأذان والإقامة:',
                    style: AppTypography.font(fontSize: 13, color: textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [5, 10, 15, 20, 25, 30].map((m) {
                      final isSel = selected == m;
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => setDialogState(() => selected = m),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: MihrabGlass.cardFill(ctx, highlighted: isSel),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: MihrabGlass.glowingBorder(ctx, highlighted: isSel),
                                width: isSel ? 1.4 : 1.0,
                              ),
                            ),
                            child: Text(
                              '$m دقيقة',
                              style: AppTypography.font(
                                fontSize: 12.8,
                                fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                                color: isSel
                                    ? (isDarkSheet ? Colors.white : primary)
                                    : textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    'إلغاء',
                    style: AppTypography.font(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w700,
                      color: textSecondary,
                    ),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                  ),
                  onPressed: () async {
                    await service.setIqamaMinutes(prayer, selected);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(
                    'حفظ',
                    style: AppTypography.font(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _volumePill(BuildContext context, bool dark, Color primary) {
    final service = AdhanService.instance;
    final muted = service.volume == 0.0;

    return PopupMenuButton<double>(
      tooltip: 'مستوى صوت الأذان',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      color: MihrabGlass.cardFill(context),
      itemBuilder: (ctx) => [
        PopupMenuItem<double>(
          enabled: false,
          height: 30,
          child: Text(
            'مستوى الصوت',
            style: AppTypography.font(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: dark ? Colors.white60 : Colors.black54,
            ),
          ),
        ),
        for (final v in [1.0, 0.8, 0.5, 0.3, 0.0])
          PopupMenuItem<double>(
            value: v,
            height: 38,
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: (service.volume - v).abs() < 0.05
                      ? Icon(Icons.check_rounded, size: 16, color: primary)
                      : null,
                ),
                Text(
                  v == 0.0 ? 'كتم الصوت' : '${(v * 100).toInt()}%',
                  style: AppTypography.font(fontSize: 13),
                ),
              ],
            ),
          ),
      ],
      onSelected: (vol) => service.setVolume(vol),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: _pillDecoration(dark, primary),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 14.5,
              color: muted ? (dark ? Colors.white54 : Colors.black45) : primary,
            ),
            const SizedBox(width: 5),
            Text(
              muted ? 'كتم' : '${(service.volume * 100).toInt()}%',
              style: AppTypography.font(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: dark ? Colors.white : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 15, color: primary),
          ],
        ),
      ),
    );
  }

  Widget _progressLine(Color primary) {
    final service = AdhanService.instance;

    return ValueListenableBuilder<AdhanSound?>(
      valueListenable: service.currentPlayingSoundNotifier,
      builder: (context, playing, _) {
        if (playing == null) return const SizedBox.shrink();

        return ValueListenableBuilder<Duration>(
          valueListenable: service.positionNotifier,
          builder: (context, pos, _) {
            return ValueListenableBuilder<Duration>(
              valueListenable: service.durationNotifier,
              builder: (context, dur, _) {
                final progress = dur.inMilliseconds > 0
                    ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
                    : 0.0;
                return LinearProgressIndicator(
                  value: progress,
                  minHeight: 2.5,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(primary),
                );
              },
            );
          },
        );
      },
    );
  }
}
