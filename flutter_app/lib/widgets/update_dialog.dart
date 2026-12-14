import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../screens/admin/widgets/admin_glass_sheets.dart';
import '../services/app_update_service.dart';
import '../services/update/release_notes.dart';

// ─────────────────────────────────────────────
// UpdateDialog — شاشة التحديث الإلزامية (Mihrab v2)
// ─────────────────────────────────────────────

/// نافذة التحديث بالتصميم الزجاجي الموحّد (Mihrab v2):
/// - إلزامية عند الجاهزية للتثبيت (بلا زر «لاحقاً» وبلا إغلاق خارجي أو بزر الرجوع).
/// - تعرض «ما الجديد في هذا الإصدار» ببطاقات زجاجية واضحة وخط مقروء، مع طيّ
///   الإصدارات السابقة، وتثبيت زر التثبيت أسفل النافذة بلا حشو أو كلام زائد.
/// - أثناء التنزيل وحده يُسمح بـ«متابعة في الخلفية»، وبلا أزرار إيقاف أو إلغاء.
class UpdateDialog extends StatefulWidget {
  final UpdateInfo info;
  final AppUpdateService service;

  const UpdateDialog({
    super.key,
    required this.info,
    required this.service,
  });

  /// مؤشر لتفادي فتح أكثر من نافذة تحديث في نفس الوقت
  static bool isShowing = false;

  /// عرض نافذة التحديث (لا تُغلق بالنقر خارجها لإلزامية التثبيت).
  static Future<void> show(
    BuildContext context,
    UpdateInfo info,
    AppUpdateService service,
  ) async {
    // صمام أمان قاطع: لا تفتح نافذة التحديث إذا لم يكن الإصدار أحدث قطعياً من المثبت
    if (!service.isNewerVersion(info.version, AppUpdateService.currentVersion)) {
      return;
    }
    if (isShowing) return;
    isShowing = true;
    try {
      return await showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.68),
        builder: (_) => UpdateDialog(info: info, service: service),
      );
    } finally {
      isShowing = false;
    }
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  late ParsedReleaseNotes _notes;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    _notes = ParsedReleaseNotes.parse(widget.info.releaseNotes);
  }

  @override
  void didUpdateWidget(covariant UpdateDialog old) {
    super.didUpdateWidget(old);
    if (old.info.releaseNotes != widget.info.releaseNotes) {
      _notes = ParsedReleaseNotes.parse(widget.info.releaseNotes);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListenableBuilder(
        listenable: widget.service,
        builder: (context, _) {
          final service = widget.service;
          final state = service.state;
          final theme = Theme.of(context);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
          final allowBack = state == SilentUpdateState.downloading;

          return PopScope(
            canPop: allowBack,
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 20,
              ),
              child: Container(
                key: const ValueKey('updateGlassDialog'),
                constraints: BoxConstraints(
                  maxWidth: 460,
                  maxHeight: maxHeight,
                ),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: MihrabGlass.glowingBorder(context),
                    width: 1.25,
                  ),
                  boxShadow: MihrabGlass.glowShadows(context, floating: true),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context, state, isDark, primary),
                    Divider(
                      height: 1,
                      thickness: 0.9,
                      color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
                    ),
                    // الجسم وحده يُمرَّر؛ زر التثبيت أسفله ثابت دائماً
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildStatusSection(
                              context,
                              service,
                              state,
                              isDark,
                              primary,
                            ),
                            _buildWhatsNew(context, isDark, primary),
                          ],
                        ),
                      ),
                    ),
                    _buildFooter(context, service, state, isDark, primary),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ───────────────────────── الرأس الزجاجي المتدرّج ─────────────────────────

  Widget _buildHeader(
    BuildContext context,
    SilentUpdateState state,
    bool isDark,
    Color primary,
  ) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final title = switch (state) {
      SilentUpdateState.downloading => 'جارٍ تحديث محراب',
      SilentUpdateState.readyToInstall ||
      SilentUpdateState.installing =>
        'تحديث محراب جاهز للتثبيت',
      _ => 'تحديث جديد متاح لمحراب',
    };

    final headerIcon = switch (state) {
      SilentUpdateState.downloading => Icons.downloading_rounded,
      SilentUpdateState.readyToInstall ||
      SilentUpdateState.installing =>
        Icons.system_update_rounded,
      _ => Icons.new_releases_rounded,
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            primary.withValues(alpha: isDark ? 0.24 : 0.14),
            primary.withValues(alpha: isDark ? 0.06 : 0.02),
          ],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(context, tint: primary),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.55 : 0.36),
                width: 1.15,
              ),
            ),
            child: Icon(headerIcon, color: primary, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.font(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.rPill),
                        border: Border.all(
                          color: primary.withValues(
                            alpha: isDark ? 0.48 : 0.30,
                          ),
                        ),
                      ),
                      child: Text(
                        'الإصدار v${widget.info.version}',
                        textDirection: TextDirection.ltr,
                        style: AppTypography.font(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : primary,
                        ),
                      ),
                    ),
                    Text(
                      'الحالي v${AppUpdateService.currentVersion}',
                      style: AppTypography.font(
                        fontSize: 11.8,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── ما الجديد ─────────────────────────

  Widget _buildWhatsNew(BuildContext context, bool isDark, Color primary) {
    final n = _notes;
    if (n.isEmpty) return const SizedBox.shrink();

    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: primary, size: 19),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'ما الجديد في هذا الإصدار',
                style: AppTypography.font(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
        if (n.headline.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            n.headline,
            style: AppTypography.font(
              fontSize: 13.8,
              fontWeight: FontWeight.w700,
              height: 1.45,
              color: primary,
            ),
          ),
        ],
        const SizedBox(height: 11),
        if (n.current.isNotEmpty)
          for (final item in n.current) _noteCard(context, item, isDark, primary)
        else if (n.plain.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AdminCalmCard(
              borderRadius: 15,
              padding: const EdgeInsets.all(14),
              child: Text(
                n.plain,
                style: AppTypography.font(
                  fontSize: 14.5,
                  height: 1.6,
                  color: textPrimary,
                ),
              ),
            ),
          ),
        if (n.previous.isNotEmpty) _buildPrevious(context, isDark, primary),
      ],
    );
  }

  Widget _noteCard(
    BuildContext context,
    ReleaseNoteItem item,
    bool isDark,
    Color primary,
  ) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AdminCalmCard(
        borderRadius: 15,
        padding: const EdgeInsets.all(12.5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              margin: const EdgeInsets.only(top: 1),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.20 : 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.45 : 0.28),
                ),
              ),
              child: Icon(Icons.check_rounded, color: primary, size: 15),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.title.isNotEmpty)
                    Text(
                      item.title,
                      style: AppTypography.font(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                        color: textPrimary,
                      ),
                    ),
                  if (item.body.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(
                        top: item.title.isNotEmpty ? 3 : 0,
                      ),
                      child: Text(
                        item.body,
                        style: AppTypography.font(
                          fontSize: item.title.isNotEmpty ? 14 : 15,
                          fontWeight: item.title.isNotEmpty
                              ? FontWeight.w500
                              : FontWeight.w600,
                          height: 1.5,
                          color: item.title.isNotEmpty
                              ? textSecondary
                              : textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// الإصدارات السابقة مطوية بهدوء حتى لا تزاحم الجديد.
  Widget _buildPrevious(BuildContext context, bool isDark, Color primary) {
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 2),
        childrenPadding: const EdgeInsets.only(bottom: 6),
        iconColor: primary,
        collapsedIconColor: muted,
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text(
          'ومن الإصدارات السابقة (${_notes.previous.length})',
          style: AppTypography.font(
            fontSize: 13.4,
            fontWeight: FontWeight.w700,
            color: muted,
          ),
        ),
        children: [
          for (final item in _notes.previous)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '•  ',
                    style: AppTypography.font(fontSize: 13.5, color: primary),
                  ),
                  Expanded(
                    child: Text(
                      item.title.isEmpty
                          ? item.body
                          : '${item.title}: ${item.body}',
                      style: AppTypography.font(
                        fontSize: 13,
                        height: 1.5,
                        color: muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ───────────────────────── شريط الحالة ─────────────────────────

  Widget _buildStatusSection(
    BuildContext context,
    AppUpdateService service,
    SilentUpdateState state,
    bool isDark,
    Color primary,
  ) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (state == SilentUpdateState.downloading) {
      final waiting = service.isWaitingForNetwork;
      final accent = waiting
          ? (isDark ? const Color(0xFFE5B567) : const Color(0xFFB7791F))
          : primary;

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: AdminCalmCard(
          borderRadius: 15,
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      waiting
                          ? 'بانتظار الاتصال بالإنترنت…'
                          : 'جارٍ تنزيل التحديث...',
                      style: AppTypography.font(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: waiting ? accent : textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    service.formattedProgress,
                    style: AppTypography.font(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: service.downloadProgress > 0
                      ? service.downloadProgress
                      : null,
                  minHeight: 7,
                  backgroundColor: accent.withValues(
                    alpha: isDark ? 0.18 : 0.12,
                  ),
                  color: accent,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                service.formattedSize,
                style: AppTypography.font(
                  fontSize: 11.8,
                  color: textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (state == SilentUpdateState.readyToInstall &&
        service.statusMessage.contains('السماح بتثبيت')) {
      final warn =
          isDark ? const Color(0xFFE5B567) : const Color(0xFFB7791F);
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: warn.withValues(alpha: isDark ? 0.14 : 0.09),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: warn.withValues(alpha: 0.34)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: warn, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                service.statusMessage,
                style: AppTypography.font(
                  fontSize: 12.4,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                  color: textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (state == SilentUpdateState.error) {
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: isDark ? 0.16 : 0.09),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.redAccent,
              size: 19,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                service.errorMessage ?? 'تعذر تنزيل التحديث، تحقق من الاتصال.',
                style: AppTypography.font(
                  fontSize: 12.6,
                  fontWeight: FontWeight.w700,
                  height: 1.45,
                  color: Colors.redAccent,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  // ───────────────────────── الزر الإلزامي الثابت ─────────────────────────

  Widget _buildFooter(
    BuildContext context,
    AppUpdateService service,
    SilentUpdateState state,
    bool isDark,
    Color primary,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.025)
            : primary.withValues(alpha: 0.03),
        border: Border(
          top: BorderSide(
            color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
            width: 0.9,
          ),
        ),
      ),
      child: _buildActionButtons(context, service, state, primary),
    );
  }

  ButtonStyle _primaryStyle(Color primary) => ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(50),
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      );

  Widget _buildActionButtons(
    BuildContext context,
    AppUpdateService service,
    SilentUpdateState state,
    Color primary,
  ) {
    if (state == SilentUpdateState.downloading) {
      return Center(
        child: AdminHeaderActionPill(
          label: 'متابعة في الخلفية',
          icon: Icons.expand_more_rounded,
          onTap: () => Navigator.of(context).pop(),
        ),
      );
    }

    if (state == SilentUpdateState.readyToInstall ||
        state == SilentUpdateState.installing) {
      final isInstalling = state == SilentUpdateState.installing;
      return ElevatedButton.icon(
        key: const ValueKey('updateInstallNowButton'),
        onPressed: isInstalling ? null : () => service.installDownloadedUpdate(),
        icon: isInstalling
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(
                Icons.rocket_launch_rounded,
                color: Colors.white,
                size: 20,
              ),
        label: Text(
          isInstalling
              ? 'جارٍ فتح المثبّت...'
              : (_isAndroid ? 'تثبيت الآن' : 'إعادة التشغيل والتثبيت'),
          style: AppTypography.font(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        style: _primaryStyle(primary),
      );
    }

    // متاح أو تعذّر البدء — بلا زر «لاحقاً» لإلزامية التحديث
    return ElevatedButton.icon(
      key: const ValueKey('updateStartDownloadButton'),
      onPressed: () => service.startDownload(widget.info),
      icon: const Icon(Icons.download_rounded, color: Colors.white, size: 20),
      label: Text(
        state == SilentUpdateState.error ? 'إعادة المحاولة' : 'تحديث الآن',
        style: AppTypography.font(
          fontSize: 15.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
      style: _primaryStyle(primary),
    );
  }
}
