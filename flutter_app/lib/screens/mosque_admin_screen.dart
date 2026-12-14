import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/models.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../presentation/widgets/mihrab_responsive.dart';
import '../services/data_service.dart';
import 'admin/tabs/admin_courses_tab.dart';
import 'admin/tabs/admin_design_studio_tab.dart';
import 'admin/tabs/admin_events_tab.dart';
import 'admin/tabs/admin_halaqat_tab.dart';
import 'admin/tabs/admin_initiatives_tab.dart';
import 'admin/tabs/admin_messages_tab.dart';
import 'admin/tabs/admin_overview_tab.dart';
import 'admin/tabs/admin_rewards_tab.dart';
import 'admin/tabs/admin_sheikhs_tab.dart';
import 'admin/tabs/admin_students_tab.dart';
import 'admin/tabs/admin_tracks_tab.dart';
import 'admin/tabs/admin_trips_tab.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'admin/widgets/admin_header_banner.dart';
import 'admin/widgets/admin_locked_view.dart';

enum _AdminSectionId {
  sheikhs,
  halaqat,
  students,
  courses,
  messages,
  tracks,
  initiatives,
  trips,
  rewards,
  events,
  overview,
  designStudio,
}

class _AdminSectionEntry {
  final _AdminSectionId id;
  final String title;
  final IconData icon;
  final Color accent;
  final int? count;

  const _AdminSectionEntry({
    required this.id,
    required this.title,
    required this.icon,
    required this.accent,
    this.count,
  });
}

/// شاشة إدارة المسجد بالتصميم الموحّد الجديد:
/// - ترويسة علوية بتدرّج مدمج تحمل اسم المسجد وأزراره السريعة (إعداد التبرع، تعديل، القسم النسائي، باركود الإدارة، باركود الصراف).
/// - أقسام الإدارة الـ 12 في بطاقات زجاجية موحّدة بلا فواصل ولا شريط تبويبات أفقي.
/// - عند الدخول لأي قسم تختفي ترويسة المسجد وتحلّ محلّها ترويسة القسم وأزراره الخاصة مع دعم الرجوع السلس.
class MosqueAdminScreen extends StatefulWidget {
  final ActiveSession? session;
  final double bottomPadding;

  const MosqueAdminScreen({
    super.key,
    this.session,
    this.bottomPadding = 20,
  });

  @override
  State<MosqueAdminScreen> createState() => _MosqueAdminScreenState();
}

class _MosqueAdminScreenState extends State<MosqueAdminScreen> {
  _AdminSectionId? _openSection;
  ScrollController _hubScrollController = ScrollController();
  double _savedHubScrollOffset = 0.0;

  @override
  void dispose() {
    _hubScrollController.dispose();
    super.dispose();
  }

  void _open(_AdminSectionId id) {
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

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final session = data.getSessionForRole('mosque_admin') ??
        widget.session ??
        data.currentSession;

    final isUnlocked = session != null && session.role == 'mosque_admin';
    final mosqueId = session?.mosqueId ?? '';
    final mosque = data.getMosques().where((m) => m.id == mosqueId).firstOrNull;

    if (!isUnlocked || mosque == null || mosque.accessCode.isEmpty) {
      return AdminLockedView(
        isDark: isDark,
        onSessionUnlocked: () => setState(() {}),
      );
    }

    final sheikhs = data.getSheikhs(mosqueId: mosque.id);
    final halaqat = data.getHalaqat(mosqueId: mosque.id);
    final students = data.getStudents(mosqueId: mosque.id);
    final courses = data.getIntensiveCourses(mosqueId: mosque.id);
    final initiatives = data.getInitiatives(mosqueId: mosque.id);
    final trips = data.getTrips(mosqueId: mosque.id);
    final tracks =
        data.getRecitationTracks(mosqueId: mosque.id, activeOnly: false);
    final rewards =
        data.getRewards(mosqueId: mosque.id).where((r) => r.isActive).toList();
    final events = data
        .getCommunityEvents(mosqueId: mosque.id)
        .where((e) => e.eventStatus != 'archived')
        .toList();
    final activeChatsCount = students.where((s) {
      return data.getStudentMessages(s.id).any(
            (m) =>
                m.messageType == 'admin_chat' ||
                m.senderType == 'mosque_admin',
          );
    }).length;

    final isFemale = mosque.isWomenSection;
    final sections = <_AdminSectionEntry>[
      _AdminSectionEntry(
        id: _AdminSectionId.sheikhs,
        title: isFemale ? 'معلمات المسجد' : 'مشايخ المسجد',
        icon: Icons.people_outline_rounded,
        accent: const Color(0xFF2B7A78),
        count: sheikhs.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.halaqat,
        title: 'حلقات المسجد',
        icon: Icons.menu_book_rounded,
        accent: const Color(0xFFB5832B),
        count: halaqat.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.students,
        title: isFemale ? 'طالبات المسجد' : 'طلاب المسجد',
        icon: Icons.school_outlined,
        accent: const Color(0xFF3E6B89),
        count: students.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.courses,
        title: 'الدورات',
        icon: Icons.workspace_premium_outlined,
        accent: const Color(0xFF8C5E3C),
        count: courses.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.messages,
        title: isFemale ? 'رسائل الطالبات' : 'رسائل الطلاب',
        icon: Icons.mail_outline_rounded,
        accent: const Color(0xFF5A67A8),
        count: activeChatsCount,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.tracks,
        title: 'المتون والمناهج',
        icon: Icons.auto_stories_outlined,
        accent: const Color(0xFF2D8A68),
        count: tracks.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.initiatives,
        title: 'المبادرات',
        icon: Icons.flag_outlined,
        accent: const Color(0xFF9B5B78),
        count: initiatives.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.trips,
        title: 'الرحلات',
        icon: Icons.directions_bus_outlined,
        accent: const Color(0xFF3A7CA5),
        count: trips.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.rewards,
        title: 'الجوائز',
        icon: Icons.card_giftcard_outlined,
        accent: const Color(0xFFC27D38),
        count: rewards.length,
      ),
      _AdminSectionEntry(
        id: _AdminSectionId.events,
        title: 'الفعاليات العامة',
        icon: Icons.event_available_outlined,
        accent: const Color(0xFF4F772D),
        count: events.length,
      ),
      const _AdminSectionEntry(
        id: _AdminSectionId.overview,
        title: 'جدول المتابعة الشاملة',
        icon: Icons.table_chart_outlined,
        accent: Color(0xFF5D6D7E),
      ),
      const _AdminSectionEntry(
        id: _AdminSectionId.designStudio,
        title: 'تصميم البطاقات',
        icon: Icons.palette_outlined,
        accent: Color(0xFF7D5BA6),
      ),
    ];

    return PopScope(
      canPop: _openSection == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_openSection != null) _close();
      },
      child: _openSection == null
          ? _buildHub(
              context: context,
              data: data,
              mosque: mosque,
              isDark: isDark,
              sections: sections,
            )
          : _buildOpenedSection(
              context: context,
              mosque: mosque,
              isDark: isDark,
              sheikhs: sheikhs,
              halaqat: halaqat,
              students: students,
              openId: _openSection!,
            ),
    );
  }

  Widget _buildHub({
    required BuildContext context,
    required DataService data,
    required Mosque mosque,
    required bool isDark,
    required List<_AdminSectionEntry> sections,
  }) {
    return RefreshIndicator(
      onRefresh: () => data.syncWithSupabase(),
      child: SingleChildScrollView(
        key: const ValueKey('mosqueAdminHubScroll'),
        controller: _hubScrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminHeaderBanner(
              mosque: mosque,
              isDark: isDark,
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
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: MihrabResponsiveGrid(
                    maxColumns: 3,
                    twoColAt: 640,
                    threeColAt: 980,
                    horizontalGap: 12,
                    verticalGap: 10,
                    children: [
                      for (final section in sections)
                        _AdminHubSectionCard(
                          key: ValueKey('adminSectionCard_${section.id.name}'),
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
    required BuildContext context,
    required Mosque mosque,
    required bool isDark,
    required List<Sheikh> sheikhs,
    required List<Halaqa> halaqat,
    required List<Student> students,
    required _AdminSectionId openId,
  }) {
    switch (openId) {
      case _AdminSectionId.sheikhs:
        return AdminSheikhsTab(
          mosque: mosque,
          sheikhs: sheikhs,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.halaqat:
        return AdminHalaqatTab(
          mosque: mosque,
          halaqat: halaqat,
          sheikhs: sheikhs,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.students:
        return AdminStudentsTab(
          mosque: mosque,
          students: students,
          halaqat: halaqat,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.courses:
        return AdminCoursesTab(
          mosque: mosque,
          sheikhs: sheikhs,
          halaqat: halaqat,
          allStudents: students,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.messages:
        return AdminMessagesTab(
          mosque: mosque,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.tracks:
        return AdminTracksTab(
          mosque: mosque,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.initiatives:
        return AdminInitiativesTab(
          mosque: mosque,
          sheikhs: sheikhs,
          halaqat: halaqat,
          allStudents: students,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.trips:
        return AdminTripsTab(
          mosque: mosque,
          halaqat: halaqat,
          students: students,
          sheikhs: sheikhs,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.rewards:
        return AdminRewardsTab(
          mosque: mosque,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.events:
        return AdminEventsTab(
          mosque: mosque,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.overview:
        return AdminOverviewTab(
          mosque: mosque,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _AdminSectionId.designStudio:
        return AdminDesignStudioTab(
          mosque: mosque,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
    }
  }
}

class _AdminHubSectionCard extends StatelessWidget {
  final _AdminSectionEntry entry;
  final bool isDark;
  final VoidCallback onTap;

  const _AdminHubSectionCard({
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
          if (entry.count != null) ...[
            const SizedBox(width: 8),
            Text(
              '${entry.count}',
              style: AppTypography.font(
                fontSize: 12.5,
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
