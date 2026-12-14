import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/access_code_generator.dart';
import '../models/models.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../screens/admin/widgets/admin_glass_sheets.dart';
import '../screens/admin/widgets/new_mosque_registration_form.dart';
import '../screens/admin/widgets/women_branch_setup_dialog.dart';
import '../services/data_service.dart';

/// نافذة الدخول عبر الكود أو مسح الباركود بالتصميم الزجاجي الموحّد (Mihrab v2).
class CodeScannerDialog extends StatefulWidget {
  /// بطاقة «القسم النسائي» في بوابة التفويض: تقبل رمز التسليم (WMV-) وحده.
  static const String womenBranchTarget = 'women_branch';

  final Function(ActiveSession) onSessionUnlocked;

  /// الصفة التي فُتح الماسح لأجلها؛ كود صفة أخرى يُرفض. null يقبل أي كود.
  final String? targetRole;

  const CodeScannerDialog({
    super.key,
    required this.onSessionUnlocked,
    this.targetRole,
  });

  @override
  State<CodeScannerDialog> createState() => _CodeScannerDialogState();
}

class _CodeScannerDialogState extends State<CodeScannerDialog> {
  MobileScannerController? _scannerController;
  final TextEditingController _codeController = TextEditingController();
  int _tabIndex = 0; // 0 = يدوي، 1 = كاميرا
  bool _torchOn = false;
  bool _isLoading = false;
  bool _isProcessing = false; // منع المسح المتكرر
  String? _errorMessage;

  bool get _isCameraSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get _forWomenBranch =>
      widget.targetRole == CodeScannerDialog.womenBranchTarget;

  static const Map<String, String> _roleNames = {
    'mosque_admin': 'إدارة المسجد',
    'sheikh': 'الشيخ المحفظ',
    'student': 'الطالب وولي الأمر',
    'cashier': 'صراف الجوائز',
  };

  void _reject(String message) {
    setState(() {
      _isLoading = false;
      _isProcessing = false;
      _errorMessage = message;
    });
  }

  @override
  void initState() {
    super.initState();
    if (_isCameraSupported) {
      _scannerController = MobileScannerController(
        formats: [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.normal,
      );
    }
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _codeController.dispose();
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

  Future<void> _submitCode(String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty) {
      setState(() => _errorMessage = 'يرجى إدخال كود الدخول');
      return;
    }

    // ⛔ منع استدعاءات متزامنة (الكاميرا تكتشف الـ QR عشرات المرات في الثانية)
    if (_isProcessing) return;
    if (!mounted) return;
    setState(() {
      _isProcessing = true;
      _isLoading = true;
      _errorMessage = null;
    });

    debugPrint('QR scanned raw: "$code" -> clean: "$clean"');

    // رمز إنشاء القسم النسائي لا يمنح جلسة على مسجد الرجال؛ يفتح نافذة إنشاء
    // إدارة نسائية مستقلة بكودها الخاص. هذا هو المنفذ الوحيد لوجود قسم نسائي.
    final offer = await DataService().inspectWomenProvisionToken(clean);
    if (!mounted) return;
    if (offer != null && widget.targetRole != null && !_forWomenBranch) {
      _reject(
        'هذا رمز تسليم القسم النسائي. امسحيه من بطاقة «القسم النسائي» في بوابة الإدارة والتفويض.',
      );
      return;
    }
    if (offer != null) {
      setState(() {
        _isLoading = false;
        _isProcessing = false;
      });
      Navigator.pop(context);
      showDialog(
        context: context,
        builder: (_) => WomenBranchSetupDialog(
          offer: offer,
          onProvisioned: () {
            final session = DataService().getSessionForRole('mosque_admin');
            if (session != null) widget.onSessionUnlocked(session);
          },
        ),
      );
      return;
    }

    if (AccessCodeGenerator.isWomenProvisionToken(clean) ||
        AccessCodeGenerator.isLegacyWomenCode(clean)) {
      setState(() {
        _isLoading = false;
        _isProcessing = false;
        _errorMessage =
            'رمز القسم النسائي غير صالح أو مستخدم مسبقاً. اطلبي رمز تسليم جديداً من إدارة المسجد.';
      });
      return;
    }

    if (_forWomenBranch) {
      _reject(
        'هذا المكان يقبل رمز القسم النسائي فقط (يبدأ بـ WMV-). تصدره إدارة المسجد نفسه من لوحة الإدارة.',
      );
      return;
    }

    // باركود المشرف العام لتسجيل جامع جديد
    if (AccessCodeGenerator.isRegistrationToken(clean)) {
      await _openMosqueRegistration(clean);
      return;
    }

    final session = await DataService().verifyCode(clean);
    debugPrint('verifyCode result: ${session?.role} / ${session?.name}');
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _isProcessing = false;
    });

    if (session != null) {
      if (widget.targetRole != null && session.role != widget.targetRole) {
        setState(() {
          _errorMessage =
              'هذا الكود مخصص لـ (${session.roleLabel}) وليس لـ (${_roleNames[widget.targetRole] ?? widget.targetRole}).';
        });
        return;
      }
      final primary = Theme.of(context).colorScheme.primary;
      DataService().setRoleSession(session);
      DataService().syncWithSupabase().catchError((_) {});
      Navigator.pop(context);
      widget.onSessionUnlocked(session);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            session.role == 'student'
                ? 'تم ربط ملف الطالب بنجاح: ${session.name}'
                : 'تم تسجيل الدخول بنجاح: ${session.name} (${session.roleLabel})',
            style: AppTypography.buttonText(),
          ),
          backgroundColor: primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() {
        _errorMessage =
            'الكود غير صحيح أو لم يتم العثور على صاحب هذا الرمز في المنظومة';
      });
    }
  }

  Future<void> _openMosqueRegistration(String token) async {
    final check = await DataService().checkRegistrationToken(token);
    if (!mounted) return;

    if (check != RegistrationTokenCheck.valid) {
      setState(() {
        _isLoading = false;
        _isProcessing = false;
        _errorMessage = switch (check) {
          RegistrationTokenCheck.alreadyUsed =>
            'باركود التسجيل هذا استُخدم مسبقاً لتسجيل جامع آخر. اطلب باركوداً جديداً من المشرف العام.',
          RegistrationTokenCheck.unreachable =>
            'تعذّر الوصول للسحابة للتحقق من باركود التسجيل — تأكد من اتصال الجهاز بالإنترنت',
          _ =>
            'باركود التسجيل غير موجود أو حذفه المشرف العام. اطلب باركوداً جديداً.',
        };
      });
      return;
    }

    final navigator = Navigator.of(context);
    final onSessionUnlocked = widget.onSessionUnlocked;
    navigator.pop();

    final result = await navigator.push<(Mosque, ActiveSession)>(
      MaterialPageRoute(
        builder: (_) => NewMosqueRegistrationScreen(token: token),
      ),
    );
    if (result == null) return;

    final (mosque, session) = result;
    onSessionUnlocked(session);
    if (navigator.mounted) {
      showMosqueRegisteredFeedback(navigator.context, mosque);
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
        key: const ValueKey('codeScannerGlassDialog'),
        constraints: BoxConstraints(maxWidth: 440, maxHeight: maxDialogHeight),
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
            // الترويسة الزجاجية الموحّدة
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
                      _forWomenBranch
                          ? 'رمز القسم النسائي'
                          : 'الدخول عبر الكود أو بطاقة الـ QR',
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

            // مفتاح التبديل الزجاجي بين الإدخال اليدوي والكاميرا
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: hairline),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ScannerModeTab(
                        label: 'إدخال الكود يدوياً',
                        icon: Icons.keyboard_rounded,
                        selected: _tabIndex == 0,
                        onTap: () => setState(() => _tabIndex = 0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _ScannerModeTab(
                        label: 'مسح الباركود بالكاميرا',
                        icon: Icons.camera_alt_rounded,
                        selected: _tabIndex == 1,
                        onTap: () => setState(() => _tabIndex = 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // المحتوى
            Flexible(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _tabIndex == 0
                    ? _buildManualTab(
                        context,
                        isDark: isDark,
                        primary: primary,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      )
                    : _buildCameraTab(
                        context,
                        isDark: isDark,
                        primary: primary,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualTab(
    BuildContext context, {
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return SingleChildScrollView(
      key: const ValueKey('scannerManualView'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _codeController,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: AppTypography.font(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
              color: textPrimary,
            ),
            decoration: adminInputDecoration(
              context,
              label: _forWomenBranch
                  ? 'أدخلي رمز القسم النسائي'
                  : 'أدخل كود الاعتماد الممنوح لك',
              hint: _forWomenBranch
                  ? 'مثال: WMV-AB12CD34'
                  : 'مثال: MSQ-1234 أو SHK-5678 أو STD-9012',
              prefixIcon: Icons.vpn_key_outlined,
            ).copyWith(
              suffixIcon: IconButton(
                icon: Icon(
                  Icons.clear_rounded,
                  size: 18,
                  color: textSecondary,
                ),
                onPressed: () {
                  _codeController.clear();
                  if (_errorMessage != null) {
                    setState(() => _errorMessage = null);
                  }
                },
              ),
            ),
            onSubmitted: _submitCode,
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: isDark ? 0.16 : 0.09),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.redAccent.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: AppTypography.font(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _isLoading ? null : () => _submitCode(_codeController.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    'تأكيد الدخول المعتمد',
                    style: AppTypography.font(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : primary.withValues(alpha: 0.045),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 17, color: primary),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    _forWomenBranch
                        ? 'رمز القسم النسائي تصدره إدارة المسجد نفسه: لوحة إدارة المسجد ← زر القسم النسائي. يُستعمل مرة واحدة، ويُنشئ إدارة نسائية مستقلة بكودها الخاص. لا يُقبل هنا أي كود آخر.'
                        : 'يحصل المحفظ على كود الحلقة من مدير المسجد، ويحصل الطالب وولي أمره على كوده وبطاقة الـ QR من المحفظ. ومدير الجامع الجديد يمسح باركود التسجيل (REG-) من المشرف العام لتفتح له لوحة إنشاء الجامع.',
                    style: AppTypography.font(
                      fontSize: 11.6,
                      height: 1.48,
                      color: textSecondary,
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

  Widget _buildCameraTab(
    BuildContext context, {
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    if (_isCameraSupported && _scannerController != null) {
      return Padding(
        key: const ValueKey('scannerCameraView'),
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
        child: SizedBox(
          height: 310,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              alignment: Alignment.center,
              children: [
                ExcludeSemantics(
                  child: MobileScanner(
                    controller: _scannerController!,
                    onDetect: (capture) {
                      for (final barcode in capture.barcodes) {
                        if (barcode.rawValue != null) {
                          _submitCode(barcode.rawValue!);
                          break;
                        }
                      }
                    },
                  ),
                ),
                // إطار المسح المضيء بلون الثيم
                IgnorePointer(
                  child: CustomPaint(
                    size: const Size(216, 216),
                    painter: _GlassViewfinderPainter(color: primary),
                  ),
                ),
                // زر الفلاش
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
                // شريط التوجيه السفلي
                Positioned(
                  bottom: 12,
                  left: 14,
                  right: 14,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_errorMessage != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: AppTypography.font(
                              fontSize: 11.6,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(AppRadius.rPill),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          'وجّه الكاميرا نحو رمز الـ QR المعتمد',
                          textAlign: TextAlign.center,
                          style: AppTypography.font(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Center(
      key: const ValueKey('scannerUnsupportedView'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: MihrabGlass.cardFill(context, tint: primary),
                shape: BoxShape.circle,
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.50 : 0.34),
                ),
              ),
              child: Icon(
                Icons.videocam_off_rounded,
                size: 28,
                color: primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'المسح بالكاميرا متاح على الهواتف الذكية فقط',
              style: AppTypography.font(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'على أجهزة الكمبيوتر، يُرجى استخدام التبويب الأول وإدخال الكود يدويًا.',
              style: AppTypography.font(
                fontSize: 12,
                height: 1.45,
                color: textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            AdminHeaderActionPill(
              label: 'إدخال الكود يدويًا',
              icon: Icons.keyboard_rounded,
              filled: true,
              onTap: () => setState(() => _tabIndex = 0),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerModeTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ScannerModeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? MihrabGlass.cardFill(context, tint: primary, highlighted: true)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            border: selected
                ? Border.all(
                    color: primary.withValues(alpha: isDark ? 0.60 : 0.42),
                    width: 1.1,
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? primary : textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12,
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

/// إطار زوايا مضيء للماسح الضوئي يتبع لون ثيم التطبيق.
class _GlassViewfinderPainter extends CustomPainter {
  final Color color;

  const _GlassViewfinderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final borderPaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(20),
    );
    canvas.drawRRect(rrect, borderPaint);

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
      // أعلى يسار
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      // أعلى يمين
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, len)
      // أسفل يمين
      ..moveTo(w, h - len)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(w - len, h)
      // أسفل يسار
      ..moveTo(len, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, h - len);

    canvas.drawPath(path, cornerPaint);
  }

  @override
  bool shouldRepaint(covariant _GlassViewfinderPainter oldDelegate) =>
      oldDelegate.color != color;
}
