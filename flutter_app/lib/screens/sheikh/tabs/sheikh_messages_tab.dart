import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/profile_image_picker.dart';
import '../../../services/data_service.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

class SheikhMessagesTab extends StatefulWidget {
  final Sheikh sheikh;
  final List<Halaqa> halaqat;
  final bool isDark;
  final VoidCallback? onBack;
  final double bottomPadding;

  const SheikhMessagesTab({
    super.key,
    required this.sheikh,
    required this.halaqat,
    this.isDark = false,
    this.onBack,
    this.bottomPadding = 20,
  });

  @override
  State<SheikhMessagesTab> createState() => _SheikhMessagesTabState();
}

class _SheikhMessagesTabState extends State<SheikhMessagesTab> {
  Student? _selectedStudent;
  final TextEditingController _chatController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  ScrollController? _listScrollController;
  double _savedListOffset = 0;

  @override
  void initState() {
    super.initState();
    _listScrollController = ScrollController();
  }

  @override
  void dispose() {
    _chatController.dispose();
    _chatScrollController.dispose();
    _listScrollController?.dispose();
    super.dispose();
  }

  void _openChat(Student s) {
    if (_listScrollController?.hasClients == true) {
      _savedListOffset = _listScrollController!.offset;
    }
    setState(() => _selectedStudent = s);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _closeChat() {
    _listScrollController?.dispose();
    _listScrollController =
        ScrollController(initialScrollOffset: _savedListOffset);
    setState(() => _selectedStudent = null);
  }

  void _scrollToBottom() {
    if (_chatScrollController.hasClients) {
      _chatScrollController.animateTo(
        _chatScrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  void _sendSheikhMessage(DataService data, Student student) {
    final text = _chatController.text.trim();
    if (text.isEmpty) return;

    data.sendMessage(
      studentId: student.id,
      halaqaId: student.halaqaId,
      senderType: 'sheikh',
      senderName: 'فضيلة الشيخ ${widget.sheikh.fullName}',
      content: text,
      messageType: 'note',
    );

    _chatController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final students = data.getStudents(sheikhId: widget.sheikh.id);
    final theme = Theme.of(context);
    final isDark = widget.isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (_selectedStudent == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionHeader(
            title: 'التواصل',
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
                            'لا يوجد طلاب مسجلون لديك حالياً',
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
                      verticalGap: 10,
                      itemCount: students.length,
                      itemBuilder: (context, idx) {
                        final s = students[idx];
                        final msgs = data.getStudentMessages(s.id);
                        final lastMsg = msgs.isNotEmpty ? msgs.last : null;

                        return AdminCalmCard(
                          onTap: () => _openChat(s),
                          padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                          child: Row(
                            children: [
                              ProfileImagePicker(
                                radius: 21,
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
                                              color: textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (lastMsg != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        lastMsg.content,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.font(
                                          fontSize: 12.2,
                                          color: textSecondary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.chevron_left_rounded,
                                size: 20,
                                color: primary.withValues(alpha: 0.72),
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

    // واجهة المحادثة الداخلية بالستايل الزجاجي الموحّد
    final student = _selectedStudent!;
    final messages = List.of(data.getStudentMessages(student.id))
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeChat();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: MihrabGlass.pageTopGradient(context),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                AdminHeaderIconPill(
                  key: const ValueKey('sheikhChatBackButton'),
                  tooltip: 'رجوع',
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
                      Text(
                        'ولي الأمر / الطالب',
                        style: AppTypography.font(
                          fontSize: 11.5,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      'ابدأ المحادثة بكتابة رسالة أدناه',
                      style: AppTypography.font(
                        fontSize: 13.5,
                        color: textSecondary,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _chatScrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, idx) {
                      final msg = messages[idx];
                      final isMe = msg.senderType == 'sheikh';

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
                                      alpha: isDark ? 0.28 : 0.16,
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

          // شريط الإرسال الزجاجي السفلي
          Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              6,
              14,
              widget.bottomPadding > 20 ? widget.bottomPadding - 4 : 14,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('sheikhChatInputField'),
                    controller: _chatController,
                    style: AppTypography.font(fontSize: 13.5, color: textPrimary),
                    decoration: adminInputDecoration(
                      context,
                      label: 'اكتب رسالتك...',
                    ),
                    onSubmitted: (_) => _sendSheikhMessage(data, student),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: primary,
                  shape: const CircleBorder(),
                  child: IconButton(
                    key: const ValueKey('sheikhChatSendButton'),
                    tooltip: 'إرسال',
                    color: Colors.white,
                    icon: const Icon(Icons.send_rounded, size: 19),
                    onPressed: () => _sendSheikhMessage(data, student),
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
