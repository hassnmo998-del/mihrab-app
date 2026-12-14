import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/app_theme.dart';
import '../models/models.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../screens/admin/widgets/admin_glass_sheets.dart';

/// نافذة المسح الشاملة للباركود (الصراف، الفعاليات، الأقسام) بالتصميم الزجاجي الموحّد.
class UniversalQrScannerDialog extends StatefulWidget {
  final String title;
  final String hintText;
  final Function(String code) onCodeScanned;

  const UniversalQrScannerDialog({
    super.key,
    required this.title,
    this.hintText = 'وجّه الكاميرا نحو رمز الاستجابة السريعة (QR)',
    required this.onCodeScanned,
  });

  @override
  State<UniversalQrScannerDialog> createState() =>
      _UniversalQrScannerDialogState();
}

class _UniversalQrScannerDialogState extends State<UniversalQrScannerDialog> {
  MobileScannerController? _scannerController;
  final TextEditingController _manualCtrl = TextEditingController();
  bool _hasScanned = false;
  bool _showManual = false;
  bool _torchOn = false;

  bool get _isCameraSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (_isCameraSupported) {
      _scannerController = MobileScannerController(
        formats: [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.normal,
      );
    } else {
      _showManual = true;
    }
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    final ctrl = _scannerController;
    if (ctrl == null) return;
    try {
      await ctrl.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {}
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned) return;
    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue;
      if (code != null && code.trim().isNotEmpty) {
        _hasScanned = true;
        widget.onCodeScanned(code.trim());
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.22 : 0.14);

    final mediaQuery = MediaQuery.of(context);
    final availableHeight =
        mediaQuery.size.height - mediaQuery.viewInsets.bottom - 36;
    final maxDialogHeight = availableHeight.clamp(340.0, 560.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Container(
        key: const ValueKey('universalQrScannerGlassDialog'),
        constraints: BoxConstraints(maxWidth: 420, maxHeight: maxDialogHeight),
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context),
          borderRadius: BorderRadius.circular(24),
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
            // الترويسة الزجاجية
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: MihrabGlass.cardFill(context, tint: primary),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: primary.withValues(alpha: isDark ? 0.50 : 0.34),
                      ),
                    ),
                    child: Icon(
                      Icons.qr_code_scanner_rounded,
                      color: primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.font(
                        fontSize: 15.2,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  AdminCardIconAction(
                    icon: Icons.close_rounded,
                    tooltip: 'إغلاق',
                    color: textSecondary,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            Divider(height: 1, thickness: 0.9, color: hairline),

            if (widget.hintText.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Text(
                  widget.hintText,
                  style: AppTypography.font(
                    fontSize: 12.2,
                    height: 1.4,
                    color: textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

            if (!_showManual &&
                _isCameraSupported &&
                _scannerController != null) ...[
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                  child: SizedBox(
                    height: 300,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          ExcludeSemantics(
                            child: MobileScanner(
                              controller: _scannerController!,
                              onDetect: _onDetect,
                            ),
                          ),
                          IgnorePointer(
                            child: CustomPaint(
                              size: const Size(210, 210),
                              painter: _UniversalViewfinderPainter(
                                color: primary,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Material(
                              color: Colors.black.withValues(alpha: 0.50),
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: _toggleTorch,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _torchOn
                                          ? primary
                                          : Colors.white.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Icon(
                                    _torchOn
                                        ? Icons.flash_on_rounded
                                        : Icons.flash_off_rounded,
                                    size: 19,
                                    color: _torchOn ? primary : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                child: Center(
                  child: AdminHeaderActionPill(
                    label: 'أو الإدخال اليدوي للرمز',
                    icon: Icons.keyboard_rounded,
                    onTap: () => setState(() => _showManual = true),
                  ),
                ),
              ),
            ] else ...[
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _manualCtrl,
                        textCapitalization: TextCapitalization.characters,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.center,
                        style: AppTypography.font(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                          color: textPrimary,
                        ),
                        decoration: adminInputDecoration(
                          context,
                          label: 'رمز الكود المعلق أو القسيمة',
                          hint: 'مثال: VCH-1234 أو WM-XXXX',
                          prefixIcon: Icons.pin_outlined,
                        ),
                        onSubmitted: (v) {
                          final c = v.trim();
                          if (c.isNotEmpty) widget.onCodeScanned(c);
                        },
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          elevation: 0,
                        ),
                        onPressed: () {
                          final c = _manualCtrl.text.trim();
                          if (c.isNotEmpty) {
                            widget.onCodeScanned(c);
                          }
                        },
                        child: Text(
                          'تأكيد الرمز',
                          style: AppTypography.font(
                            fontSize: 13.8,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (_isCameraSupported) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: AdminHeaderActionPill(
                            label: 'العودة لمسح الكاميرا',
                            icon: Icons.camera_alt_rounded,
                            onTap: () => setState(() => _showManual = false),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _UniversalViewfinderPainter extends CustomPainter {
  final Color color;

  const _UniversalViewfinderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final borderPaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)),
      borderPaint,
    );

    final cornerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    const len = 28.0;
    const r = 20.0;
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, len)
      ..moveTo(w, h - len)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(w - len, h)
      ..moveTo(len, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, h - len);

    canvas.drawPath(path, cornerPaint);
  }

  @override
  bool shouldRepaint(covariant _UniversalViewfinderPainter oldDelegate) =>
      oldDelegate.color != color;
}

class StudentRedemptionQrDialog extends StatelessWidget {
  final Student student;
  final Reward reward;

  const StudentRedemptionQrDialog({
    super.key,
    required this.student,
    required this.reward,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final qrSize = (screenWidth * 0.42).clamp(130.0, 180.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 390,
          maxHeight: screenHeight * 0.88,
        ),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: MihrabGlass.glowingBorder(context),
            width: 1.25,
          ),
          boxShadow: MihrabGlass.glowShadows(context, floating: true),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: primary),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.50 : 0.34),
                  ),
                ),
                child: Icon(
                  Icons.qr_code_scanner_rounded,
                  color: primary,
                  size: 28,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'أبرز هويتك للصراف',
                style: AppTypography.font(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'يرجى التوجه لصراف المسجد ومسح الكود الخاص بك لاستلام جائزة (${reward.title})',
                style: AppTypography.font(
                  fontSize: 12.2,
                  height: 1.45,
                  color: textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: primary.withValues(alpha: 0.22)),
                ),
                child: QrImageView(
                  data: student.code,
                  version: QrVersions.auto,
                  size: qrSize,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.045)
                      : primary.withValues(alpha: 0.045),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'اسم الطالب:',
                          style: AppTypography.font(
                            fontSize: 12.2,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            student.fullName,
                            textAlign: TextAlign.end,
                            style: AppTypography.font(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'كود الطالب:',
                          style: AppTypography.font(
                            fontSize: 12.2,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          student.code,
                          textDirection: TextDirection.ltr,
                          style: AppTypography.font(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'إغلاق',
                    style: AppTypography.font(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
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

class RewardVoucherQrDialog extends StatelessWidget {
  final RewardRedemption redemption;

  const RewardVoucherQrDialog({super.key, required this.redemption});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final qrSize = (screenWidth * 0.42).clamp(130.0, 180.0);

    final boundaryKey = GlobalKey();

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 390,
          maxHeight: screenHeight * 0.88,
        ),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: MihrabGlass.glowingBorder(context),
            width: 1.25,
          ),
          boxShadow: MihrabGlass.glowShadows(context, floating: true),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                key: boundaryKey,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: primary.withValues(alpha: 0.30),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.card_giftcard_rounded,
                          color: primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'باركود قسيمة الجائزة للصراف',
                        style: AppTypography.font(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'أبرز هذا الباركود لصراف المسجد المعتمد لاستلام جائزتك فوراً',
                        style: AppTypography.font(
                          fontSize: 12,
                          height: 1.4,
                          color: textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.20),
                          ),
                        ),
                        child: QrImageView(
                          data: redemption.redemptionCode,
                          version: QrVersions.auto,
                          size: qrSize,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'الجائزة:',
                                  style: AppTypography.font(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    redemption.rewardTitle,
                                    textAlign: TextAlign.end,
                                    style: AppTypography.font(
                                      fontSize: 13.2,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'رمز القسيمة:',
                                  style: AppTypography.font(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  redemption.redemptionCode,
                                  textDirection: TextDirection.ltr,
                                  style: AppTypography.font(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'النقاط المصروفة:',
                                  style: AppTypography.font(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${redemption.pointsSpent} نقطة',
                                  style: AppTypography.font(
                                    fontSize: 13.2,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.goldDark,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              UnifiedQrActionsRow(
                code: redemption.redemptionCode,
                shareTitle: 'قسيمة استلام: ${redemption.rewardTitle}',
                shareBody:
                    'قسيمة جائزة معتمدة عبر منصة محراب\nالجائزة: ${redemption.rewardTitle}\nالنقاط المخصومة: ${redemption.pointsSpent} نقطة',
                primaryColor: primary,
                boundaryKey: boundaryKey,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'إغلاق',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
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

class SectionQrCodeDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final String code;
  final IconData icon;
  final Color? primaryColor;

  const SectionQrCodeDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.code,
    required this.icon,
    this.primaryColor,
  });

  @override
  State<SectionQrCodeDialog> createState() => _SectionQrCodeDialogState();
}

class _SectionQrCodeDialogState extends State<SectionQrCodeDialog> {
  final GlobalKey _boundaryKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final effectiveColor = widget.primaryColor ?? theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final qrSize = (screenWidth * 0.44).clamp(135.0, 185.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 400,
          maxHeight: screenHeight * 0.88,
        ),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: MihrabGlass.glowingBorder(context),
            width: 1.25,
          ),
          boxShadow: MihrabGlass.glowShadows(context, floating: true),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                key: _boundaryKey,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: effectiveColor.withValues(alpha: 0.30),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: effectiveColor.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.icon,
                          color: effectiveColor,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.title,
                        style: AppTypography.font(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle,
                        style: AppTypography.font(
                          fontSize: 12,
                          height: 1.4,
                          color: textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: effectiveColor.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            QrImageView(
                              data: widget.code,
                              version: QrVersions.auto,
                              errorCorrectionLevel: QrErrorCorrectLevel.H,
                              size: qrSize,
                              backgroundColor: Colors.white,
                              padding: const EdgeInsets.all(6),
                            ),
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: effectiveColor,
                                  width: 2.2,
                                ),
                              ),
                              child: Icon(
                                widget.icon,
                                color: effectiveColor,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: effectiveColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(AppRadius.rPill),
                        ),
                        child: Text(
                          widget.code,
                          textDirection: TextDirection.ltr,
                          style: AppTypography.font(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: effectiveColor,
                            letterSpacing: 1.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              UnifiedQrActionsRow(
                code: widget.code,
                shareTitle: widget.title,
                shareBody: '${widget.title}\n${widget.subtitle}',
                primaryColor: effectiveColor,
                boundaryKey: _boundaryKey,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'إغلاق',
                  style: AppTypography.font(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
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

class UnifiedQrActionsRow extends StatefulWidget {
  final String code;
  final String shareTitle;
  final String shareBody;
  final Color? primaryColor;
  final VoidCallback? onPrint;
  final GlobalKey? boundaryKey;

  const UnifiedQrActionsRow({
    super.key,
    required this.code,
    required this.shareTitle,
    required this.shareBody,
    this.primaryColor,
    this.onPrint,
    this.boundaryKey,
  });

  @override
  State<UnifiedQrActionsRow> createState() => _UnifiedQrActionsRowState();
}

class _UnifiedQrActionsRowState extends State<UnifiedQrActionsRow> {
  bool _isCapturing = false;

  void _copy(BuildContext context) {
    final effectiveColor =
        widget.primaryColor ?? Theme.of(context).colorScheme.primary;
    Clipboard.setData(ClipboardData(text: widget.code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم نسخ الرمز بنجاح: ${widget.code}',
          style: AppTypography.buttonText(),
        ),
        backgroundColor: effectiveColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _share() async {
    final effectiveColor =
        widget.primaryColor ?? Theme.of(context).colorScheme.primary;
    final fullText =
        '${widget.shareBody}\n\nرمز الكود المباشر: ${widget.code}\n(يمكن مسح رمز الـ QR أو إدخال الكود أعلاه مباشرة في المنصة)';

    await Clipboard.setData(ClipboardData(text: fullText));

    if (widget.boundaryKey != null) {
      setState(() => _isCapturing = true);
      try {
        await Future.delayed(const Duration(milliseconds: 60));
        RenderRepaintBoundary? boundary = widget.boundaryKey!.currentContext
            ?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary == null) {
          await Future.delayed(const Duration(milliseconds: 60));
          boundary = widget.boundaryKey!.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
        }
        if (boundary != null) {
          if (boundary.debugNeedsPaint) {
            await Future.delayed(const Duration(milliseconds: 60));
          }
          final image = await boundary.toImage(pixelRatio: 3.0);
          final byteData = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (byteData != null) {
            final safeCode =
                widget.code.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
            if (kIsWeb) {
              await Share.shareXFiles(
                [
                  XFile.fromData(
                    byteData.buffer.asUint8List(),
                    mimeType: 'image/png',
                    name: 'qr_card_$safeCode.png',
                  ),
                ],
                text: fullText,
              );
              return;
            }

            Directory? targetDir;
            try {
              if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
                targetDir = await getDownloadsDirectory();
              }
            } catch (_) {}
            targetDir ??= await getApplicationDocumentsDirectory();

            final sep = Platform.isWindows ? '\\' : '/';
            final timestamp = DateTime.now().millisecondsSinceEpoch;
            var fullPath =
                '${targetDir.path}$sep' 'qr_card_${safeCode}_$timestamp.png';
            if (Platform.isWindows) {
              fullPath = fullPath.replaceAll('/', '\\');
            }

            final file = File(fullPath);
            await file.writeAsBytes(byteData.buffer.asUint8List());

            final sharePath = Platform.isWindows
                ? file.path.replaceAll('/', '\\')
                : file.path;
            await Share.shareXFiles(
              [
                XFile(
                  sharePath,
                  mimeType: 'image/png',
                  name: 'qr_card_$safeCode.png',
                ),
              ],
              text: fullText,
            );

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'تم نسخ نص الرمز وحفظ بطاقة الـ QR بنجاح: $sharePath',
                    style: AppTypography.buttonText(),
                  ),
                  backgroundColor: effectiveColor,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 4),
                ),
              );
            }
            return;
          }
        }
      } catch (e) {
        debugPrint('Error sharing QR card: $e');
      } finally {
        if (mounted) setState(() => _isCapturing = false);
      }
    }

    await Share.share(fullText);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('تم نسخ نص الرمز وكود الدخول إلى الحافظة بنجاح'),
          backgroundColor: effectiveColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _saveOrPrint(BuildContext context) async {
    final effectiveColor =
        widget.primaryColor ?? Theme.of(context).colorScheme.primary;
    if (widget.onPrint != null) {
      widget.onPrint!();
    } else {
      if (widget.boundaryKey != null) {
        try {
          await Future.delayed(const Duration(milliseconds: 60));
          RenderRepaintBoundary? boundary = widget.boundaryKey!.currentContext
              ?.findRenderObject() as RenderRepaintBoundary?;
          if (boundary == null) {
            await Future.delayed(const Duration(milliseconds: 60));
            boundary = widget.boundaryKey!.currentContext?.findRenderObject()
                as RenderRepaintBoundary?;
          }
          if (boundary != null) {
            if (boundary.debugNeedsPaint) {
              await Future.delayed(const Duration(milliseconds: 60));
            }
            final image = await boundary.toImage(pixelRatio: 3.0);
            final byteData = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (byteData != null) {
              final safeCode =
                  widget.code.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
              if (kIsWeb) {
                await Share.shareXFiles([
                  XFile.fromData(
                    byteData.buffer.asUint8List(),
                    mimeType: 'image/png',
                    name: 'qr_card_${safeCode}_print.png',
                  ),
                ]);
                return;
              }

              Directory? targetDir;
              try {
                if (Platform.isWindows ||
                    Platform.isMacOS ||
                    Platform.isLinux) {
                  targetDir = await getDownloadsDirectory();
                }
              } catch (_) {}
              targetDir ??= await getApplicationDocumentsDirectory();

              final sep = Platform.isWindows ? '\\' : '/';
              final timestamp = DateTime.now().millisecondsSinceEpoch;
              var fullPath = '${targetDir.path}$sep'
                  'qr_card_${safeCode}_print_$timestamp.png';
              if (Platform.isWindows) {
                fullPath = fullPath.replaceAll('/', '\\');
              }

              final file = File(fullPath);
              await file.writeAsBytes(byteData.buffer.asUint8List());

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'تم حفظ صورة الرمز للطباعة بجودة عالية في التنزيلات: $fullPath',
                      style: AppTypography.buttonText(),
                    ),
                    backgroundColor: effectiveColor,
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 4),
                  ),
                );
              }
              return;
            }
          }
        } catch (e) {
          debugPrint('Error saving QR print: $e');
        }
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم تجهيز البطاقة والكود للطباعة أو الحفظ: ${widget.code}',
              style: AppTypography.buttonText(),
            ),
            backgroundColor: effectiveColor,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        AdminHeaderActionPill(
          label: 'نسخ',
          icon: Icons.copy_rounded,
          onTap: () => _copy(context),
        ),
        AdminHeaderActionPill(
          label: _isCapturing ? 'جارٍ التجهيز...' : 'مشاركة',
          icon: Icons.share_rounded,
          filled: true,
          onTap: _isCapturing ? () {} : _share,
        ),
        if (widget.onPrint != null)
          AdminHeaderActionPill(
            label: 'طباعة',
            icon: Icons.print_rounded,
            onTap: () => _saveOrPrint(context),
          ),
      ],
    );
  }
}
