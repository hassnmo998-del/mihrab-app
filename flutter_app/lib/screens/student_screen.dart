import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/models.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../presentation/widgets/mihrab_responsive.dart';
import '../services/data_service.dart';
import '../widgets/code_scanner_dialog.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'student/tabs/student_attendance_tab.dart';
import 'student/tabs/student_contact_tab.dart';
import 'student/tabs/student_points_tab.dart';
import 'student/tabs/student_progress_tab.dart';
import 'student/tabs/student_rewards_tab.dart';
import 'student/tabs/student_trips_tab.dart';
import 'student/widgets/student_header_banner.dart';
import 'student/widgets/student_locked_view.dart';
import 'student/widgets/student_multi_profile_bar.dart';

enum _StudentSectionId {
  progress,
  attendance,
  rewards,
  points,
  trips,
  contact,
}

class _StudentSectionEntry {
  final _StudentSectionId id;
  final String title;
  final IconData icon;
  final Color accent;
  final String? badge;

  const _StudentSectionEntry({
    required this.id,
    required this.title,
    required this.icon,
    required this.accent,
    this.badge,
  });
}

/// شاشة الطالب وولي الأمر بالتصميم الموحّد الجديد:
/// - ترويسة علوية متدرّجة تحوي التبديل السريع بين الأبناء، هوية الطالب، الباركود، وملخصاً ثلاثياً (النقاط • الحفظ • الترتيب).
/// - 6 أقسام رئيسية في بطاقات زجاجية هادئة (بلا شريط تبويبات مزدحم) مع حفظ موضع التمرير ورجوع سلس.
class StudentScreen extends StatefulWidget {
  final ActiveSession? session;
  final double bottomPadding;

  const StudentScreen({
    super.key,
    this.session,
    this.bottomPadding = 20,
  });

  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  _StudentSectionId? _openSection;
  ScrollController _hubScrollController = ScrollController();
  double _savedHubScrollOffset = 0.0;

  @override
  void dispose() {
    _hubScrollController.dispose();
    super.dispose();
  }

  void _open(_StudentSectionId id) {
    if (_hubScrollController.hasClients) {
      _savedHubScrollOffset = _hubScrollController.offset;
    }
    setState(() => _openSection = id);
  }

  void _close() {
    _hubScrollController.dispose();
    _hubScrollController = ScrollController(
      initialScrollOffset: _savedHubScrollOffset,
    );
    setState(() => _openSection = null);
  }

  void _openAddStudentDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => CodeScannerDialog(
        targetRole: 'student',
        onSessionUnlocked: (_) {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  void _handleUnlinkStudent(
    BuildContext context,
    ActiveSession session,
    DataService data,
  ) {
    final studentId = session.studentId ?? session.code;
    data.removeStudentSession(studentId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم إلغاء ربط ملف (${session.name})'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final studentSessions = data.getStudentSessions();
    final active = data.getActiveStudentSession() ??
        data.getSessionForRole('student') ??
        widget.session ??
        data.currentSession;

    final isStudentSession = active != null && active.role == 'student';
    Student? currentStudent;

    if (isStudentSession && active.studentId != null) {
      currentStudent = data
          .getStudents()
          .where((s) => s.id == active.studentId)
          .firstOrNull;
    }
    if (isStudentSession && currentStudent == null && active.code.isNotEmpty) {
      currentStudent =
          data.getStudents().where((s) => s.code == active.code).firstOrNull;
    }

    if (isStudentSession && currentStudent == null && active.code.isNotEmpty) {
      currentStudent = Student(
        id: active.studentId ?? 'std-${active.code}',
        mosqueId: active.mosqueId ?? '',
        halaqaId: active.halaqaId ?? '',
        sheikhId: active.sheikhId,
        fullName: active.name,
        gender: active.gender ?? 'male',
        phone: '',
        code: active.code,
      );
    }

    if (!isStudentSession ||
        currentStudent == null ||
        studentSessions.isEmpty) {
      return Material(
        color: theme.scaffoldBackgroundColor,
        child: StudentLockedView(
          isDark: isDark,
          onSessionUnlocked: () => setState(() {}),
        ),
      );
    }

    final student = currentStudent;

    final mosque = data.getMosques().firstWhere(
          (m) => m.id == student.mosqueId,
          orElse: () => Mosque(
            id: '',
            name: 'المسجد',
            city: 'دمشق',
            gender: student.gender,
            accessCode: '',
          ),
        );

    final halaqat = data.getHalaqat(mosqueId: student.mosqueId);
    final currentHalaqa = halaqat.firstWhere(
      (h) => h.id == student.halaqaId,
      orElse: () => Halaqa(
        id: '',
        mosqueId: student.mosqueId,
        name: 'الحلقة القرآنية',
      ),
    );

    final sheikhs = data.getSheikhs(mosqueId: student.mosqueId);
    final currentSheikh = sheikhs.firstWhere(
      (s) => s.id == student.sheikhId || s.id == currentHalaqa.sheikhId,
      orElse: () => Sheikh(
        id: '',
        mosqueId: student.mosqueId,
        fullName: 'المشرف',
        code: '',
      ),
    );

    final logs = data.getStudentPointsLog(student.id);
    final overallProg = data.getStudentOverallQuranProgress(student.id);
    final quranProgress = (overallProg['progress'] as double?) ?? 0.0;
    final completedAjza = (overallProg['completedAjza'] as int?) ?? 0;

    final attendanceSummary = data.getStudentAttendanceSummary(student.id);
    final attendanceTotal = (attendanceSummary['total'] as int?) ?? 0;
    final attendanceRate = (attendanceSummary['attendanceRate'] as String?) ?? '0';

    final availableRewardsCount = data
        .getRewards(mosqueId: student.mosqueId)
        .where((r) => r.isActive)
        .length;
    final tripsCount = data.getTrips(studentId: student.id).length;
    final messagesCount = data.getStudentMessages(student.id).length;

    // ترتيب الطالب العام ضمن نفس الفرع (مطابق للعرض الافتراضي في شاشة «الأبطال»)
    final rankings = data.getRankings(
      gender: data.branchOfMosque(student.mosqueId),
    );
    final rankIdx = rankings.indexWhere(
      (item) => (item['student'] as Student).id == student.id,
    );
    final int? myRank = rankIdx != -1
        ? ((rankings[rankIdx]['rank'] as int?) ?? (rankIdx + 1))
        : null;

    final sections = <_StudentSectionEntry>[
      _StudentSectionEntry(
        id: _StudentSectionId.progress,
        title: 'الحفظ والمناهج',
        icon: Icons.auto_stories_outlined,
        accent: const Color(0xFF2D8A68),
        badge: '$completedAjza / 30 جزء',
      ),
      _StudentSectionEntry(
        id: _StudentSectionId.attendance,
        title: 'الحضور والالتزام',
        icon: Icons.event_available_outlined,
        accent: const Color(0xFF3E6B89),
        badge: attendanceTotal > 0 ? '$attendanceRate%' : null,
      ),
      _StudentSectionEntry(
        id: _StudentSectionId.rewards,
        title: 'الجوائز',
        icon: Icons.card_giftcard_outlined,
        accent: const Color(0xFFB5832B),
        badge: availableRewardsCount > 0 ? '$availableRewardsCount' : null,
      ),
      _StudentSectionEntry(
        id: _StudentSectionId.points,
        title: 'سجل النقاط',
        icon: Icons.stars_outlined,
        accent: const Color(0xFF9B5B78),
        badge: '${student.totalPoints} نقطة',
      ),
      _StudentSectionEntry(
        id: _StudentSectionId.trips,
        title: 'الرحلات والأنشطة',
        icon: Icons.directions_bus_outlined,
        accent: const Color(0xFF3A7CA5),
        badge: tripsCount > 0 ? '$tripsCount' : null,
      ),
      _StudentSectionEntry(
        id: _StudentSectionId.contact,
        title: 'التواصل',
        icon: Icons.mail_outline_rounded,
        accent: const Color(0xFF5A67A8),
        badge: messagesCount > 0 ? '$messagesCount' : null,
      ),
    ];

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: PopScope(
        canPop: _openSection == null,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_openSection != null) _close();
        },
        child: _openSection == null
            ? _buildHub(
                context: context,
                data: data,
                student: student,
                mosque: mosque,
                halaqa: currentHalaqa,
                sheikh: currentSheikh,
                studentSessions: studentSessions,
                activeSession: active,
                myRank: myRank,
                quranProgress: quranProgress,
                completedAjza: completedAjza,
                isDark: isDark,
                sections: sections,
              )
            : _buildOpenedSection(
                openId: _openSection!,
                student: student,
                halaqa: currentHalaqa,
                sheikh: currentSheikh,
                logs: logs,
                isDark: isDark,
              ),
      ),
    );
  }

  Widget _buildHub({
    required BuildContext context,
    required DataService data,
    required Student student,
    required Mosque mosque,
    required Halaqa halaqa,
    required Sheikh sheikh,
    required List<ActiveSession> studentSessions,
    required ActiveSession activeSession,
    required int? myRank,
    required double quranProgress,
    required int completedAjza,
    required bool isDark,
    required List<_StudentSectionEntry> sections,
  }) {
    return RefreshIndicator(
      onRefresh: () => data.syncWithSupabase(),
      child: SingleChildScrollView(
        key: const ValueKey('studentHubScroll'),
        controller: _hubScrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StudentHeaderBanner(
              student: student,
              mosque: mosque,
              halaqa: halaqa,
              sheikh: sheikh,
              myRank: myRank,
              quranProgress: quranProgress,
              completedAjza: completedAjza,
              isDark: isDark,
              topBar: StudentMultiProfileBar(
                studentSessions: studentSessions,
                activeSession: activeSession,
                students: data.getStudents(),
                mosques: data.getMosques(),
                halaqat: data.getHalaqat(),
                isDark: isDark,
                onSelectStudent: (id) => data.setActiveStudent(id),
                onAddStudent: () => _openAddStudentDialog(context),
                onUnlinkStudent: (sess) =>
                    _handleUnlinkStudent(context, sess, data),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                widget.bottomPadding + 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: MihrabResponsiveGrid(
                    maxColumns: 3,
                    twoColAt: 640,
                    threeColAt: 960,
                    horizontalGap: 12,
                    verticalGap: 10,
                    children: [
                      for (final section in sections)
                        _StudentHubSectionCard(
                          key: ValueKey('studentSectionCard_${section.id.name}'),
                          entry: section,
                          isDark: isDark,
                          onTap: () => _open(section.id),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOpenedSection({
    required _StudentSectionId openId,
    required Student student,
    required Halaqa halaqa,
    required Sheikh sheikh,
    required List<PointsLog> logs,
    required bool isDark,
  }) {
    switch (openId) {
      case _StudentSectionId.progress:
        return StudentProgressTab(
          student: student,
          logs: logs,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _StudentSectionId.attendance:
        return StudentAttendanceTab(
          student: student,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _StudentSectionId.rewards:
        return StudentRewardsTab(
          student: student,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _StudentSectionId.points:
        return StudentPointsTab(
          logs: logs,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _StudentSectionId.trips:
        return StudentTripsTab(
          student: student,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _StudentSectionId.contact:
        return StudentContactTab(
          student: student,
          sheikh: sheikh,
          halaqa: halaqa,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
    }
  }
}

class _StudentHubSectionCard extends StatelessWidget {
  final _StudentSectionEntry entry;
  final bool isDark;
  final VoidCallback onTap;

  const _StudentHubSectionCard({
    super.key,
    required this.entry,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;

    return AdminCalmCard(
      onTap: onTap,
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: MihrabGlass.cardFill(context, tint: entry.accent),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: entry.accent.withValues(alpha: isDark ? 0.60 : 0.45),
                width: 1.15,
              ),
            ),
            child: Icon(entry.icon, size: 20, color: entry.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.font(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                height: 1.25,
                color: textPrimary,
              ),
            ),
          ),
          if (entry.badge != null) ...[
            const SizedBox(width: 8),
            Text(
              entry.badge!,
              style: AppTypography.font(
                fontSize: 12.2,
                fontWeight: FontWeight.w800,
                color: primary.withValues(alpha: isDark ? 0.88 : 0.82),
              ),
            ),
          ],
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_left_rounded,
            size: 19,
            color: primary.withValues(alpha: isDark ? 0.68 : 0.60),
          ),
        ],
      ),
    );
  }
}
