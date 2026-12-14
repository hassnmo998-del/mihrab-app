import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/theme/app_theme.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../services/news_ticker_service.dart';
import '../../widgets/news_ticker_bar.dart';
import '../admin/widgets/admin_glass_sheets.dart';

/// لوحة تحكّم المطوّر بالشريط الإخباري عن بُعد (تظهر فقط ضمن قسم المالك المحمي بكلمة سر الخادم).
class NewsTickerAdminSection extends StatefulWidget {
  final String secret;
  final Future<NewsTickerConfig> Function(String secret)? loadConfig;
  final Future<NewsTickerConfig> Function({
    required String secret,
    required bool enabled,
    required String text,
    DateTime? startsAt,
    DateTime? endsAt,
    int maxImpressions,
    String textColor,
    bool resetImpressions,
  })? saveConfig;

  const NewsTickerAdminSection({
    super.key,
    required this.secret,
    this.loadConfig,
    this.saveConfig,
  });

  @override
  State<NewsTickerAdminSection> createState() => _NewsTickerAdminSectionState();
}

class _NewsTickerAdminSectionState extends State<NewsTickerAdminSection> {
  final TextEditingController _textCtrl = TextEditingController();
  final TextEditingController _impressionsCtrl = TextEditingController(text: '0');

  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _statusMessage;

  bool _enabled = false;
  DateTime? _startsAt;
  DateTime? _endsAt;
  int _maxImpressions = 0;
  String _textColor = 'theme';
  bool _resetImpressions = false;
  int _revision = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _impressionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cfg = await (widget.loadConfig ?? NewsTickerService.adminGet)(
        widget.secret,
      );
      if (!mounted) return;
      _applyLoaded(cfg);
    } on NewsTickerException catch (e) {
      if (!mounted) return;
      setState(() => _error = _errMsg(e.error));
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل إعدادات الشريط الإخباري.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyLoaded(NewsTickerConfig cfg) {
    setState(() {
      _revision = cfg.revision;
      _enabled = cfg.enabled;
      _textCtrl.text = cfg.text;
      _startsAt = cfg.startsAt;
      _endsAt = cfg.endsAt;
      _maxImpressions = cfg.maxImpressions;
      _impressionsCtrl.text = '${cfg.maxImpressions}';
      _textColor = cfg.textColor;
      _resetImpressions = false;
    });
  }

  String _errMsg(NewsTickerError e) => switch (e) {
        NewsTickerError.empty => 'اكتب نص الشريط الإخباري قبل التفعيل.',
        NewsTickerError.tooLong => 'النص طويل (الحد الأقصى ${NewsTickerService.maxLength} حرفاً).',
        NewsTickerError.invalidRange => 'يجب أن يكون موعد النهاية بعد موعد البداية.',
        NewsTickerError.invalidImpressions => 'عدد مرات الظهور يجب أن يكون بين 0 و 1000.',
        NewsTickerError.invalidColor => 'رمز اللون غير صالح.',
        NewsTickerError.wrongSecret => 'كلمة السر غير صحيحة.',
        NewsTickerError.tooManyAttempts => 'محاولات خاطئة كثيرة. حاول بعد دقائق.',
        NewsTickerError.unavailable =>
          'تعذّر الوصول للخادم (تأكّد من تشغيل ملف الترحيل news_ticker.sql في Supabase).',
      };

  Future<void> _pickDateTime({required bool isStart}) async {
    final current = (isStart ? _startsAt : _endsAt) ?? DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
      helpText: isStart ? 'تاريخ بداية ظهور الشريط' : 'تاريخ انتهاء ظهور الشريط',
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: isStart ? 'وقت بداية الظهور' : 'وقت انتهاء الظهور',
    );
    if (!mounted) return;
    final t = pickedTime ?? TimeOfDay.fromDateTime(current);
    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      t.hour,
      t.minute,
    );
    setState(() {
      if (isStart) {
        _startsAt = combined;
      } else {
        _endsAt = combined;
      }
      _error = null;
    });
  }

  Future<void> _save({bool? forceEnabled}) async {
    final enabled = forceEnabled ?? _enabled;
    final parsedImp = int.tryParse(_impressionsCtrl.text.trim()) ?? _maxImpressions;
    if (enabled && _textCtrl.text.trim().isEmpty) {
      setState(() => _error = _errMsg(NewsTickerError.empty));
      return;
    }
    if (_startsAt != null && _endsAt != null && !_endsAt!.isAfter(_startsAt!)) {
      setState(() => _error = _errMsg(NewsTickerError.invalidRange));
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _statusMessage = null;
    });

    try {
      final saver = widget.saveConfig ?? NewsTickerService.adminSave;
      final saved = await saver(
        secret: widget.secret,
        enabled: enabled,
        text: _textCtrl.text.trim(),
        startsAt: _startsAt,
        endsAt: _endsAt,
        maxImpressions: parsedImp.clamp(0, 1000),
        textColor: _textColor,
        resetImpressions: _resetImpressions,
      );
      if (!mounted) return;
      _applyLoaded(saved);
      setState(() {
        _statusMessage = enabled
            ? 'تم حفظ ونشر الشريط الإخباري بنجاح (مراجعة #${saved.revision})'
            : 'تم إيقاف الشريط الإخباري لدى جميع المستخدمين';
      });
    } on NewsTickerException catch (e) {
      if (mounted) setState(() => _error = _errMsg(e.error));
    } catch (_) {
      if (mounted) setState(() => _error = _errMsg(NewsTickerError.unavailable));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatDateTime(DateTime? dt, String emptyLabel) {
    if (dt == null) return emptyLabel;
    return DateFormat('yyyy/MM/dd • HH:mm').format(dt);
  }

  ({String label, Color color}) _liveStatus(BuildContext context) {
    final now = DateTime.now();
    if (!_enabled || _textCtrl.text.trim().isEmpty) {
      return (label: 'متوقف', color: Colors.grey);
    }
    if (_startsAt != null && now.isBefore(_startsAt!)) {
      return (label: 'مجدول لاحقاً', color: const Color(0xFFF59E0B));
    }
    if (_endsAt != null && now.isAfter(_endsAt!)) {
      return (label: 'منتهي الوقت', color: Colors.redAccent);
    }
    return (label: 'نشط الآن', color: const Color(0xFF10B981));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hairline = primary.withValues(alpha: isDark ? 0.20 : 0.13);
    final status = _liveStatus(context);

    final previewConfig = NewsTickerConfig(
      revision: _revision,
      enabled: true,
      text: _textCtrl.text.trim().isEmpty
          ? 'معاينة الشريط الإخباري كما سيظهر للمستخدمين أسفل الهيدر…'
          : _textCtrl.text.trim(),
      textColor: _textColor,
    );

    return AdminCalmCard(
      key: const ValueKey('newsTickerAdminSection'),
      borderRadius: 18,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الترويسة
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MihrabGlass.cardFill(context, tint: primary),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.50 : 0.35),
                  ),
                ),
                child: Icon(Icons.campaign_rounded, size: 18, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الشريط الإخباري عن بُعد',
                      style: AppTypography.font(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      'يظهر أسفل الهيدر الرئيسي لكل المستخدمين دون تحديث التطبيق',
                      style: AppTypography.font(
                        fontSize: 11.4,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: status.color.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.rPill),
                  border: Border.all(color: status.color.withValues(alpha: 0.45)),
                ),
                child: Text(
                  status.label,
                  style: AppTypography.font(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: status.color,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'تحديث',
                onPressed: _loading || _saving ? null : _load,
                icon: Icon(Icons.refresh_rounded, size: 19, color: primary),
              ),
            ],
          ),

          const SizedBox(height: 12),
          Divider(height: 1, thickness: 0.9, color: hairline),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else ...[
            // مفتاح التفعيل
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: MihrabGlass.cardFill(context, highlighted: _enabled),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: MihrabGlass.glowingBorder(context, highlighted: _enabled),
                ),
              ),
              child: SwitchListTile(
                key: const ValueKey('newsTickerEnabledSwitch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  _enabled ? 'الشريط مفعّل' : 'الشريط متوقف حالياً',
                  style: AppTypography.font(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                subtitle: Text(
                  'المراجعة الحالية: #$_revision',
                  style: AppTypography.font(fontSize: 11.2, color: textSecondary),
                ),
                value: _enabled,
                onChanged: _saving ? null : (v) => setState(() => _enabled = v),
              ),
            ),

            const SizedBox(height: 12),

            // نص الخبر / الإعلان
            TextField(
              key: const ValueKey('newsTickerTextField'),
              controller: _textCtrl,
              enabled: !_saving,
              minLines: 2,
              maxLines: 4,
              maxLength: NewsTickerService.maxLength,
              onChanged: (_) => setState(() {}),
              style: AppTypography.font(fontSize: 13.8, color: textPrimary),
              decoration: adminInputDecoration(
                context,
                label: 'نص الشريط الإخباري',
                hint: 'اكتب الخبر أو الإعلان الذي تريد إيصاله لجميع المستخدمين…',
                prefixIcon: Icons.edit_note_rounded,
              ),
            ),

            const SizedBox(height: 12),

            // معاينة حيّة للشريط
            Text(
              'معاينة مباشرة',
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: FontWeight.w800,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.30 : 0.20),
                  ),
                ),
                child: NewsTickerBar(
                  previewConfig: previewConfig,
                  showDismiss: false,
                ),
              ),
            ),

            const SizedBox(height: 14),

            // لون الخط
            Text(
              'لون خط الشريط',
              style: AppTypography.font(
                fontSize: 12.6,
                fontWeight: FontWeight.w800,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: NewsTickerColorPreset.presets.map((preset) {
                final selected = _textColor.toLowerCase() == preset.code.toLowerCase();
                final dotColor = preset.code == 'theme' ? primary : preset.swatch;
                return InkWell(
                  key: ValueKey('newsTickerColor_${preset.code}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: _saving
                      ? null
                      : () => setState(() => _textColor = preset.code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: MihrabGlass.cardFill(context, highlighted: selected),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? dotColor
                            : primary.withValues(alpha: isDark ? 0.24 : 0.16),
                        width: selected ? 1.6 : 0.9,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark ? Colors.white54 : Colors.black26,
                              width: 1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          preset.label,
                          style: AppTypography.font(
                            fontSize: 12,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                            color: selected ? textPrimary : textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 14),

            // عدد مرات الظهور
            Text(
              'عدد مرات الظهور لكل مستخدم (0 = دائماً طوال المدة)',
              style: AppTypography.font(
                fontSize: 12.6,
                fontWeight: FontWeight.w800,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final n in [0, 1, 2, 3, 5])
                  ChoiceChip(
                    label: Text(n == 0 ? 'دائماً' : '$n ${n == 1 ? 'مرة' : (n == 2 ? 'مرتان' : 'مرات')}'),
                    selected: _maxImpressions == n,
                    onSelected: _saving
                        ? null
                        : (_) {
                            setState(() {
                              _maxImpressions = n;
                              _impressionsCtrl.text = '$n';
                            });
                          },
                  ),
                SizedBox(
                  width: 92,
                  child: TextField(
                    key: const ValueKey('newsTickerImpressionsField'),
                    controller: _impressionsCtrl,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    onChanged: (v) {
                      final parsed = int.tryParse(v) ?? 0;
                      setState(() => _maxImpressions = parsed.clamp(0, 1000));
                    },
                    style: AppTypography.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                    decoration: adminInputDecoration(
                      context,
                      label: 'مخصص',
                    ).copyWith(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // الجدولة الزمنية (من تاريخ ووقت — إلى تاريخ ووقت)
            Text(
              'الجدول الزمني للظهور (التاريخ والوقت)',
              style: AppTypography.font(
                fontSize: 12.6,
                fontWeight: FontWeight.w800,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ScheduleTile(
                    key: const ValueKey('newsTickerStartsAtBtn'),
                    label: 'من (البداية)',
                    value: _formatDateTime(_startsAt, 'فوراً'),
                    hasValue: _startsAt != null,
                    isDark: isDark,
                    primary: primary,
                    onPick: _saving ? null : () => _pickDateTime(isStart: true),
                    onClear: _saving || _startsAt == null
                        ? null
                        : () => setState(() => _startsAt = null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ScheduleTile(
                    key: const ValueKey('newsTickerEndsAtBtn'),
                    label: 'إلى (النهاية)',
                    value: _formatDateTime(_endsAt, 'بلا نهاية'),
                    hasValue: _endsAt != null,
                    isDark: isDark,
                    primary: primary,
                    onPick: _saving ? null : () => _pickDateTime(isStart: false),
                    onClear: _saving || _endsAt == null
                        ? null
                        : () => setState(() => _endsAt = null),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: _resetImpressions,
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _resetImpressions = v == true),
              title: Text(
                'إعادة تصفير عدّاد الظهور لدى الجميع (لإظهاره مجدداً لمن رآه)',
                style: AppTypography.font(fontSize: 12.2, color: textSecondary),
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const ValueKey('newsTickerAdminError'),
                style: AppTypography.font(
                  fontSize: 12.4,
                  fontWeight: FontWeight.w700,
                  color: Colors.redAccent,
                ),
              ),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _statusMessage!,
                key: const ValueKey('newsTickerAdminSuccess'),
                style: AppTypography.font(
                  fontSize: 12.4,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF10B981),
                ),
              ),
            ],

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('newsTickerSaveButton'),
                    onPressed: _saving ? null : () => _save(),
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: const StadiumBorder(),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.publish_rounded, size: 18),
                    label: Text(_enabled ? 'حفظ ونشر الشريط' : 'حفظ الإعدادات'),
                  ),
                ),
                if (_enabled) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('newsTickerStopButton'),
                    onPressed: _saving ? null : () => _save(forceEnabled: false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: const Text('إيقاف'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ScheduleTile extends StatelessWidget {
  final String label;
  final String value;
  final bool hasValue;
  final bool isDark;
  final Color primary;
  final VoidCallback? onPick;
  final VoidCallback? onClear;

  const _ScheduleTile({
    super.key,
    required this.label,
    required this.value,
    required this.hasValue,
    required this.isDark,
    required this.primary,
    required this.onPick,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        decoration: BoxDecoration(
          color: MihrabGlass.cardFill(context, highlighted: hasValue),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: hasValue
                ? primary.withValues(alpha: isDark ? 0.55 : 0.38)
                : primary.withValues(alpha: isDark ? 0.22 : 0.14),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, size: 16, color: primary),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTypography.font(
                      fontSize: 10.6,
                      fontWeight: FontWeight.w700,
                      color: textSecondary,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: AppTypography.font(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            if (hasValue && onClear != null)
              InkWell(
                onTap: onClear,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(Icons.close_rounded, size: 15, color: textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
