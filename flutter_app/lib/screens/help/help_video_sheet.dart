import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/help_videos_data.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import 'help_center_screen.dart';
import 'widgets/help_video_player.dart';

/// يفتح فيديو رتبة فوراً في نافذة سفلية زجاجية بالتصميم الموحّد (من بوابة التفويض).
Future<void> showHelpVideo(BuildContext context, String videoId) {
  final video = HelpVideos.byId(videoId);
  if (video == null) return Future.value();

  return showMihrabGlassSheet<void>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final isDark = theme.brightness == Brightness.dark;
      final textSecondary =
          isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      return MihrabGlassSheetContainer(
        title: video.title,
        icon: Icons.play_circle_outline_rounded,
        maxHeightFactor: 0.90,
        bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        body: LayoutBuilder(
          builder: (ctx, box) {
            const chrome = 210.0;
            final width = box.maxWidth.clamp(0.0, 380.0).toDouble();
            final availH =
                (MediaQuery.sizeOf(ctx).height * 0.90 - chrome).clamp(180.0, 620.0);
            final byHeight = (availH * video.aspectRatio).clamp(160.0, 380.0);
            final playerWidth = width < byHeight ? width : byHeight;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (video.description.trim().isNotEmpty) ...[
                  Text(
                    video.description,
                    style: AppTypography.font(
                      fontSize: 12.6,
                      height: 1.45,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Center(
                  child: Container(
                    width: playerWidth,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: MihrabGlass.glowingBorder(ctx),
                        width: 1.15,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: HelpVideoPlayer(video: video, autoplay: true),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: AdminHeaderActionPill(
                    label: 'كل الفيديوهات التعليمية',
                    icon: Icons.video_library_outlined,
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const HelpCenterScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}
