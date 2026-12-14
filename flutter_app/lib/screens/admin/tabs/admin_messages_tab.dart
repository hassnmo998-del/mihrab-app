import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../widgets/admin_glass_sheets.dart';

class AdminMessagesTab extends StatefulWidget {
  final Mosque mosque;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const AdminMessagesTab({
    super.key,
    required this.mosque,
    required this.isDark,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<AdminMessagesTab> createState() => _AdminMessagesTabState();
}

class _AdminMessagesTabState extends State<AdminMessagesTab> {
  Student? _selectedStudent;
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  ScrollController _listScrollController = ScrollController();
  double _savedListScrollOffset = 0.0;

  @override
  void dispose() {
    _chatController.dispose();
    _scrollController.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  void _openChat(Student student) {
    if (_listScrollController.hasClients) {
      _savedListScrollOffset = _listScrollController.offset;
    }
    setState(() => _selectedStudent = student);
  }

  void _closeChat() {
    _listScrollController.dispose();
    _listScrollController = ScrollController(
      initialScrollOffset: _savedListScrollOffset,
    );
    setState(() => _selectedStudent = null);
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

  void _sendAdminMessage(DataService data, Student student) {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;

    data.sendMessage(
      studentId: student.id,
      halaqaId: student.halaqaId,
      senderType: 'mosque_admin',
      senderName: 'إدارة ${widget.mosque.name}',
      content: text,
      messageType: 'admin_chat',
    );

    _chatController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final isFemale = widget.mosque.isWomenSection;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final students = List<Student>.from(
      data.getStudents(mosqueId: widget.mosque.id),
    );
    final halaqat = data.getHalaqat(mosqueId: widget.mosque.id);

    // إذا لم تُختر محادثة: عرض قائمة كروت الطلاب
    if (_selectedStudent == null) {
      // ترتيب المحادثات الأحدث أولاً
      students.sort((a, b) {
        final msgsA = data
            .getStudentMessages(a.id)
            .where((m) =>
                m.messageType == 'admin_chat' ||
                m.senderType == 'mosque_admin')
            .toList();
        final msgsB = data
            .getStudentMessages(b.id)
            .where((m) =>
                m.messageType == 'admin_chat' ||
                m.senderType == 'mosque_admin')
            .toList();
        final timeA = msgsA.isNotEmpty ? msgsA.last.createdAt : null;
        final timeB = msgsB.isNotEmpty ? msgsB.last.createdAt : null;
        if (timeA != null && timeB != null) return timeB.compareTo(timeA);
        if (timeA != null) return -1;
        if (timeB != null) return 1;
        return a.fullName.compareTo(b.fullName);
      });

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: isFemale ? 'رسائل الطالبات' : 'رسائل الطلاب',
            count: students.length,
            onBack: widget.onBack,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => context.read<DataService>().syncWithSupabase(),
              child: students.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        48,
                        16,
                        widget.bottomPadding + 20,
                      ),
                      children: [
                        Center(
                          child: Text(
                            isFemale
                                ? 'لا توجد طالبات مسجلات حالياً'
                                : 'لا يوجد طلاب مسجلون حالياً',
                            style: AppTypography.font(
                              fontSize: 14,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    )
                  : MihrabResponsiveListView(
                      controller: _listScrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        6,
                        16,
                        widget.bottomPadding + 20,
                      ),
                      maxColumns: 2,
                      twoColAt: 720,
                      maxContentWidth: 1160,
                      horizontalGap: 12,
                      verticalGap: 9,
                      itemCount: students.length,
                      itemBuilder: (context, idx) {
                        final s = students[idx];
                        final msgs = data
                            .getStudentMessages(s.id)
                            .where((m) =>
                                m.messageType == 'admin_chat' ||
                                m.senderType == 'mosque_admin')
                            .toList();
                        final lastMsg = msgs.isNotEmpty ? msgs.last : null;
                        final halaqaName = halaqat
                            .where((h) => h.id == s.halaqaId)
                            .map((h) => h.name)
                            .firstOrNull;

                        return AdminCalmCard(
                          onTap: () => _openChat(s),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              ProfileImagePicker(
                                radius: 20,
                                isEditable: false,
                                initialImageUrl: s.profileImageUrl,
                                fallbackName: s.fullName,
                                onImageChanged: (_) {},
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            s.fullName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.font(
                                              fontSize: 14.8,
                                              fontWeight: FontWeight.w800,
                                              color: textPrimary,
                                            ),
                                          ),
                                        ),
                                        if (lastMsg != null) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            DateFormat('hh:mm a')
                                                .format(lastMsg.createdAt),
                                            style: AppTypography.font(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: primary.withValues(
                                                alpha: 0.85,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      lastMsg != null
                                          ? lastMsg.content
                                          : (halaqaName ?? 'لا توجد رسائل بعد'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.2,
                                        color: textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_left_rounded,
                                size: 19,
                                color: primary.withValues(
                                  alpha: isDark ? 0.68 : 0.58,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      );
    }

    // شاشة المحادثة الداخلية بالتصميم الزجاجي الجديد
    final student = _selectedStudent!;
    final halaqaName = halaqat
        .where((h) => h.id == student.halaqaId)
        .map((h) => h.name)
        .firstOrNull;
    final messages = data
        .getStudentMessages(student.id)
        .where((m) =>
            m.messageType == 'admin_chat' || m.senderType == 'mosque_admin')
        .toList();
    messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _closeChat();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ترويسة المحادثة بتدرّج الشاشة المدمج
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                AdminHeaderIconPill(
                  key: const ValueKey('adminChatBackButton'),
                  tooltip: 'رجوع للمحادثات',
                  icon: Icons.arrow_back_rounded,
                  onTap: _closeChat,
                ),
                const SizedBox(width: 10),
                ProfileImagePicker(
                  radius: 19,
                  isEditable: false,
                  initialImageUrl: student.profileImageUrl,
                  fallbackName: student.fullName,
                  onImageChanged: (_) {},
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.font(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      if (halaqaName != null && halaqaName.isNotEmpty)
                        Text(
                          halaqaName,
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
          ),

          // قائمة الرسائل
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: MihrabGlass.cardFill(context),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: primary.withValues(alpha: 0.30),
                              ),
                            ),
                            child: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 24,
                              color: primary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'لا توجد رسائل بعد',
                            style: AppTypography.font(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, idx) {
                      final msg = messages[idx];
                      final isMe = msg.senderType == 'mosque_admin';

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
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                          ),
                          decoration: BoxDecoration(
                            color: isMe
                                ? primary
                                : MihrabGlass.cardFill(context),
                            borderRadius: BorderRadiusDirectional.only(
                              topStart: const Radius.circular(18),
                              topEnd: const Radius.circular(18),
                              bottomStart: Radius.circular(isMe ? 4 : 18),
                              bottomEnd: Radius.circular(isMe ? 18 : 4),
                            ),
                            border: isMe
                                ? null
                                : Border.all(
                                    color: primary.withValues(
                                      alpha: isDark ? 0.34 : 0.24,
                                    ),
                                  ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMe && msg.senderName.trim().isNotEmpty) ...[
                                Text(
                                  msg.senderName,
                                  style: AppTypography.font(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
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
                                    fontSize: 10.5,
                                    color: isMe
                                        ? Colors.white70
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

          // شريط كتابة الرسالة الزجاجي
          Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              6,
              14,
              keyboardOpen ? 10 : widget.bottomPadding + 10,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
              decoration: BoxDecoration(
                color: MihrabGlass.cardFill(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: primary.withValues(alpha: isDark ? 0.44 : 0.32),
                  width: 1.15,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('adminChatInputField'),
                      controller: _chatController,
                      minLines: 1,
                      maxLines: 3,
                      style: AppTypography.font(
                        fontSize: 13.8,
                        color: textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة...',
                        hintStyle: AppTypography.font(
                          fontSize: 13.2,
                          color: textSecondary,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onSubmitted: (_) => _sendAdminMessage(data, student),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: const ValueKey('adminChatSendButton'),
                      customBorder: const CircleBorder(),
                      onTap: () => _sendAdminMessage(data, student),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.send_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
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
