import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/data_service.dart';
import '../../../services/donation_image_service.dart';
import '../../../widgets/app_user_avatar.dart';

/// سطر تفصيل مختصر يُعرض داخل نافذة التفاصيل السفلية الزجاجية.
class MihrabSheetDetailItem {
  final IconData icon;
  final String label;
  final String value;
  final Color? iconColor;

  const MihrabSheetDetailItem({
    required this.icon,
    required this.label,
    required this.value,
    this.iconColor,
  });
}

/// الغلاف العائم الزجاجي الموحّد لجميع النوافذ السفلية في تطبيق محراب
/// (مطابق لروح نافذة فرز الكتب: حافة مضيئة، زوايا ناعمة، مقبض علوي، ومتوافق مع لوحة المفاتيح).
class MihrabGlassSheetContainer extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Color? accentColor;
  final Widget? headerTrailing;
  final bool showCloseButton;
  final Widget body;
  final List<Widget>? actions;
  final double maxHeightFactor;
  final EdgeInsetsGeometry bodyPadding;

  const MihrabGlassSheetContainer({
    super.key,
    required this.title,
    required this.body,
    this.icon,
    this.accentColor,
    this.headerTrailing,
    this.showCloseButton = true,
    this.actions,
    this.maxHeightFactor = 0.86,
    this.bodyPadding = const EdgeInsets.fromLTRB(18, 14, 18, 16),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = accentColor ?? theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final dividerColor = primary.withValues(alpha: isDark ? 0.22 : 0.14);
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 520,
              maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
            ),
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              decoration: BoxDecoration(
                color: MihrabGlass.cardFill(context, highlighted: false),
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
                  mainAxisSize: MainAxisSize.min,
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 12, 10),
                      child: Row(
                        children: [
                          if (icon != null) ...[
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: MihrabGlass.cardFill(context, tint: primary),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: primary.withValues(alpha: isDark ? 0.55 : 0.40),
                                ),
                              ),
                              child: Icon(icon, size: 18, color: primary),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          if (headerTrailing != null) headerTrailing!,
                          if (showCloseButton)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'إغلاق',
                              icon: Icon(
                                Icons.close,
                                size: 20,
                                color: textPrimary.withValues(alpha: 0.65),
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                        ],
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: bodyPadding,
                        child: body,
                      ),
                    ),
                    if (actions != null && actions!.isNotEmpty) ...[
                      Divider(height: 1, thickness: 1, color: dividerColor),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 8,
                          children: actions!,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// فتح نافذة سفلية زجاجية عائمة بالتصميم الموحّد.
Future<T?> showMihrabGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    builder: builder,
  );
}

/// نافذة تأكيد سفلية زجاجية أنيقة ومختصرة (لحذف عنصر أو إجراء حساس).
Future<bool?> showMihrabConfirmSheet({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'إلغاء',
  bool isDanger = true,
  IconData icon = Icons.delete_outline_rounded,
}) {
  return showMihrabGlassSheet<bool>(
    context: context,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final isDark = theme.brightness == Brightness.dark;
      final accent = isDanger ? Colors.redAccent : theme.colorScheme.primary;
      final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

      return MihrabGlassSheetContainer(
        title: title,
        icon: icon,
        accentColor: accent,
        body: Text(
          message,
          style: AppTypography.font(
            fontSize: 13.8,
            height: 1.55,
            color: textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(sheetCtx).pop(false),
            child: Text(
              cancelLabel,
              style: AppTypography.font(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            ),
            onPressed: () => Navigator.of(sheetCtx).pop(true),
            child: Text(
              confirmLabel,
              style: AppTypography.font(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// نافذة الباركود والتفاصيل السفلية الزجاجية (للمدير، الصراف، الشيخ، الطالب، أو رمز التسليم).
/// خالية من زر الطباعة ومن الحشو النصي، وتدعم النسخ والمشاركة النظيفة.
Future<void> showMihrabQrSheet({
  required BuildContext context,
  required String title,
  required String code,
  String? name,
  String? subtitle,
  String? profileImageUrl,
  IconData icon = Icons.qr_code_2_rounded,
  List<MihrabSheetDetailItem> details = const [],
}) {
  return showMihrabGlassSheet<void>(
    context: context,
    builder: (_) => _MihrabQrGlassSheet(
      title: title,
      code: code,
      name: name,
      subtitle: subtitle,
      profileImageUrl: profileImageUrl,
      icon: icon,
      details: details,
    ),
  );
}

class _MihrabQrGlassSheet extends StatefulWidget {
  final String title;
  final String code;
  final String? name;
  final String? subtitle;
  final String? profileImageUrl;
  final IconData icon;
  final List<MihrabSheetDetailItem> details;

  const _MihrabQrGlassSheet({
    required this.title,
    required this.code,
    this.name,
    this.subtitle,
    this.profileImageUrl,
    required this.icon,
    required this.details,
  });

  @override
  State<_MihrabQrGlassSheet> createState() => _MihrabQrGlassSheetState();
}

class _MihrabQrGlassSheetState extends State<_MihrabQrGlassSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _isSharing = false;

  String get _shareMessage {
    final buffer = StringBuffer();
    if (widget.name != null && widget.name!.trim().isNotEmpty) {
      buffer.writeln(widget.name!.trim());
    }
    if (widget.subtitle != null && widget.subtitle!.trim().isNotEmpty) {
      buffer.writeln(widget.subtitle!.trim());
    }
    buffer.write('رمز الدخول: ${widget.code}');
    return buffer.toString();
  }

  void _copyCode() {
    final primary = Theme.of(context).colorScheme.primary;
    Clipboard.setData(ClipboardData(text: widget.code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم نسخ الكود: ${widget.code}',
          style: AppTypography.font(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: primary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareQr() async {
    setState(() => _isSharing = true);
    try {
      await Clipboard.setData(ClipboardData(text: _shareMessage));
      await Future.delayed(const Duration(milliseconds: 50));
      final boundary =
          _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 3.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          final bytes = byteData.buffer.asUint8List();
          final safeCode = widget.code.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
          if (kIsWeb) {
            await Share.shareXFiles(
              [XFile.fromData(bytes, mimeType: 'image/png', name: 'qr_$safeCode.png')],
              text: _shareMessage,
            );
            return;
          }
          final dir = await getTemporaryDirectory();
          final file = File('${dir.path}${Platform.pathSeparator}qr_$safeCode.png');
          await file.writeAsBytes(bytes);
          await Share.shareXFiles(
            [XFile(file.path, mimeType: 'image/png', name: 'qr_$safeCode.png')],
            text: _shareMessage,
          );
          return;
        }
      }
      await Share.share(_shareMessage);
    } catch (_) {
      try {
        await Share.share(_shareMessage);
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final qrSize = (MediaQuery.sizeOf(context).width * 0.42).clamp(145.0, 185.0);

    return MihrabGlassSheetContainer(
      title: widget.title,
      icon: widget.icon,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RepaintBoundary(
            key: _boundaryKey,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.35 : 0.24),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.name != null && widget.name!.trim().isNotEmpty) ...[
                    if (widget.profileImageUrl != null || widget.details.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppUserAvatar(
                          name: widget.name!,
                          imageUrl: widget.profileImageUrl,
                          radius: 26,
                        ),
                      ),
                    Text(
                      widget.name!,
                      textAlign: TextAlign.center,
                      style: AppTypography.font(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ],
                  if (widget.subtitle != null && widget.subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.subtitle!,
                      textAlign: TextAlign.center,
                      style: AppTypography.font(
                        fontSize: 12.5,
                        height: 1.45,
                        color: textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
                    ),
                    child: QrImageView(
                      data: widget.code,
                      version: QrVersions.auto,
                      errorCorrectionLevel: QrErrorCorrectLevel.H,
                      size: qrSize,
                      gapless: true,
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.all(6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _copyCode,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: primary.withValues(alpha: 0.34)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.code,
                                maxLines: 1,
                                style: AppTypography.font(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  color: primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.copy_rounded, size: 15, color: primary),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.details.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  primary.withValues(alpha: isDark ? 0.08 : 0.045),
                  isDark ? AppColors.darkCard : Colors.white,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: primary.withValues(alpha: isDark ? 0.25 : 0.16)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < widget.details.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 14,
                        thickness: 0.8,
                        color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                      ),
                    Row(
                      children: [
                        Icon(
                          widget.details[i].icon,
                          size: 16,
                          color: widget.details[i].iconColor ?? primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.details[i].label,
                          style: AppTypography.font(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.details[i].value,
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _copyCode,
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(
                    'نسخ الكود',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: BorderSide(color: primary.withValues(alpha: 0.45)),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isSharing ? null : _shareQr,
                  icon: _isSharing
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.share_rounded, size: 16),
                  label: Text(
                    'مشاركة',
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// نافذة إعداد التبرع السفلية الزجاجية (شام كاش + باركود التبرع).
Future<void> showMihrabDonationSettingsSheet({
  required BuildContext context,
  required DataService data,
  required Mosque mosque,
}) {
  return showMihrabGlassSheet<void>(
    context: context,
    builder: (_) => _MihrabDonationSettingsSheet(data: data, mosque: mosque),
  );
}

class _MihrabDonationSettingsSheet extends StatefulWidget {
  final DataService data;
  final Mosque mosque;

  const _MihrabDonationSettingsSheet({
    required this.data,
    required this.mosque,
  });

  @override
  State<_MihrabDonationSettingsSheet> createState() =>
      _MihrabDonationSettingsSheetState();
}

class _MihrabDonationSettingsSheetState
    extends State<_MihrabDonationSettingsSheet> {
  late bool _isEnabled;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _numCtrl;
  late final TextEditingController _descCtrl;
  String? _imageUrl;
  Uint8List? _pickedBytes;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.mosque;
    _isEnabled = m.isDonationEnabled;
    _nameCtrl = TextEditingController(text: m.donationAccountName ?? m.name);
    _numCtrl = TextEditingController(text: m.donationAccountNumber ?? '');
    _descCtrl = TextEditingController(
      text: m.donationDescription ?? 'صدقة جارية ودعم حلقات القرآن',
    );
    _imageUrl = m.donationImageUrl;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _numCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked != null && mounted) {
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _pickedBytes = bytes);
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final resolved = await DonationImageService.resolveForSave(
      mosqueId: widget.mosque.id,
      pickedBytes: _pickedBytes,
      existingUrl: _imageUrl,
    );
    if (!mounted) return;
    if (resolved.tooLarge) {
      setState(() => _isSaving = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('حجم صورة الباركود كبير جداً؛ اختر صورة أصغر من 500 كيلوبايت.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    widget.data.updateMosqueDonationSettings(
      mosqueId: widget.mosque.id,
      isEnabled: _isEnabled,
      accountName: _nameCtrl.text.trim(),
      accountNumber: _numCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      imageUrl: resolved.url,
    );
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          resolved.usedOfflineFallback
              ? 'تم حفظ الإعدادات محلياً وسيُرفع الرابط عند توفر الاتصال'
              : 'تم حفظ إعداد التبرع',
        ),
        backgroundColor: primary,
      ),
    );
  }

  Widget _buildPreview() {
    if (_pickedBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.memory(
          _pickedBytes!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              const Center(child: Icon(Icons.broken_image_rounded, size: 28, color: Colors.grey)),
        ),
      );
    }
    if (_imageUrl != null && _imageUrl!.isNotEmpty) {
      final url = _imageUrl!;
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: url.startsWith('data:image')
            ? Image.memory(
                base64Decode(url.split(',').last),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image_rounded, size: 28, color: Colors.grey),
                ),
              )
            : (url.startsWith('http')
                ? Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(Icons.broken_image_rounded, size: 28, color: Colors.grey),
                    ),
                  )
                : (!kIsWeb
                    ? Image.file(
                        File(url),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(Icons.broken_image_rounded, size: 28, color: Colors.grey),
                        ),
                      )
                    : const Center(
                        child: Icon(Icons.qr_code_2_rounded, size: 36, color: Colors.grey),
                      ))),
      );
    }
    return const Center(
      child: Icon(Icons.qr_code_2_rounded, size: 36, color: Colors.grey),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return MihrabGlassSheetContainer(
      title: 'إعداد التبرع',
      icon: Icons.volunteer_activism_outlined,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                primary.withValues(alpha: isDark ? 0.08 : 0.05),
                isDark ? AppColors.darkCard : Colors.white,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: primary.withValues(alpha: isDark ? 0.28 : 0.18)),
            ),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              title: Text(
                'تفعيل استقبال التبرعات',
                style: AppTypography.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              value: _isEnabled,
              activeThumbColor: primary,
              onChanged: _isSaving ? null : (v) => setState(() => _isEnabled = v),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'اسم الحساب',
              hint: 'مثال: صندوق المسجد - شام كاش',
              prefixIcon: Icons.account_balance_outlined,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _numCtrl,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'رقم حساب شام كاش أو الآيبان',
              hint: 'مثال: 987654321',
              prefixIcon: Icons.numbers_rounded,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            style: AppTypography.font(fontSize: 14, color: textPrimary),
            decoration: adminInputDecoration(
              context,
              label: 'مصرف التبرع',
              hint: 'مثال: صيانة المسجد، حلقات القرآن...',
              prefixIcon: Icons.notes_rounded,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'صورة باركود التبرع',
            style: AppTypography.font(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: primary.withValues(alpha: 0.28)),
                ),
                child: _buildPreview(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      ),
                      icon: const Icon(Icons.photo_library_outlined, size: 16),
                      label: Text(
                        'اختيار صورة الباركود',
                        style: AppTypography.font(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      onPressed: _isSaving ? null : _pickImage,
                    ),
                    if (_pickedBytes != null || (_imageUrl != null && _imageUrl!.isNotEmpty))
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: Text(
                          'إزالة الصورة',
                          style: AppTypography.font(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.redAccent,
                          ),
                        ),
                        onPressed: _isSaving
                            ? null
                            : () => setState(() {
                                  _pickedBytes = null;
                                  _imageUrl = null;
                                }),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: Text(
            'إلغاء',
            style: AppTypography.font(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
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
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Text(
                  'حفظ',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
        ),
      ],
    );
  }
}

/// تنسيق حقول الإدخال الموحّد داخل نوافذ الإدارة الزجاجية.
InputDecoration adminInputDecoration(
  BuildContext context, {
  required String label,
  String? hint,
  String? errorText,
  IconData? prefixIcon,
  Color? prefixIconColor,
}) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final primary = theme.colorScheme.primary;
  final borderColor = primary.withValues(alpha: isDark ? 0.30 : 0.22);

  return InputDecoration(
    labelText: label,
    hintText: hint,
    errorText: errorText,
    labelStyle: AppTypography.font(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
    ),
    hintStyle: AppTypography.font(
      fontSize: 12.5,
      color: isDark ? Colors.white38 : Colors.black38,
    ),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 19, color: prefixIconColor ?? primary.withValues(alpha: 0.85)),
    filled: true,
    fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.88),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: borderColor, width: 1.0),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: primary, width: 1.4),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Colors.redAccent, width: 1.1),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Colors.redAccent, width: 1.4),
    ),
  );
}

/// زر زجاجي مربع (38×38) للرجوع أو الأيقونات العلوية في شاشات الإدارة (مطابق لتبويب الأذكار والمكتبة).
class AdminHeaderIconPill extends StatelessWidget {
  final String tooltip;
  final IconData? icon;
  final Widget? iconWidget;
  final VoidCallback onTap;
  final Color? iconColor;
  final bool active;
  final bool showActiveDot;

  const AdminHeaderIconPill({
    super.key,
    required this.tooltip,
    this.icon,
    this.iconWidget,
    required this.onTap,
    this.iconColor,
    this.active = false,
    this.showActiveDot = false,
  }) : assert(icon != null || iconWidget != null);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final accent = iconColor ?? primary;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, highlighted: active),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: MihrabGlass.glowingBorder(
                      context,
                      highlighted: active,
                    ),
                    width: active ? 1.6 : 1.25,
                  ),
                ),
                child: iconWidget ?? Icon(icon, size: 19, color: accent),
              ),
              if (showActiveDot)
                Positioned(
                  top: -2,
                  left: -2,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: AppColors.emeraldSuccess,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark ? AppColors.darkBg : Colors.white,
                        width: 1.5,
                      ),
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

/// زر زجاجي نصي مدمج للترويسة العلوية (مثل: «إعداد التبرع»، «+ إضافة شيخ»، «+ إضافة حلقة»، «+ إضافة طالب»).
class AdminHeaderActionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;
  final bool showActiveDot;

  const AdminHeaderActionPill({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
    this.showActiveDot = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: filled),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: filled),
              width: filled ? 1.5 : 1.25,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 17,
                color: primary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? Colors.white
                        : (filled ? primary : AppColors.lightTextPrimary),
                  ),
                ),
              ),
              if (showActiveDot) ...[
                const SizedBox(width: 6),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// ترويسة التدرج العلوي الموحّدة لأقسام إدارة المسجد (زر رجوع + عنوان + رقم العدد + شريط أزرار سفلي).
class AdminSectionHeader extends StatelessWidget {
  final String title;
  final int? count;
  final VoidCallback? onBack;
  final Widget? bottomRow;
  final Widget? extraBelow;

  const AdminSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.onBack,
    this.bottomRow,
    this.extraBelow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Container(
      decoration: MihrabGlass.pageTopGradient(context),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Row(
            children: [
              if (onBack != null) ...[
                AdminHeaderIconPill(
                  key: const ValueKey('adminSectionBackButton'),
                  tooltip: 'رجوع',
                  icon: Icons.arrow_back_rounded,
                  onTap: onBack!,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: textPrimary,
                  ),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.22 : 0.13),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.45 : 0.30),
                    ),
                  ),
                  child: Text(
                    '$count',
                    style: AppTypography.font(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (bottomRow != null) ...[
            const SizedBox(height: 12),
            bottomRow!,
          ],
          if (extraBelow != null) extraBelow!,
        ],
      ),
        ),
      ),
    );
  }
}

/// بطاقة الإدارة الزجاجية الهادئة الموحّدة (لأقسام المسجد، المشايخ، الحلقات، والطلاب).
class AdminCalmCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const AdminCalmCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.borderRadius = 18,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final base = isDark ? AppColors.darkCard : Colors.white;
    final fill = Color.alphaBlend(
      primary.withValues(alpha: isDark ? 0.08 : 0.045),
      base,
    );
    final border = primary.withValues(alpha: isDark ? 0.34 : 0.24);
    final radius = BorderRadius.circular(borderRadius);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: radius,
            border: Border.all(color: border, width: 1.05),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// زر إجراء مضغوط داخل بطاقة (تعديل / باركود / حذف / نقاط) بحجم مريح وبلا ضجيج لوني.
class AdminCardIconAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onPressed;

  const AdminCardIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.14 : 0.09),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: color.withValues(alpha: isDark ? 0.34 : 0.24),
                width: 0.9,
              ),
            ),
            child: Icon(icon, size: 17.5, color: color),
          ),
        ),
      ),
    );
  }
}
