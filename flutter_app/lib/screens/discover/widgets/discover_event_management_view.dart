import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../services/lesson_schedule.dart';
import '../../../widgets/app_user_avatar.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../../../presentation/widgets/mihrab_responsive.dart';
import '../dialogs/discover_event_dialog.dart';
import 'discover_lesson_card.dart';

class DiscoverEventManagementView extends StatelessWidget {
  final ActiveSession session;
  final bool isDark;
  final double bottomPadding;

  const DiscoverEventManagementView({
    super.key,
    required this.session,
    this.isDark = false,
    this.bottomPadding = 20,
  });

  Future<void> _confirmDelete(
    BuildContext context,
    DataService data,
    CommunityEvent ev,
  ) async {
    final isOwnEvent = session.role == 'sheikh'
        ? ev.involvesSheikh(sheikhId: session.sheikhId, name: session.name)
        : true;
    if (!isOwnEvent) return;

    final confirmed = await showMihrabConfirmSheet(
      context: context,
      title: 'حذف المجلس',
      message: 'هل أنت متأكد من حذف "${ev.title}"؟ لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف نهائياً',
    );
    if (confirmed == true) {
      data.deleteCommunityEvent(ev.id);
    }
  }

  String? _resolveSpeakerAvatar(DataService data, CommunityEvent ev) {
    final sheikhs = data.getSheikhs(mosqueId: ev.mosqueId);
    final match = sheikhs
        .where((s) => ev.involvesSheikh(sheikhId: s.id, name: s.fullName))
        .firstOrNull;
    if (match?.profileImageUrl != null &&
        match!.profileImageUrl!.trim().isNotEmpty) {
      return match.profileImageUrl;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataService>();
    final theme = Theme.of(context);
    final effectiveDark = isDark || theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final textPrimary = effectiveDark ? Colors.white : AppColors.lightTextPrimary;
    final textSecondary = effectiveDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final allEvents = data.getCommunityEvents();

    List<CommunityEvent> filteredEvents;
    if (session.role == 'mosque_admin') {
      filteredEvents = allEvents
          .where(
            (e) =>
                e.mosqueId == session.mosqueId && e.eventStatus != 'archived',
          )
          .toList();
    } else if (session.role == 'sheikh') {
      filteredEvents = allEvents
          .where(
            (e) =>
                e.involvesSheikh(
                  sheikhId: session.sheikhId,
                  name: session.name,
                ) &&
                e.eventStatus != 'archived',
          )
          .toList();
    } else {
      filteredEvents = [];
    }

    // القادم أولاً بموعده، والمنتهي في آخر القائمة
    final now = LessonSchedule.clock();
    filteredEvents.sort((a, b) {
      final endedA = LessonSchedule.hasEnded(a, now);
      final endedB = LessonSchedule.hasEnded(b, now);
      if (endedA != endedB) return endedA ? 1 : -1;
      return LessonSchedule.compareBySchedule(a, b, now);
    });

    return RefreshIndicator(
      onRefresh: () => context.read<DataService>().syncWithSupabase(),
      child: filteredEvents.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 48, 16, bottomPadding + 20),
              children: [
                Center(
                  child: Text(
                    'لا توجد دروس عامة لإدارتها حالياً',
                    style: AppTypography.font(
                      fontSize: 14,
                      color: textSecondary,
                    ),
                  ),
                ),
              ],
            )
          : MihrabResponsiveListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding + 20),
              maxColumns: 2,
              twoColAt: 740,
              maxContentWidth: 1180,
              horizontalGap: 12,
              verticalGap: 10,
              itemCount: filteredEvents.length,
              itemBuilder: (context, idx) {
                final ev = filteredEvents[idx];
                final ended = LessonSchedule.hasEnded(ev, now);
                final isLive = LessonSchedule.isLive(ev, now);
                final nextSession = LessonSchedule.sessionLabel(ev, now);
                final speaker = LessonCardFormatting.speakerLabel(ev);
                final avatarUrl = _resolveSpeakerAvatar(data, ev);
                final nextColor = LessonCardFormatting.nextSessionColor(
                  event: ev,
                  now: now,
                  isLive: isLive,
                  isPast: ended,
                  isDark: effectiveDark,
                );

                final String statusLabel;
                final Color statusColor;
                if (isLive) {
                  statusLabel = 'مباشر الآن';
                  statusColor = Colors.redAccent;
                } else if (ended) {
                  statusLabel = LessonSchedule.isPastToday(ev, now)
                      ? 'مضى موعده • ظاهر للجمهور حتى نهاية اليوم'
                      : 'مضى موعده ولا يظهر للجمهور';
                  statusColor = Colors.blueGrey;
                } else if (ev.isActive) {
                  statusLabel = 'منشور للجمهور';
                  statusColor = AppColors.emeraldSuccess;
                } else {
                  statusLabel = 'غير مفعّل';
                  statusColor = Colors.redAccent;
                }

                return Opacity(
                  opacity: ev.isActive ? 1.0 : 0.72,
                  child: AdminCalmCard(
                    padding: const EdgeInsetsDirectional.fromSTEB(13, 10, 9, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // الشريط العلوي: المحاضر + شارة الحالة ملاصقة تماماً للزاوية الطرفية
                        LayoutBuilder(
                          builder: (context, constraints) => Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (speaker.isNotEmpty) ...[
                                Expanded(
                                  child: Text(
                                    speaker,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w800,
                                      color: primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ] else
                                const Spacer(),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * 0.68,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(
                                      alpha: effectiveDark ? 0.18 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: statusColor.withValues(
                                        alpha: effectiveDark ? 0.42 : 0.28,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 9),

                        // الصف الأوسط (دائرة الصورة + العنوان + القادم + التكرار بترتيب كرت الدرس)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppUserAvatar(
                              name: ev.organizerName.trim().isNotEmpty
                                  ? ev.organizerName
                                  : ev.title,
                              imageUrl: avatarUrl,
                              radius: 21,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ev.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.font(
                                      fontSize: 15.2,
                                      fontWeight: FontWeight.w800,
                                      height: 1.28,
                                      color: textPrimary,
                                    ),
                                  ),
                                  if (!ended &&
                                      ev.isActive &&
                                      nextSession != null) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: nextColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            ev.isRecurring &&
                                                    !nextSession.startsWith('جارٍ')
                                                ? 'القادم: $nextSession'
                                                : nextSession,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.font(
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w800,
                                              color: nextColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 13.5,
                                        color: textSecondary,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          ev.timingDescription,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.font(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // الفاصل + سويتش التفعيل (مفعّل / غير مفعّل) وأزرار التعديل والحذف
                        Divider(
                          height: 1,
                          thickness: 0.75,
                          color: primary.withValues(
                            alpha: effectiveDark ? 0.18 : 0.12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Transform.scale(
                              scale: 0.85,
                              alignment: AlignmentDirectional.centerStart,
                              child: Switch(
                                value: ev.isActive,
                                activeThumbColor: Colors.white,
                                activeTrackColor: primary,
                                inactiveThumbColor: effectiveDark
                                    ? Colors.white70
                                    : Colors.grey.shade600,
                                inactiveTrackColor: effectiveDark
                                    ? Colors.white.withValues(alpha: 0.16)
                                    : Colors.black.withValues(alpha: 0.10),
                                trackOutlineColor: const WidgetStatePropertyAll(
                                  Colors.transparent,
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onChanged: (_) =>
                                    data.toggleEventStatus(ev.id),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: Text(
                                ev.isActive ? 'مفعّل' : 'غير مفعّل',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.font(
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w800,
                                  color: ev.isActive
                                      ? AppColors.emeraldSuccess
                                      : textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AdminCardIconAction(
                              icon: Icons.edit_outlined,
                              tooltip: 'تعديل',
                              color: AppColors.goldDark,
                              onPressed: () =>
                                  DiscoverEventDialog.showEditPublicEventModal(
                                context,
                                data,
                                ev,
                                isFromAdmin: session.role == 'mosque_admin',
                              ),
                            ),
                            const SizedBox(width: 8),
                            AdminCardIconAction(
                              icon: Icons.delete_outline_rounded,
                              tooltip: 'حذف',
                              color: Colors.redAccent,
                              onPressed: () =>
                                  _confirmDelete(context, data, ev),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
