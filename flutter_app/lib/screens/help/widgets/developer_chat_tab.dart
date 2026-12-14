import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../core/theme/app_theme.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/developer_chat_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// «تواصل مع المطوّر» بالتصميم الزجاجي الموحّد: محادثة نصية، ٣ رسائل ويزيد لك رسالة مع كل ردّ.
class DeveloperChatTab extends StatefulWidget {
  /// تُحقن في الاختبارات بلا شبكة.
  final Future<DevThread> Function()? load;
  final Future<DevThread> Function(String text)? send;

  const DeveloperChatTab({super.key, this.load, this.send});

  @override
  State<DeveloperChatTab> createState() => _DeveloperChatTabState();
}

class _DeveloperChatTabState extends State<DeveloperChatTab> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  DevThread? _thread;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _refresh(initial: true);
    // يلتقط الرد وهو مفتوح أمامه دون أن يسحب (لا مؤقّت دوري في الاختبارات)
    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
      _poll = Timer.periodic(const Duration(seconds: 25), (_) => _refresh());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _message(DevChatError e) => switch (e) {
        DevChatError.limit => 'استنفدت رسائلك الحالية. حين أردّ عليك ستستطيع الكتابة من جديد.',
        DevChatError.busy => 'الخدمة مزدحمة اليوم. حاول غداً بإذن الله.',
        DevChatError.tooLong => 'الرسالة طويلة. اختصرها إلى ${DeveloperChatService.maxLength} حرفاً.',
        DevChatError.empty => 'اكتب رسالتك أولاً.',
        _ => 'تعذّر الاتصال بالخادم. تحقق من الإنترنت وحاول لاحقاً.',
      };

  Future<void> _refresh({bool initial = false}) async {
    try {
      final t = await (widget.load ?? DeveloperChatService.loadThread)();
      if (!mounted) return;
      final grew = (_thread?.messages.length ?? 0) != t.messages.length;
      setState(() {
        _thread = t;
        _loading = false;
        _error = null;
      });
      unawaited(DeveloperChatService.markRead(t));
      if (grew) _jumpToEnd();
    } on DevChatException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (initial || _thread == null) _error = _message(e.error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_thread == null) _error = _message(DevChatError.unavailable);
      });
    }
  }

  void _jumpToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final t = await (widget.send ?? DeveloperChatService.send)(text);
      if (!mounted) return;
      _input.clear();
      setState(() => _thread = t);
      _jumpToEnd();
    } on DevChatException catch (e) {
      if (mounted) setState(() => _error = _message(e.error));
    } catch (_) {
      if (mounted) setState(() => _error = _message(DevChatError.unavailable));
    } finally {
      if (mounted) setState(() => _sending = false);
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
    final t = _thread;
    final canWrite = (t?.remaining ?? 0) > 0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            // بطاقة ترحيبية زجاجية أنيقة للتواصل المباشر
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: AdminCalmCard(
                key: const ValueKey('devChatIntroCard'),
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: MihrabGlass.cardFill(context, highlighted: true),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: MihrabGlass.glowingBorder(context, highlighted: true),
                          width: 1.1,
                        ),
                      ),
                      child: Icon(Icons.support_agent_rounded, color: primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تواصل مباشر مع مطوّر محراب',
                            style: AppTypography.font(
                              fontSize: 13.8,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'واجهتك مشكلة أو تريد ميزة جديدة؟ اكتب لي هنا وأردّ عليك في نفس المحادثة.',
                            style: AppTypography.font(
                              fontSize: 12.2,
                              height: 1.45,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(child: _body(context, isDark, primary)),

            if (_error != null && t != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _error!,
                    key: const ValueKey('devChatError'),
                    style: AppTypography.font(
                      color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

            _composer(context, isDark, primary, canWrite, t),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, bool isDark, Color primary) {
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (_loading) {
      return Center(
        child: CircularProgressIndicator(strokeWidth: 2.5, color: primary),
      );
    }

    final t = _thread;
    if (t == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: AdminCalmCard(
            borderRadius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.16 : 0.10),
                    shape: BoxShape.circle,
                    border: Border.all(color: primary.withValues(alpha: 0.35)),
                  ),
                  child: Icon(Icons.cloud_off_rounded, size: 26, color: primary),
                ),
                const SizedBox(height: 12),
                Text(
                  _error ?? 'تعذّر الاتصال بالخادم.',
                  key: const ValueKey('devChatUnavailable'),
                  textAlign: TextAlign.center,
                  style: AppTypography.font(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    setState(() => _loading = true);
                    _refresh(initial: true);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (t.messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AdminCalmCard(
            borderRadius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 34,
                  color: primary.withValues(alpha: 0.8),
                ),
                const SizedBox(height: 10),
                Text(
                  'لا رسائل بعد. اكتب أول رسالة لك.',
                  textAlign: TextAlign.center,
                  style: AppTypography.font(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      itemCount: t.messages.length,
      itemBuilder: (_, i) => _Bubble(message: t.messages[i], isDark: isDark),
    );
  }

  Widget _composer(
    BuildContext context,
    bool isDark,
    Color primary,
    bool canWrite,
    DevThread? t,
  ) {
    final remaining = t?.remaining ?? 0;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context),
              width: 1.1,
            ),
            boxShadow: MihrabGlass.glowShadows(context),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (t != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: (canWrite ? primary : const Color(0xFFF59E0B))
                            .withValues(alpha: isDark ? 0.18 : 0.11),
                        borderRadius: BorderRadius.circular(AppRadius.rPill),
                        border: Border.all(
                          color: (canWrite ? primary : const Color(0xFFF59E0B))
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        canWrite
                            ? 'المتبقي لك: $remaining ${remaining == 1 ? 'رسالة' : (remaining == 2 ? 'رسالتان' : 'رسائل')}'
                            : 'استنفدت رسائلك. ستستطيع الكتابة بعد ردّي.',
                        key: const ValueKey('devChatRemaining'),
                        style: AppTypography.font(
                          fontSize: 11.6,
                          fontWeight: FontWeight.w800,
                          color: canWrite
                              ? primary
                              : (isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309)),
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('devChatInput'),
                      controller: _input,
                      enabled: canWrite && !_sending,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: DeveloperChatService.maxLength,
                      textInputAction: TextInputAction.newline,
                      style: AppTypography.font(fontSize: 14, color: textPrimary),
                      decoration: adminInputDecoration(
                        context,
                        label: '',
                        hint: 'اكتب رسالتك…',
                      ).copyWith(
                        labelText: null,
                        counterText: '',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const ValueKey('devChatSend'),
                    onPressed: canWrite && !_sending ? _send : null,
                    style: IconButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(46, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    icon: _sending
                        ? const SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                    tooltip: 'إرسال',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final DevMessage message;
  final bool isDark;

  const _Bubble({required this.message, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final mine = !message.fromDev;
    final fg = mine
        ? Colors.white
        : (isDark ? Colors.white : AppColors.lightTextPrimary);
    final maxW = MediaQuery.sizeOf(context).width * 0.78;

    return Align(
      alignment: mine
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        constraints: BoxConstraints(maxWidth: maxW > 480 ? 480 : maxW),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          gradient: mine
              ? LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    primary,
                    Color.alphaBlend(
                      Colors.black.withValues(alpha: isDark ? 0.20 : 0.08),
                      primary,
                    ),
                  ],
                )
              : null,
          color: mine ? null : MihrabGlass.cardFill(context, highlighted: true),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 5 : 18),
            bottomRight: Radius.circular(mine ? 18 : 5),
          ),
          border: Border.all(
            color: mine
                ? primary.withValues(alpha: 0.70)
                : MihrabGlass.glowingBorder(context, highlighted: true),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (mine ? primary : Colors.black).withValues(alpha: isDark ? 0.18 : 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!mine) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                margin: const EdgeInsets.only(bottom: 5),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.rPill),
                ),
                child: Text(
                  'المطوّر',
                  style: AppTypography.font(
                    fontSize: 10.6,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ),
            ],
            Text(
              message.body,
              style: AppTypography.font(
                fontSize: 14,
                height: 1.55,
                color: fg,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              DateFormat('d/M  HH:mm').format(message.at),
              style: AppTypography.font(
                fontSize: 10,
                color: fg.withValues(alpha: 0.72),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
