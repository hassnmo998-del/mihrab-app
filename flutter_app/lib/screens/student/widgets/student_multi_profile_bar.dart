import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../widgets/app_user_avatar.dart';
import '../../admin/widgets/admin_glass_sheets.dart';

/// شريط التبديل الزجاجي المدمج بين ملفات الأبناء (أعلى ترويسة شاشة الطالب).
class StudentMultiProfileBar extends StatelessWidget {
  final List<ActiveSession> studentSessions;
  final ActiveSession? activeSession;
  final List<Student> students;
  final List<Mosque> mosques;
  final List<Halaqa> halaqat;
  final bool isDark;
  final Function(String studentId) onSelectStudent;
  final VoidCallback onAddStudent;
  final Function(ActiveSession session) onUnlinkStudent;

  const StudentMultiProfileBar({
    super.key,
    required this.studentSessions,
    required this.activeSession,
    required this.students,
    required this.mosques,
    required this.halaqat,
    required this.isDark,
    required this.onSelectStudent,
    required this.onAddStudent,
    required this.onUnlinkStudent,
  });

  Student? _findStudent(ActiveSession session) {
    if (session.studentId != null) {
      final match = students.where((s) => s.id == session.studentId).firstOrNull;
      if (match != null) return match;
    }
    return students.where((s) => s.code == session.code).firstOrNull;
  }

  Future<void> _confirmUnlink(
    BuildContext context,
    ActiveSession session,
    String studentName,
  ) async {
    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'إلغاء ربط الملف',
      message:
          'هل تريد إلغاء ربط ملف ($studentName) من هذا الجهاز؟\nلن تُحذف بيانات الطالب من المسجد، ويمكنك إعادة ربطه في أي وقت عبر الباركود.',
      confirmLabel: 'إلغاء الربط',
      cancelLabel: 'تراجع',
      isDanger: true,
      icon: Icons.person_remove_outlined,
    );
    if (confirmed == true) {
      onUnlinkStudent(session);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveDark = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary =
        effectiveDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = effectiveDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final count = studentSessions.length;

    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int index = 0; index < count; index++) ...[
                    if (index > 0) const SizedBox(width: 8),
                    Builder(
                      builder: (context) {
                        final session = studentSessions[index];
                        final student = _findStudent(session);
                        final studentId = session.studentId ?? session.code;
                        final isActive = (activeSession?.studentId != null &&
                                session.studentId == activeSession!.studentId) ||
                            session.code == activeSession?.code;
                        final studentName = student?.fullName ?? session.name;

                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: ValueKey('studentProfilePill_$studentId'),
                            onTap: () {
                              if (!isActive) onSelectStudent(studentId);
                            },
                            onLongPress: () =>
                                _confirmUnlink(context, session, studentName),
                            borderRadius: BorderRadius.circular(14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
                              decoration: BoxDecoration(
                                color: MihrabGlass.cardFill(
                                  context,
                                  highlighted: isActive,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: MihrabGlass.glowingBorder(
                                    context,
                                    highlighted: isActive,
                                  ),
                                  width: isActive ? 1.45 : 1.05,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppUserAvatar(
                                    radius: 11,
                                    name: studentName,
                                    imageUrl: student?.profileImageUrl,
                                    role: 'student',
                                  ),
                                  const SizedBox(width: 7),
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 140),
                                    child: Text(
                                      studentName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.font(
                                        fontSize: 12.6,
                                        fontWeight: isActive
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: isActive
                                            ? (effectiveDark
                                                ? Colors.white
                                                : primary)
                                            : textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  GestureDetector(
                                    onTap: () => _confirmUnlink(
                                      context,
                                      session,
                                      studentName,
                                    ),
                                    behavior: HitTestBehavior.opaque,
                                    child: Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 14,
                                        color: textSecondary.withValues(
                                          alpha: 0.72,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          AdminHeaderActionPill(
            key: const ValueKey('studentAddChildButton'),
            label: 'إضافة ابن',
            icon: Icons.person_add_alt_1_rounded,
            onTap: onAddStudent,
          ),
        ],
      ),
    );
  }
}
