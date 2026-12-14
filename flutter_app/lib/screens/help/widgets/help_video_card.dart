import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/help_videos_data.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import 'help_video_player.dart';

/// بطاقة شرح تعليمي مطوية افتراضياً:
/// تعرض من الخارج عنواناً واضحاً بلا كلام تسويقي وشرحاً مفيداً يبيّن محتوى الكرت
/// مع زر فتح/طي ظاهر؛ وعند فتحها يظهر مشغّل الفيديو بالداخل.
class HelpVideoCard extends StatefulWidget {
  final HelpVideo video;

  const HelpVideoCard({super.key, required this.video});

  @override
  State<HelpVideoCard> createState() => _HelpVideoCardState();
}

class _HelpVideoCardState extends State<HelpVideoCard> {
  bool _expanded = false;

  void _toggle() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final video = widget.video;

    return MihrabGlassCard(
      key: ValueKey('helpCard_${video.id}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.zero,
      borderRadius: 20,
      highlighted: _expanded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('helpCardToggle_${video.id}'),
            onTap: _toggle,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          video.title,
                          style: AppTypography.font(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            height: 1.3,
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.rPill),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.35),
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.schedule_rounded, size: 13, color: primary),
                            const SizedBox(width: 4),
                            Text(
                              video.durationLabel,
                              style: AppTypography.font(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    video.description,
                    style: AppTypography.font(
                      fontSize: 13.5,
                      height: 1.55,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.84)
                          : AppColors.lightTextPrimary.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _expanded
                              ? primary
                              : primary.withValues(alpha: isDark ? 0.20 : 0.11),
                          borderRadius: BorderRadius.circular(AppRadius.rPill),
                          border: Border.all(
                            color: primary.withValues(alpha: _expanded ? 1.0 : 0.45),
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _expanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.play_circle_outline_rounded,
                              size: 17,
                              color: _expanded ? Colors.white : primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _expanded ? 'طيّ الفيديو' : 'فتح الشرح المرئي',
                              style: AppTypography.font(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: _expanded ? Colors.white : primary,
                              ),
                            ),
                            if (!_expanded) ...[
                              const SizedBox(width: 2),
                              Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: primary),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      children: [
                        Divider(
                          height: 1,
                          color: primary.withValues(alpha: 0.25),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: HelpVideoPlayer(video: video),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
