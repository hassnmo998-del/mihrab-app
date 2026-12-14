import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_file_launcher.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../widgets/app_user_avatar.dart';
import 'discover_lesson_card.dart';

/// كرت الدرس المسجّل والمشغّل الصوتي بالنظام الزجاجي المضيء الجديد.
class DiscoverArchiveCard extends StatelessWidget {
  final CommunityEvent event;
  final Mosque? mosque;
  final Sheikh? sheikh;
  final bool isCurrentActive;
  final bool isThisPlaying;
  final Duration position;
  final Duration duration;
  final double playbackRate;
  final bool canManage;
  final VoidCallback onPlayOrPause;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<int> onSeekRelative;
  final VoidCallback onCycleRate;
  final VoidCallback onStopAndClose;
  final VoidCallback onDelete;
  final ValueChanged<AppAttachmentInfo> onOpenAttachment;
  final VoidCallback onAttachFileOrLink;
  final VoidCallback onRemoveAttachment;

  const DiscoverArchiveCard({
    super.key,
    required this.event,
    required this.mosque,
    required this.sheikh,
    required this.isCurrentActive,
    required this.isThisPlaying,
    required this.position,
    required this.duration,
    required this.playbackRate,
    required this.canManage,
    required this.onPlayOrPause,
    required this.onSeek,
    required this.onSeekRelative,
    required this.onCycleRate,
    required this.onStopAndClose,
    required this.onDelete,
    required this.onOpenAttachment,
    required this.onAttachFileOrLink,
    required this.onRemoveAttachment,
  });

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0
        ? '${d.inHours.toString().padLeft(2, '0')}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final mosqueName = mosque?.name.trim() ?? '';
    final speakerLabel = LessonCardFormatting.speakerLabel(event);

    return MihrabGlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      highlighted: isCurrentActive,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── رأس الكرت ──
          Row(
            children: [
              AppUserAvatar(
                name: event.organizerName,
                imageUrl: sheikh?.profileImageUrl,
                role: 'sheikh',
                radius: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: event.title.trim(),
                            style: AppTypography.font(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                              color: isDark ? Colors.white : AppColors.lightTextPrimary,
                            ),
                          ),
                          if (mosqueName.isNotEmpty)
                            TextSpan(
                              text: ' في $mosqueName',
                              style: AppTypography.font(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                                color: isDark
                                    ? const Color(0xFF9CA3AF)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          if (speakerLabel.isNotEmpty)
                            TextSpan(
                              text: ' ($speakerLabel)',
                              style: AppTypography.font(
                                fontSize: 12.6,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                                color: primary,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (event.hasAudio) ...[
                          Icon(Icons.headphones_rounded, size: 14, color: primary),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          DateFormat('yyyy/MM/dd').format(event.eventDateTime),
                          style: AppTypography.font(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (event.hasAudio) ...[
                const SizedBox(width: 8),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onPlayOrPause,
                    customBorder: const CircleBorder(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            primary,
                            Color.alphaBlend(Colors.black.withValues(alpha: 0.18), primary),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: isThisPlaying ? 0.45 : 0.25),
                            blurRadius: isThisPlaying ? 12 : 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        isThisPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                ),
              ],
              if (canManage) ...[
                const SizedBox(width: 2),
                IconButton(
                  tooltip: 'حذف من الدروس المسجلة',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Colors.redAccent),
                  onPressed: onDelete,
                ),
              ],
            ],
          ),

          // ── المشغّل الصوتي الزجاجي (يظهر عند اختيار هذا الدرس للتشغيل) ──
          if (isCurrentActive) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.48 : 0.35),
                  width: 1.1,
                ),
              ),
              child: Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                      trackHeight: 4,
                      activeTrackColor: primary,
                      thumbColor: primary,
                      inactiveTrackColor: primary.withValues(alpha: 0.22),
                    ),
                    child: Slider(
                      value: position.inMilliseconds
                          .clamp(0, duration.inMilliseconds > 0 ? duration.inMilliseconds : 1)
                          .toDouble(),
                      max: (duration.inMilliseconds > 0 ? duration.inMilliseconds : 1).toDouble(),
                      onChanged: (val) => onSeek(Duration(milliseconds: val.toInt())),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatDuration(position),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                          ),
                        ),
                        Text(
                          duration.inSeconds > 0 ? _formatDuration(duration) : '00:00',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontFamily: 'monospace',
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'ترجيع 10 ثوانٍ',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.replay_10_rounded, color: primary, size: 22),
                        onPressed: () => onSeekRelative(-10),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'تقديم 10 ثوانٍ',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.forward_10_rounded, color: primary, size: 22),
                        onPressed: () => onSeekRelative(10),
                      ),
                      const SizedBox(width: 12),
                      InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.rPill),
                        onTap: onCycleRate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: isDark ? 0.26 : 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.rPill),
                            border: Border.all(color: primary.withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            '${playbackRate}x',
                            style: AppTypography.font(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        tooltip: 'إغلاق المشغل',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: isDark ? Colors.white70 : Colors.black54,
                        ),
                        onPressed: onStopAndClose,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          // ── مرفق الدرس (فيديو / PDF / ملف / رابط) ──
          if (event.hasVideo) ...[
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final attInfo = AppFileLauncher.getAttachmentInfo(event.videoRecordUrl!);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: attInfo.primaryColor.withValues(alpha: isDark ? 0.16 : 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: attInfo.primaryColor.withValues(alpha: 0.38),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: attInfo.primaryColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(attInfo.icon, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              attInfo.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: isDark ? Colors.white : AppColors.lightTextPrimary,
                              ),
                            ),
                            Text(
                              attInfo.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 11,
                                color: isDark ? Colors.white70 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: attInfo.primaryColor,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.play_arrow_rounded, size: 16),
                        label: Text(
                          attInfo.actionLabel,
                          style: AppTypography.font(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        onPressed: () => onOpenAttachment(attInfo),
                      ),
                      if (canManage) ...[
                        const SizedBox(width: 2),
                        PopupMenuButton<String>(
                          color: isDark ? AppColors.darkCard : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: primary.withValues(alpha: isDark ? 0.34 : 0.22),
                            ),
                          ),
                          icon: Icon(
                            Icons.more_vert_rounded,
                            size: 18,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                          onSelected: (val) {
                            if (val == 'edit') {
                              onAttachFileOrLink();
                            } else if (val == 'delete') {
                              onRemoveAttachment();
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_rounded, size: 18, color: primary),
                                  const SizedBox(width: 8),
                                  Text(
                                    'استبدال الملف / الرابط',
                                    style: AppTypography.font(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? Colors.white : AppColors.lightTextPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                                  const SizedBox(width: 8),
                                  Text(
                                    'إزالة المرفق',
                                    style: AppTypography.font(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ] else if (canManage) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: primary,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.attach_file_rounded, size: 17),
                label: Text(
                  'إرفاق ملف أو رابط',
                  style: AppTypography.font(fontSize: 12, fontWeight: FontWeight.bold, color: primary),
                ),
                onPressed: onAttachFileOrLink,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
