import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/help_videos_data.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../presentation/widgets/mihrab_responsive.dart';
import '../../services/help_state.dart';
import '../admin/widgets/admin_glass_sheets.dart';
import 'widgets/developer_chat_tab.dart';
import 'widgets/help_video_card.dart';

/// «تعلّم استخدام التطبيق»: ترويسة زجاجية متدرّجة + شريط القبة المسطحة المضيء
/// للتنقل الانسيابي بين «دليل الاستخدام» و«تواصل مع المطوّر».
class HelpCenterScreen extends StatefulWidget {
  /// 0 = الشرح والفيديوهات، 1 = التواصل مع المطوّر.
  final int initialTab;

  const HelpCenterScreen({super.key, this.initialTab = 0});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  late final PageController _pageController;
  late double _pageProgress;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTab.clamp(0, 1);
    _pageProgress = initial.toDouble();
    _pageController = PageController(initialPage: initial);
    _pageController.addListener(_onPageScroll);
    HelpState.instance.addListener(_onHelpStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => HelpState.instance.markOpened());
  }

  void _onPageScroll() {
    if (!mounted || !_pageController.hasClients) return;
    final p = _pageController.page ?? _pageController.initialPage.toDouble();
    if ((p - _pageProgress).abs() > 0.001) {
      setState(() => _pageProgress = p.clamp(0.0, 1.0));
    }
  }

  void _onHelpStateChanged() {
    if (mounted) setState(() {});
  }

  void _selectTab(int index) {
    final target = index.clamp(0, 1);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() => _pageProgress = target.toDouble());
    }
  }

  @override
  void dispose() {
    HelpState.instance.removeListener(_onHelpStateChanged);
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final unreadReplies = HelpState.instance.unreadReplyCount;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الترويسة المتدرّجة المدمجة + شريط القبة المسطحة الزجاجي الثابت في مكانه
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: Row(
                          children: [
                            if (Navigator.canPop(context)) ...[
                              AdminHeaderIconPill(
                                key: const ValueKey('helpCenterBackButton'),
                                tooltip: 'رجوع',
                                icon: Icons.arrow_back_rounded,
                                onTap: () => Navigator.of(context).pop(),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: Text(
                                'تعلّم استخدام التطبيق',
                                style: AppTypography.font(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _HelpDomeTabs(
                          pageProgress: _pageProgress,
                          unreadReplies: unreadReplies,
                          onSelect: _selectTab,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const BouncingScrollPhysics(),
              children: [
                _VideosTab(isDark: isDark),
                const DeveloperChatTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط القبة المسطحة الزجاجي المضيء الخاص بشاشة تعلّم التطبيق (دليل الاستخدام | تواصل مع المطوّر).
class _HelpDomeTabs extends StatelessWidget {
  final double pageProgress;
  final int unreadReplies;
  final ValueChanged<int> onSelect;

  const _HelpDomeTabs({
    required this.pageProgress,
    required this.unreadReplies,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    const domeRadius = BorderRadius.vertical(top: Radius.circular(24));

    final slideT = pageProgress.clamp(0.0, 1.0);
    final guideActivity = (1.0 - slideT).clamp(0.0, 1.0);
    final contactActivity = slideT.clamp(0.0, 1.0);

    final glassBase = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.78);
    final glassTinted = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.14 : 0.08),
      glassBase,
    );

    return ClipRRect(
      borderRadius: domeRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: CustomPaint(
          foregroundPainter: _HelpFlatDomePainter(
            borderColor: primary.withValues(alpha: isDark ? 0.80 : 0.72),
            glowColor: primary.withValues(alpha: isDark ? 0.34 : 0.22),
            dividerColor: primary.withValues(alpha: isDark ? 0.50 : 0.42),
            cornerRadius: 24,
          ),
          child: Container(
            key: const ValueKey('helpDomeTabs'),
            height: 50,
            decoration: BoxDecoration(
              borderRadius: domeRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  glassTinted,
                  glassTinted.withValues(alpha: isDark ? 0.45 : 0.55),
                  theme.scaffoldBackgroundColor.withValues(alpha: 0.05),
                ],
                stops: const [0.0, 0.72, 1.0],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: AlignmentDirectional(-1.0 + 2.0 * slideT, 0.0),
                  child: FractionallySizedBox(
                    widthFactor: 0.5,
                    heightFactor: 1.0,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                primary.withValues(alpha: isDark ? 0.32 : 0.20),
                                primary.withValues(alpha: isDark ? 0.13 : 0.07),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 24,
                          right: 24,
                          child: Container(
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: primary,
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(4),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.65),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _HelpDomeSegment(
                        key: const ValueKey('helpDomeTab_guide'),
                        label: 'دليل الاستخدام',
                        icon: Icons.play_circle_outline_rounded,
                        activity: guideActivity,
                        isStart: true,
                        onTap: () => onSelect(0),
                      ),
                    ),
                    const SizedBox(width: 1),
                    Expanded(
                      child: _HelpDomeSegment(
                        key: const ValueKey('helpDomeTab_contact'),
                        label: 'تواصل مع المطوّر',
                        icon: Icons.support_agent_rounded,
                        activity: contactActivity,
                        isStart: false,
                        badgeCount: unreadReplies,
                        onTap: () => onSelect(1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HelpDomeSegment extends StatelessWidget {
  final String label;
  final IconData icon;
  final double activity;
  final bool isStart;
  final int badgeCount;
  final VoidCallback onTap;

  const _HelpDomeSegment({
    super.key,
    required this.label,
    required this.icon,
    required this.activity,
    required this.isStart,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final corner = isStart
        ? const BorderRadius.only(topRight: Radius.circular(23))
        : const BorderRadius.only(topLeft: Radius.circular(23));

    final inactiveText = isDark
        ? Colors.white.withValues(alpha: 0.80)
        : AppColors.lightTextPrimary.withValues(alpha: 0.74);
    final activeText = isDark ? Colors.white : primary;
    final textColor = Color.lerp(inactiveText, activeText, activity) ?? activeText;

    final inactiveIcon = isDark ? Colors.white70 : AppColors.lightTextSecondary;
    final iconColor = Color.lerp(inactiveIcon, primary, activity) ?? primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: corner,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: iconColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 13.4,
                      fontWeight: activity >= 0.5 ? FontWeight.w800 : FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                ),
                if (badgeCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(AppRadius.rPill),
                    ),
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: AppTypography.font(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HelpFlatDomePainter extends CustomPainter {
  final Color borderColor;
  final Color glowColor;
  final Color dividerColor;
  final double cornerRadius;

  const _HelpFlatDomePainter({
    required this.borderColor,
    required this.glowColor,
    required this.dividerColor,
    required this.cornerRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = cornerRadius.clamp(0.0, size.height);
    final domePath = Path()
      ..moveTo(0.7, size.height)
      ..lineTo(0.7, r)
      ..quadraticBezierTo(0.7, 0.7, r, 0.7)
      ..lineTo(size.width - r, 0.7)
      ..quadraticBezierTo(size.width - 0.7, 0.7, size.width - 0.7, r)
      ..lineTo(size.width - 0.7, size.height);

    canvas.drawPath(
      domePath,
      Paint()
        ..color = glowColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawPath(
      domePath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );

    final midX = size.width / 2;
    canvas.drawLine(
      Offset(midX, 8),
      Offset(midX, size.height - 8),
      Paint()
        ..color = dividerColor
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(_HelpFlatDomePainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.dividerColor != dividerColor ||
      oldDelegate.cornerRadius != cornerRadius;
}

class _VideosTab extends StatelessWidget {
  final bool isDark;

  const _VideosTab({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const ValueKey('helpVideosList'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'اختر القسم الذي تريد فهمه واضغط على زر الفتح لعرض الشرح المرئي (يعمل بلا إنترنت).',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    height: 1.55,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                const _SectionHeader(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'دليل الإدارات والرتب',
                  subtitle: 'إدارة المسجد، المشايخ، أولياء الأمور، والصراف',
                ),
                MihrabResponsiveGrid(
                  maxColumns: 2,
                  twoColAt: 680,
                  horizontalGap: 14,
                  verticalGap: 2,
                  equalRowHeight: true,
                  children: [
                    for (final v in HelpVideos.admin) HelpVideoCard(video: v),
                  ],
                ),
                const SizedBox(height: 16),
                const _SectionHeader(
                  icon: Icons.mosque_outlined,
                  title: 'تعرّف على محراب',
                  subtitle: 'القرآن، الأذان، المكتبة، الأذكار، والدروس',
                ),
                MihrabResponsiveGrid(
                  maxColumns: 2,
                  twoColAt: 680,
                  horizontalGap: 14,
                  verticalGap: 2,
                  equalRowHeight: true,
                  children: [
                    for (final v in HelpVideos.general) HelpVideoCard(video: v),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primary.withValues(alpha: 0.35)),
            ),
            child: Icon(icon, color: primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.font(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.font(
                    fontSize: 12.5,
                    height: 1.4,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
