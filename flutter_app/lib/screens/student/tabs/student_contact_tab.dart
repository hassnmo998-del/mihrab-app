import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../services/data_service.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// قسم «التواصل» للطالب وولي الأمر:
/// - شاشة محادثة كاملة ومريحة مع مبدّل زجاجي بين «مشرف الحلقة» و«إدارة المسجد».
class StudentContactTab extends StatefulWidget {
  final Student student;
  final Sheikh sheikh;
  final Halaqa halaqa;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const StudentContactTab({
    super.key,
    required this.student,
    required this.sheikh,
    required this.halaqa,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<StudentContactTab> createState() => _StudentContactTabState();
}

class _StudentContactTabState extends State<StudentContactTab> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _targetChat = 'sheikh'; // 'sheikh' أو 'admin'

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  void _sendMessage() {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    final data = context.read<DataService>();
    final isAdminTarget = _targetChat == 'admin';

    data.sendMessage(
      studentId: widget.student.id,
      halaqaId: widget.student.halaqaId.isNotEmpty
          ? widget.student.halaqaId
          : widget.halaqa.id,
      senderType: 'parent',
      senderName: 'ولي أمر ${widget.student.fullName}',
      content: text,
      messageType: isAdminTarget ? 'admin_chat' : 'sheikh_chat',
    );

    _msgController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDarkTheme = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        isDarkTheme ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final allMessages = data.getStudentMessages(widget.student.id);
    final messages = allMessages.where((m) {
      if (_targetChat == 'admin') {
        return m.messageType == 'admin_chat' || m.senderType == 'mosque_admin';
      } else {
        return m.messageType != 'admin_chat' && m.senderType != 'mosque_admin';
      }
    }).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final isAdmin = _targetChat == 'admin';
    final recipientSubtitle = isAdmin
        ? 'إدارة المسجد'
        : '${widget.sheikh.fullName} • ${widget.halaqa.name}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ترويسة التدرج العلوي + مبدّل الوجهة الزجاجي
        Container(
          decoration: MihrabGlass.pageTopGradient(context),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (widget.onBack != null) ...[
                    AdminHeaderIconPill(
                      key: const ValueKey('studentContactBackButton'),
                      tooltip: 'رجوع',
                      icon: Icons.arrow_back_rounded,
                      onTap: widget.onBack!,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'التواصل',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          recipientSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ChatTargetPill(
                      key: const ValueKey('studentChatTargetSheikh'),
                      label: 'مشرف الحلقة',
                      icon: Icons.school_outlined,
                      selected: !isAdmin,
                      isDark: isDarkTheme,
                      onTap: () => setState(() => _targetChat = 'sheikh'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ChatTargetPill(
                      key: const ValueKey('studentChatTargetAdmin'),
                      label: 'إدارة المسجد',
                      icon: Icons.account_balance_outlined,
                      selected: isAdmin,
                      isDark: isDarkTheme,
                      onTap: () => setState(() => _targetChat = 'admin'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // سجل الرسائل
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: RefreshIndicator(
                onRefresh: () => data.syncWithSupabase(),
                child: messages.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                    children: [
                      Center(
                        child: Text(
                          isAdmin
                              ? 'لا توجد رسائل مع إدارة المسجد بعد'
                              : 'لا توجد رسائل مع مشرف الحلقة بعد',
                          textAlign: TextAlign.center,
                          style: AppTypography.font(
                            fontSize: 13.5,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, idx) {
                      final msg = messages[idx];
                      final isMe = msg.senderType == 'parent';

                      return Align(
                        alignment: isMe
                            ? AlignmentDirectional.centerStart
                            : AlignmentDirectional.centerEnd,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          constraints: const BoxConstraints(maxWidth: 300),
                          decoration: BoxDecoration(
                            color: isMe
                                ? primary
                                : MihrabGlass.cardFill(context),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(18),
                              topRight: const Radius.circular(18),
                              bottomLeft: Radius.circular(isMe ? 18 : 5),
                              bottomRight: Radius.circular(isMe ? 5 : 18),
                            ),
                            border: isMe
                                ? null
                                : Border.all(
                                    color: primary.withValues(
                                      alpha: isDarkTheme ? 0.28 : 0.16,
                                    ),
                                  ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMe) ...[
                                Text(
                                  msg.senderName,
                                  style: AppTypography.font(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.2,
                                    color: primary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                              ],
                              Text(
                                msg.content,
                                style: AppTypography.font(
                                  fontSize: 13.5,
                                  height: 1.45,
                                  color: isMe ? Colors.white : textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: AlignmentDirectional.bottomEnd,
                                child: Text(
                                  DateFormat('hh:mm a').format(msg.createdAt),
                                  style: AppTypography.font(
                                    fontSize: 10.2,
                                    color: isMe
                                        ? Colors.white.withValues(alpha: 0.78)
                                        : textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ),
            ),
          ),
        ),

        // شريط الإرسال الزجاجي السفلي
        Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            6,
            14,
            widget.bottomPadding > 20 ? widget.bottomPadding - 4 : 14,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('studentChatInputField'),
                  controller: _msgController,
                  style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                  decoration: adminInputDecoration(
                    context,
                    label: isAdmin
                        ? 'اكتب رسالة لإدارة المسجد...'
                        : 'اكتب رسالة لمشرف الحلقة...',
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: primary,
                shape: const CircleBorder(),
                child: IconButton(
                  key: const ValueKey('studentChatSendButton'),
                  tooltip: 'إرسال',
                  color: Colors.white,
                  icon: const Icon(Icons.send_rounded, size: 19),
                  onPressed: _sendMessage,
                ),
              ),
            ],
          ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChatTargetPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _ChatTargetPill({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: MihrabGlass.cardFill(context, highlighted: selected),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: MihrabGlass.glowingBorder(context, highlighted: selected),
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? primary : textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontSize: 12.6,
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
