import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/models.dart';
import '../presentation/widgets/mihrab_glass.dart';
import '../presentation/widgets/mihrab_responsive.dart';
import '../services/data_service.dart';
import 'admin/widgets/admin_glass_sheets.dart';
import 'sheikh/tabs/sheikh_attendance_tab.dart';
import 'sheikh/tabs/sheikh_events_tab.dart';
import 'sheikh/tabs/sheikh_initiatives_tab.dart';
import 'sheikh/tabs/sheikh_memorization_tab.dart';
import 'sheikh/tabs/sheikh_messages_tab.dart';
import 'sheikh/tabs/sheikh_overview_tab.dart';
import 'sheikh/tabs/sheikh_students_tab.dart';
import 'sheikh/tabs/sheikh_tracks_tab.dart';
import 'sheikh/tabs/sheikh_trips_tab.dart';
import 'sheikh/widgets/sheikh_header_banner.dart';
import 'sheikh/widgets/sheikh_locked_view.dart';

enum _SheikhSectionId {
  attendance,
  students,
  memorization,
  initiatives,
  tracks,
  trips,
  events,
  messages,
  overview,
}

class _SheikhSectionEntry {
  final _SheikhSectionId id;
  final String title;
  final IconData icon;
  final Color accent;
  final int? count;

  const _SheikhSectionEntry({
    required this.id,
    required this.title,
    required this.icon,
    required this.accent,
    this.count,
  });
}

/// شاشة إدارة الحلقة بالتصميم الموحّد الجديد:
/// - ترويسة علوية بتدرّج مدمج تحمل اسم المحفظ وملخص حلقاته وطلابه + باركود المحفظ.
/// - أقسام الحلقة الـ 9 في بطاقات زجاجية موحّدة بلا فواصل ولا شريط تبويبات أفقي.
/// - عند الدخول لأي قسم تحلّ ترويسة القسم وأزراره محلّ الترويسة الرئيسية مع حفظ موضع التمرير والرجوع السلس.
class SheikhScreen extends StatefulWidget {
  final ActiveSession? session;
  final double bottomPadding;

  const SheikhScreen({
    super.key,
    this.session,
    this.bottomPadding = 20,
  });

  @override
  State<SheikhScreen> createState() => _SheikhScreenState();
}

class _SheikhScreenState extends State<SheikhScreen> {
  _SheikhSectionId? _openSection;
  String? _preselectedTrackId;
  ScrollController _hubScrollController = ScrollController();
  double _savedHubScrollOffset = 0.0;

  @override
  void dispose() {
    _hubScrollController.dispose();
    super.dispose();
  }

  void _open(_SheikhSectionId id, {String? trackId}) {
    if (_hubScrollController.hasClients) {
      _savedHubScrollOffset = _hubScrollController.offset;
    }
    setState(() {
      _preselectedTrackId = trackId;
      _openSection = id;
    });
  }

  void _close() {
    _hubScrollController.dispose();
    _hubScrollController = ScrollController(
      initialScrollOffset: _savedHubScrollOffset,
    );
    setState(() {
      _preselectedTrackId = null;
      _openSection = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final session = data.getSessionForRole('sheikh') ??
        widget.session ??
        data.currentSession;

    final isUnlocked = session != null && session.role == 'sheikh';
    final sheikhId = session?.sheikhId ?? '';

    final activeSheikh = data
        .getSheikhs()
        .where(
          (s) => s.id == sheikhId || (session != null && s.code == session.code),
        )
        .firstOrNull;

    if (!isUnlocked || activeSheikh == null) {
      return SheikhLockedView(
        isDark: isDark,
        onSessionUnlocked: () => setState(() {}),
      );
    }

    final sheikh = activeSheikh;
    final sheikhs = data.getSheikhs(mosqueId: sheikh.mosqueId);
    final halaqat = data.getHalaqat(sheikhId: sheikh.id);
    final students = data.getStudents(sheikhId: sheikh.id);
    final sheikhHalaqaIds = halaqat.map((h) => h.id).toSet();

    final todayRecitationsCount =
        data.getTodayMemorizations(sheikhId: sheikh.id).length;
    final initiativesCount = data
        .getInitiatives(mosqueId: sheikh.mosqueId, activeOnly: true)
        .where(
          (init) =>
              init.halaqaIds.isEmpty ||
              init.halaqaIds.any((id) => sheikhHalaqaIds.contains(id)),
        )
        .length;
    final tracksCount = data
        .getRecitationTracks(mosqueId: sheikh.mosqueId, activeOnly: false)
        .where(
          (t) =>
              t.targetHalaqaIds.isEmpty ||
              t.targetHalaqaIds.any((id) => sheikhHalaqaIds.contains(id)),
        )
        .length;
    final tripsCount = data
        .getTrips()
        .where(
          (t) =>
              t.halaqaIds.isEmpty ||
              t.halaqaIds.any((id) => sheikhHalaqaIds.contains(id)),
        )
        .length;
    final eventsCount = data
        .getCommunityEvents()
        .where(
          (e) =>
              e.involvesSheikh(sheikhId: sheikh.id, name: sheikh.fullName) &&
              e.eventStatus != 'archived',
        )
        .length;
    final activeChatsCount = students.where((s) {
      return data
          .getStudentMessages(s.id)
          .any((m) => m.messageType == 'sheikh_chat' || m.senderType == 'sheikh');
    }).length;

    final sections = <_SheikhSectionEntry>[
      _SheikhSectionEntry(
        id: _SheikhSectionId.attendance,
        title: 'رصد الحضور',
        icon: Icons.check_circle_outline_rounded,
        accent: const Color(0xFF2D8A68),
        count: students.length,
      ),
      _SheikhSectionEntry(
        id: _SheikhSectionId.students,
        title: 'طلاب الحلقة',
        icon: Icons.groups_outlined,
        accent: const Color(0xFF3E6B89),
        count: students.length,
      ),
      _SheikhSectionEntry(
        id: _SheikhSectionId.memorization,
        title: 'التسميع',
        icon: Icons.menu_book_rounded,
        accent: const Color(0xFFB5832B),
        count: todayRecitationsCount,
      ),
      _SheikhSectionEntry(
        id: _SheikhSectionId.initiatives,
        title: 'المبادرات',
        icon: Icons.flag_outlined,
        accent: const Color(0xFF9B5B78),
        count: initiativesCount,
      ),
      _SheikhSectionEntry(
        id: _SheikhSectionId.tracks,
        title: 'المناهج الخاصة بالحلقة',
        icon: Icons.auto_stories_outlined,
        accent: const Color(0xFF2B7A78),
        count: tracksCount,
      ),
      _SheikhSectionEntry(
        id: _SheikhSectionId.trips,
        title: 'رحلات وأنشطة الحلقة',
        icon: Icons.directions_bus_outlined,
        accent: const Color(0xFF3A7CA5),
        count: tripsCount,
      ),
      _SheikhSectionEntry(
        id: _SheikhSectionId.events,
        title: 'إدارة مجالسي العامة',
        icon: Icons.event_available_outlined,
        accent: const Color(0xFF4F772D),
        count: eventsCount,
      ),
      _SheikhSectionEntry(
        id: _SheikhSectionId.messages,
        title: 'التواصل',
        icon: Icons.mail_outline_rounded,
        accent: const Color(0xFF5A67A8),
        count: activeChatsCount,
      ),
      const _SheikhSectionEntry(
        id: _SheikhSectionId.overview,
        title: 'جدول المتابعة الشاملة',
        icon: Icons.table_chart_outlined,
        accent: Color(0xFF5D6D7E),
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
              sheikh: sheikh,
              mosqueName: session.mosqueName ?? 'المسجد',
              halaqatCount: halaqat.length,
              studentsCount: students.length,
              isDark: isDark,
              sections: sections,
            )
          : _buildOpenedSection(
              sheikh: sheikh,
              sheikhs: sheikhs,
              halaqat: halaqat,
              students: students,
              isDark: isDark,
              openId: _openSection!,
            ),
    );
  }

  Widget _buildHub({
    required BuildContext context,
    required DataService data,
    required Sheikh sheikh,
    required String mosqueName,
    required int halaqatCount,
    required int studentsCount,
    required bool isDark,
    required List<_SheikhSectionEntry> sections,
  }) {
    return RefreshIndicator(
      onRefresh: () => data.syncWithSupabase(),
      child: SingleChildScrollView(
        key: const ValueKey('sheikhHubScroll'),
        controller: _hubScrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheikhHeaderBanner(
              sheikh: sheikh,
              mosqueName: mosqueName,
              halaqatCount: halaqatCount,
              studentsCount: studentsCount,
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
                        _SheikhHubSectionCard(
                          key: ValueKey('sheikhSectionCard_${section.id.name}'),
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
    required Sheikh sheikh,
    required List<Sheikh> sheikhs,
    required List<Halaqa> halaqat,
    required List<Student> students,
    required bool isDark,
    required _SheikhSectionId openId,
  }) {
    switch (openId) {
      case _SheikhSectionId.attendance:
        return SheikhAttendanceTab(
          sheikh: sheikh,
          students: students,
          halaqat: halaqat,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _SheikhSectionId.students:
        return SheikhStudentsTab(
          sheikh: sheikh,
          students: students,
          halaqat: halaqat,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _SheikhSectionId.memorization:
        return SheikhMemorizationTab(
          sheikh: sheikh,
          students: students,
          halaqat: halaqat,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
          initialTrackId: _preselectedTrackId,
        );
      case _SheikhSectionId.initiatives:
        return SheikhInitiativesTab(
          sheikh: sheikh,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _SheikhSectionId.tracks:
        return SheikhTracksTab(
          sheikh: sheikh,
          halaqat: halaqat,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
          onReciteTrack: (trackId) {
            setState(() {
              _preselectedTrackId = trackId;
              _openSection = _SheikhSectionId.memorization;
            });
          },
        );
      case _SheikhSectionId.trips:
        return SheikhTripsTab(
          sheikh: sheikh,
          students: students,
          halaqat: halaqat,
          allSheikhs: sheikhs,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _SheikhSectionId.events:
        return SheikhEventsTab(
          sheikh: sheikh,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _SheikhSectionId.messages:
        return SheikhMessagesTab(
          sheikh: sheikh,
          halaqat: halaqat,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
      case _SheikhSectionId.overview:
        return SheikhOverviewTab(
          sheikh: sheikh,
          halaqat: halaqat,
          isDark: isDark,
          onBack: _close,
          bottomPadding: widget.bottomPadding,
        );
    }
  }
}

class _SheikhHubSectionCard extends StatelessWidget {
  final _SheikhSectionEntry entry;
  final bool isDark;
  final VoidCallback onTap;

  const _SheikhHubSectionCard({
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
