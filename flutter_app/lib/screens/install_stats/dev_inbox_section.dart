import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/theme/app_theme.dart';
import '../../presentation/widgets/mihrab_glass.dart';
import '../../services/developer_chat_service.dart';
import '../../services/help_state.dart';
import '../admin/widgets/admin_glass_sheets.dart';

/// صندوق رسائل المستخدمين لصاحب المشروع بالتصميم الزجاجي الموحّد.
class DevInboxSection extends StatefulWidget {
  final String secret;
  final Future<List<DevInboxItem>> Function(String secret)? loadInbox;
  final Future<DevThread> Function(String secret, String installId)? loadThread;
  final Future<void> Function(String secret, String installId, String text)?
      reply;
  final Future<void> Function(String secret, String installId)? delete;

  const DevInboxSection({
    super.key,
    required this.secret,
    this.loadInbox,
    this.loadThread,
    this.reply,
    this.delete,
  });

  @override
  State<DevInboxSection> createState() => _DevInboxSectionState();
}

class _DevInboxSectionState extends State<DevInboxSection> {
  List<DevInboxItem>? _items;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await (widget.loadInbox ?? DeveloperChatService.adminInbox)(
        widget.secret,
      );
      if (!mounted) return;
      final totalUnread = items.fold<int>(0, (acc, item) => acc + item.unread);
      HelpState.instance.setDevInboxUnreadCount(totalUnread);
      setState(() => _items = items);
    } on DevChatException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = switch (e.error) {
          DevChatError.wrongSecret => 'كلمة السر لم تعد صحيحة.',
          DevChatError.tooManyAttempts =>
            'محاولات خاطئة كثيرة. أعد المحاولة بعد دقائق.',
          _ =>
            'تعذّر تحميل الرسائل (الخدمة غير مفعّلة على الخادم بعد، أو لا إنترنت).',
        },
      );
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل الرسائل.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(DevInboxItem item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _DevThreadPage(
          secret: widget.secret,
          item: item,
          loadThread: widget.loadThread,
          reply: widget.reply,
          delete: widget.delete,
        ),
      ),
    );
    if (mounted) _load();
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

    final items = _items ?? const <DevInboxItem>[];
    final unread = items.fold<int>(0, (a, e) => a + e.unread);

    return AdminCalmCard(
      key: const ValueKey('devInbox'),
      borderRadius: 18,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                child: Icon(Icons.forum_outlined, size: 18, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'رسائل المستخدمين',
                  style: AppTypography.font(
                    fontSize: 15.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ),
              if (unread > 0)
                Container(
                  key: const ValueKey('devInboxUnread'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$unread جديدة',
                    style: AppTypography.font(
                      color: Colors.white,
                      fontSize: 11.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              IconButton(
                onPressed: _loading ? null : _load,
                tooltip: 'تحديث',
                icon: Icon(Icons.refresh_rounded, size: 20, color: primary),
              ),
            ],
          ),
          if (_loading && _items == null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: primary,
                ),
              ),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                _error!,
                style: AppTypography.font(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.8,
                ),
              ),
            )
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'لا رسائل بعد.',
                style: AppTypography.font(fontSize: 13, color: textSecondary),
              ),
            )
          else ...[
            const SizedBox(height: 6),
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 0.8, color: hairline),
              _row(items[i], textPrimary, textSecondary),
            ],
          ],
        ],
      ),
    );
  }

  Widget _row(DevInboxItem it, Color textPrimary, Color textSecondary) {
    return InkWell(
      key: ValueKey('devInboxRow_${it.installId}'),
      onTap: () => _open(it),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Icon(
              it.platform == 'windows'
                  ? Icons.desktop_windows_outlined
                  : Icons.smartphone_rounded,
              size: 20,
              color: textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${it.platform.isEmpty ? 'جهاز' : it.platform} ${it.version}',
                        style: AppTypography.font(
                          fontSize: 11.6,
                          fontWeight: FontWeight.w700,
                          color: textSecondary,
                        ),
                        textDirection: TextDirection.ltr,
                      ),
                      const Spacer(),
                      Text(
                        DateFormat('d/M HH:mm').format(it.lastAt),
                        style: AppTypography.font(
                          fontSize: 10.8,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${it.lastFromDev ? 'أنت: ' : ''}${it.lastBody}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.font(
                      fontSize: 13.2,
                      fontWeight:
                          it.unread > 0 ? FontWeight.w800 : FontWeight.w500,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            if (it.unread > 0) ...[
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 11,
                backgroundColor: Colors.redAccent,
                child: Text(
                  '${it.unread}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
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

class _DevThreadPage extends StatefulWidget {
  final String secret;
  final DevInboxItem item;
  final Future<DevThread> Function(String secret, String installId)? loadThread;
  final Future<void> Function(String secret, String installId, String text)?
      reply;
  final Future<void> Function(String secret, String installId)? delete;

  const _DevThreadPage({
    required this.secret,
    required this.item,
    this.loadThread,
    this.reply,
    this.delete,
  });

  @override
  State<_DevThreadPage> createState() => _DevThreadPageState();
}

class _DevThreadPageState extends State<_DevThreadPage> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  List<DevMessage> _messages = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await (widget.loadThread ?? DeveloperChatService.adminThread)(
        widget.secret,
        widget.item.installId,
      );
      if (!mounted) return;
      setState(() {
        _messages = t.messages;
        _error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل المحادثة.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await (widget.reply ?? DeveloperChatService.adminReply)(
        widget.secret,
        widget.item.installId,
        text,
      );
      _input.clear();
      await _load();
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر إرسال الردّ.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف المحادثة؟',
      message: 'تُحذف كل رسائل هذا الجهاز ولا يمكن التراجع.',
      confirmLabel: 'حذف',
      cancelLabel: 'تراجع',
      isDanger: true,
      icon: Icons.delete_outline_rounded,
    );
    if (ok != true) return;
    try {
      await (widget.delete ?? DeveloperChatService.adminDelete)(
        widget.secret,
        widget.item.installId,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر الحذف.');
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

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    AdminHeaderIconPill(
                      tooltip: 'رجوع',
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${widget.item.platform} ${widget.item.version}',
                        textDirection: TextDirection.ltr,
                        style: AppTypography.font(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    AdminHeaderIconPill(
                      key: const ValueKey('devThreadDelete'),
                      tooltip: 'حذف المحادثة',
                      icon: Icons.delete_outline_rounded,
                      onTap: _delete,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: primary,
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(14),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i];
                      return Align(
                        alignment: m.fromDev
                            ? AlignmentDirectional.centerStart
                            : AlignmentDirectional.centerEnd,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          constraints: const BoxConstraints(maxWidth: 460),
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                          decoration: BoxDecoration(
                            color: m.fromDev
                                ? primary
                                : MihrabGlass.cardFill(context),
                            borderRadius: BorderRadius.circular(16),
                            border: m.fromDev
                                ? null
                                : Border.all(
                                    color: primary.withValues(
                                      alpha: isDark ? 0.28 : 0.16,
                                    ),
                                  ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.body,
                                style: AppTypography.font(
                                  fontSize: 13.8,
                                  height: 1.5,
                                  color:
                                      m.fromDev ? Colors.white : textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('d/M HH:mm').format(m.at),
                                style: AppTypography.font(
                                  fontSize: 10,
                                  color: (m.fromDev
                                          ? Colors.white
                                          : textSecondary)
                                      .withValues(alpha: 0.78),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                _error!,
                style: AppTypography.font(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('devReplyInput'),
                      controller: _input,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 1000,
                      style: AppTypography.font(
                        fontSize: 13.5,
                        color: textPrimary,
                      ),
                      decoration: adminInputDecoration(
                        context,
                        label: 'ردّك…',
                      ).copyWith(counterText: ''),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: primary,
                    shape: const CircleBorder(),
                    child: IconButton(
                      key: const ValueKey('devReplySend'),
                      onPressed: _sending ? null : _send,
                      color: Colors.white,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 19),
                      tooltip: 'إرسال الردّ',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
