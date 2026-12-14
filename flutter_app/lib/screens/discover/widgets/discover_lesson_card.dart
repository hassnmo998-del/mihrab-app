import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_time.dart';
import '../../../models/models.dart';
import '../../../presentation/widgets/mihrab_glass.dart';
import '../../../presentation/widgets/mihrab_icons.dart';
import '../../../services/lesson_schedule.dart';
import '../../../widgets/app_user_avatar.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import 'lesson_record_split_button.dart';

/// دوال تنسيق نصوص كرت الدرس الجديد (العنوان المدمج، اختصار أيام التكرار، ولون القرب الزمني).
class LessonCardFormatting {
  LessonCardFormatting._();

  /// يدمج عنوان الدرس مع اسم المسجد (ومع اسم الشيخ اختيارياً، كالأرشيف وتفاصيل الدرس):
  /// داخل كرت المجالس نُمرّر [includeSpeaker] = false لأن اسم الشيخ يظهر في الشريط العلوي للكرت.
  static String mergedTitle(
    CommunityEvent ev, {
    String? mosqueName,
    bool includeSpeaker = true,
  }) {
    final title = ev.title.trim();
    final mosque = mosqueName?.trim() ?? '';
    final speaker = includeSpeaker ? _formatSpeaker(ev) : '';

    final buf = StringBuffer(title);
    if (mosque.isNotEmpty) {
      buf.write(' في $mosque');
    }
    if (speaker.isNotEmpty) {
      buf.write(' ($speaker)');
    }
    return buf.toString();
  }

  /// صياغة مختصرة لاسم الشيخ/المحاضر للعرض في الشريط العلوي للكرت بعد الحضور والموقع.
  static String speakerLabel(CommunityEvent ev) {
    final raw = ev.organizerName.trim();
    if (raw.isEmpty) return '';
    if (ev.isGroupLesson) return raw;
    if (raw.startsWith('الشيخ ') ||
        raw.startsWith('الشيخة ') ||
        raw.startsWith('إدارة') ||
        raw.startsWith('أساتذة') ||
        raw.startsWith('مشايخ') ||
        raw.startsWith('مدرسو') ||
        raw.startsWith('د.') ||
        raw.startsWith('أ.') ||
        raw.startsWith('الأستاذ') ||
        raw.startsWith('المعلمة') ||
        raw.startsWith('فضيلة')) {
      return raw;
    }
    return 'الشيخ $raw';
  }

  static String _formatSpeaker(CommunityEvent ev) {
    final raw = ev.organizerName.trim();
    if (raw.isEmpty) return '';
    if (ev.isGroupLesson) return 'للمحاضرين: $raw';
    if (raw.startsWith('الشيخ ')) return 'للشيخ ${raw.substring(6).trim()}';
    if (raw.startsWith('الشيخة ')) return 'للشيخة ${raw.substring(7).trim()}';
    if (raw.startsWith('إدارة') ||
        raw.startsWith('أساتذة') ||
        raw.startsWith('مشايخ') ||
        raw.startsWith('مدرسو')) {
      return 'ل$raw';
    }
    if (raw.startsWith('د.') ||
        raw.startsWith('أ.') ||
        raw.startsWith('الأستاذ') ||
        raw.startsWith('المعلمة') ||
        raw.startsWith('فضيلة')) {
      return 'لـ $raw';
    }
    return 'للشيخ $raw';
  }

  /// اختصار ذكي لأيام وتكرار الدرس:
  /// - 7 أيام: «كل الأيام»
  /// - 6 أيام: «كل الأيام ماعدا [اليوم]»
  /// - 5 أيام: «كل الأيام ماعدا [اليوم1] و[اليوم2]»
  /// - 1–4 أيام: عرض مختصر للأيام
  /// - بلا تكرار: «فقط يوم [اسم اليوم]»
  /// مع الحفاظ على ربط الصلاة أو الساعة باختصار أنيق.
  static String compactSchedule(CommunityEvent ev) {
    final timePart = _compactTimePart(ev);

    if (!ev.isRecurring) {
      final start = LessonSchedule.singleStart(ev);
      final dayName = ArabicTime.weekday(start);
      return 'فقط يوم $dayName • $timePart';
    }

    if (ev.timingType == 'prayer_linked' && ev.prayerName == 'jumua') {
      return 'كل جمعة • $timePart';
    }

    final days = ArabicTime.orderedDays(ev.recurringDays);
    final String daysLabel;
    if (days.isEmpty || days.length >= ArabicTime.weekOrder.length) {
      daysLabel = 'كل الأيام';
    } else if (days.length == ArabicTime.weekOrder.length - 1) {
      final missing = ArabicTime.weekOrder.firstWhere((d) => !days.contains(d));
      daysLabel = 'كل الأيام ماعدا $missing';
    } else if (days.length == ArabicTime.weekOrder.length - 2) {
      final missing = [
        for (final d in ArabicTime.weekOrder)
          if (!days.contains(d)) d,
      ];
      daysLabel = 'كل الأيام ماعدا ${missing[0]} و${missing[1]}';
    } else if (days.length == 1) {
      daysLabel = 'كل ${days.first}';
    } else if (days.length == 2) {
      daysLabel = '${days[0]} و${days[1]}';
    } else {
      daysLabel = days.join('، ');
    }

    return '$daysLabel • $timePart';
  }

  static String _compactTimePart(CommunityEvent ev) {
    if (ev.timingType == 'prayer_linked' && (ev.prayerName?.isNotEmpty ?? false)) {
      final prayerShort = switch (ev.prayerName) {
        'fajr' => 'الفجر',
        'dhuhr' => 'الظهر',
        'asr' => 'العصر',
        'maghrib' => 'المغرب',
        'isha' => 'العشاء',
        'jumua' => 'الجمعة',
        _ => 'الصلاة',
      };
      return switch (ev.prayerRelation) {
        'before' => 'قبل $prayerShort',
        'between_adhan_iqama' => 'بين أذان وإقامة $prayerShort',
        _ => 'بعد $prayerShort',
      };
    }
    return ArabicTime.clock(ev.eventDateTime);
  }

  /// لون موعد الجلسة القادمة حسب القرب الزمني:
  /// - مباشر أو أقل من 12 ساعة: أحمر واضح
  /// - بين 12 و24 ساعة: أصفر/كهرماني واضح
  /// - أكثر من 24 ساعة أو مضى موعده: رمادي واضح
  static Color nextSessionColor({
    required CommunityEvent event,
    required DateTime now,
    required bool isLive,
    required bool isPast,
    required bool isDark,
  }) {
    if (isPast) {
      return isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B);
    }
    if (isLive) {
      return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    }
    final next = LessonSchedule.currentOrNextStart(event, now);
    if (next == null) {
      return isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B);
    }
    final diff = next.difference(now);
    if (diff <= const Duration(hours: 12)) {
      return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    }
    if (diff <= const Duration(hours: 24)) {
      return isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    }
    return isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B);
  }

  /// تنظيف أسماء التصنيفات من الإيموجي لعرضها بأناقة في نافذة الفرز.
  static String cleanCategoryLabel(String raw) {
    return raw
        .replaceAll(RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\uFE0F]', unicode: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

/// كرت الدرس الجديد المطابق للرسمة:
/// - نفس الروح الزجاجية المضيئة والحواف المضيئة لكرت الذكر المكتمل
/// - حجم ثابت متناسق لكل الكروت
/// - أعلى اليمين (الأخضران): رقم الحضور مع أيقونة فقط + المسافة بالكيلومتر
/// - يمين الوسط: الدائرة الشخصية للشيخ
/// - الوسط: العنوان المدمج مع الجامع والشيخ (الأحمر) وتحته القادم بلون القرب (الأصفر) وكل إيمت (الأزرق)
/// - أقصى اليسار: كبسولتان متقوّستان على بعضهما («سأحضر» | «اسأل»)
class DiscoverLessonCard extends StatelessWidget {
  final CommunityEvent event;
  final Mosque? mosque;
  final Sheikh? sheikh;
  final DateTime now;
  final double? distanceMeters;
  final bool isLive;
  final bool isPast;
  final String? nextSessionLabel;
  final bool canAskQuestion;
  final int remainingQuestions;
  final bool isCutoff;
  /// هل يحق للمستخدم الحالي إدارة هذا الدرس (الشيخ صاحب الدرس أو مدير المسجد).
  final bool isManager;
  /// هل المستخدم المسجّل كشيخ هو نفسه المحاضر في هذا الدرس (لإظهار «درسك» بدل اسمه).
  final bool isOwnerSpeaker;
  final bool canRecordLesson;
  final VoidCallback onToggleAttend;
  final VoidCallback onAskQuestion;
  final VoidCallback onRecordLesson;
  final VoidCallback onImportAudio;
  final VoidCallback onEditLesson;
  final VoidCallback onDeleteLesson;

  const DiscoverLessonCard({
    super.key,
    required this.event,
    required this.mosque,
    required this.sheikh,
    required this.now,
    required this.distanceMeters,
    required this.isLive,
    required this.isPast,
    required this.nextSessionLabel,
    required this.canAskQuestion,
    required this.remainingQuestions,
    required this.isCutoff,
    required this.isManager,
    this.isOwnerSpeaker = false,
    required this.canRecordLesson,
    required this.onToggleAttend,
    required this.onAskQuestion,
    required this.onRecordLesson,
    required this.onImportAudio,
    required this.onEditLesson,
    required this.onDeleteLesson,
  });

  void _showDetailsSheet(BuildContext context) {
    final scheduleText = LessonCardFormatting.compactSchedule(event);

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final primary = theme.colorScheme.primary;
        final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
        final textSecondary =
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
        final nextColor = LessonCardFormatting.nextSessionColor(
          event: event,
          now: now,
          isLive: isLive,
          isPast: isPast,
          isDark: isDark,
        );
        final showOwnerControls = isManager && event.eventStatus != 'archived';

        return MihrabGlassSheetContainer(
          title: 'تفاصيل الدرس',
          icon: Icons.menu_book_rounded,
          headerTrailing: isOwnerSpeaker
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.45 : 0.30),
                    ),
                  ),
                  child: Text(
                    'درسك',
                    style: AppTypography.font(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                )
              : null,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppUserAvatar(
                    name: event.organizerName,
                    imageUrl: sheikh?.profileImageUrl,
                    role: 'sheikh',
                    radius: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: event.title.trim(),
                                style: AppTypography.font(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.35,
                                  color: textPrimary,
                                ),
                              ),
                              if (mosque?.name.trim().isNotEmpty ?? false)
                                TextSpan(
                                  text: ' في ${mosque!.name.trim()}',
                                  style: AppTypography.font(
                                    fontSize: 14.2,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                    color: isDark
                                        ? const Color(0xFF9CA3AF)
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                              if (LessonCardFormatting.speakerLabel(event)
                                  .isNotEmpty)
                                TextSpan(
                                  text:
                                      ' (${LessonCardFormatting.speakerLabel(event)})',
                                  style: AppTypography.font(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.35,
                                    color: primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (mosque?.city != null && mosque!.city.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${mosque!.city}${mosque!.address != null && mosque!.address!.isNotEmpty ? " • ${mosque!.address}" : ""}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 12.2,
                                    color: textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // بطاقة الموعد والتكرار
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.10 : 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: primary.withValues(alpha: isDark ? 0.28 : 0.16),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (nextSessionLabel != null) ...[
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: nextColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              nextSessionLabel!,
                              style: AppTypography.font(
                                fontSize: 13.2,
                                fontWeight: FontWeight.w800,
                                color: nextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                    Row(
                      children: [
                        Icon(
                          Icons.repeat_rounded,
                          size: 15,
                          color: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF1D4ED8),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            scheduleText,
                            style: AppTypography.font(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF1D4ED8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (event.description.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : Colors.white.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
                    ),
                  ),
                  child: Text(
                    event.description.trim(),
                    style: AppTypography.font(
                      fontSize: 13.5,
                      height: 1.55,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.90)
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                ),
              ],

              if (event.isQaEnabled && !isManager && !canAskQuestion) ...[
                const SizedBox(height: 10),
                Text(
                  isPast
                      ? 'انتهى الدرس فأُغلق باب الأسئلة'
                      : isCutoff
                          ? 'أُغلق باب استقبال الأسئلة (قبل الدرس بنصف ساعة)'
                          : 'اكتمل الحد الأقصى للأسئلة المتاحة لهذا المجلس',
                  style: AppTypography.font(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
              ],

              // زرا «بدء الدرس» و«رفع ملف صوتي» داخل نافذة التفاصيل لصاحب الدرس
              if (showOwnerControls && canRecordLesson) ...[
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
                ),
                const SizedBox(height: 14),
                Center(
                  child: LessonRecordSplitButton(
                    isLive: isLive,
                    onRecord: () {
                      Navigator.of(ctx).pop();
                      onRecordLesson();
                    },
                    onImport: () {
                      Navigator.of(ctx).pop();
                      onImportAudio();
                    },
                  ),
                ),
              ],
            ],
          ),
          actions: showOwnerControls
              ? [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onDeleteLesson();
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: Colors.redAccent,
                    ),
                    label: Text(
                      'حذف',
                      style: AppTypography.font(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.redAccent,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: Colors.redAccent.withValues(alpha: 0.45),
                      ),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onEditLesson();
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(
                      'تعديل الدرس',
                      style: AppTypography.font(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 9,
                      ),
                    ),
                  ),
                ]
              : null,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(0.85, 1.25);

    final mosqueName = mosque?.name.trim() ?? '';
    final speakerName = isOwnerSpeaker
        ? 'درسك'
        : LessonCardFormatting.speakerLabel(event);
    final scheduleText = LessonCardFormatting.compactSchedule(event);
    final nextColor = LessonCardFormatting.nextSessionColor(
      event: event,
      now: now,
      isLive: isLive,
      isPast: isPast,
      isDark: isDark,
    );
    final blueColor = isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
    final greenMetaColor = isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
    final speakerColor = theme.colorScheme.primary;

    // ارتفاع ثابت متناسق لكل كروت الدروس، يستثمر كل المساحة بـ 3 أسطر للعنوان + سطر القادم وتحته سطر كل إيمت
    final baseCardHeight = 148.0 * textScale;

    return MihrabGlassCard(
      key: ValueKey('lessonCard-${event.id}'),
      padding: EdgeInsets.zero,
      borderRadius: 20,
      highlighted: isLive,
      tint: isLive ? const Color(0xFFDC2626) : null,
      onTap: () => _showDetailsSheet(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: baseCardHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 12, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── الشريط العلوي: عدد الحضور + المسافة (دبوس أحمر ونص أخضر) + اسم الشيخ بلون الثيم ──
                  Row(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const MihrabColorIcon(MihrabIconType.attendees, size: 15),
                          const SizedBox(width: 4),
                          Text(
                            '${event.attendanceCount}',
                            style: AppTypography.font(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: greenMetaColor,
                            ),
                          ),
                        ],
                      ),
                      if (distanceMeters != null) ...[
                        const SizedBox(width: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const MihrabColorIcon(MihrabIconType.distancePin, size: 14),
                            const SizedBox(width: 3),
                            Text(
                              'يبعد ${(distanceMeters! / 1000).toStringAsFixed(1)} كم',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.font(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: greenMetaColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (speakerName.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '•',
                                style: AppTypography.font(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: speakerColor.withValues(alpha: 0.7),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  speakerName,
                                  key: ValueKey('lessonSpeaker-${event.id}'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.font(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: speakerColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else
                        const Spacer(),
                      if (isLive) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withValues(alpha: isDark ? 0.28 : 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.rPill),
                            border: Border.all(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.7),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFEF4444),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'مباشر الآن',
                                style: AppTypography.font(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (event.isGroupLesson) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: isDark ? 0.22 : 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.rPill),
                          ),
                          child: Text(
                            'جماعي',
                            style: AppTypography.font(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),

                  // ── جسم الكرت: يمين (الدائرة) | وسط (العنوان المدمج بـ 3 أسطر) | يسار (سأحضر + اسأل) ──
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AppUserAvatar(
                          name: event.organizerName,
                          imageUrl: sheikh?.profileImageUrl,
                          role: 'sheikh',
                          radius: 21,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: event.title.trim(),
                                  style: AppTypography.font(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.24,
                                    color: isDark
                                        ? Colors.white
                                        : AppColors.lightTextPrimary,
                                  ),
                                ),
                                if (mosqueName.isNotEmpty)
                                  TextSpan(
                                    text: ' في $mosqueName',
                                    style: AppTypography.font(
                                      fontSize: 12.6,
                                      fontWeight: FontWeight.w600,
                                      height: 1.24,
                                      color: isDark
                                          ? const Color(0xFF9CA3AF)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                              ],
                            ),
                            key: ValueKey('lessonTitle-${event.id}'),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // أقصى اليسار: الكبسولتان المتقوّستان على بعضهما («سأحضر» | «اسأل»)
                        if (!isManager && !isPast) ...[
                          const SizedBox(width: 8),
                          _InterlockedActionPair(
                            hasTapped: event.hasTapped,
                            showAsk: canAskQuestion,
                            onToggleAttend: onToggleAttend,
                            onAsk: onAskQuestion,
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 4),

                  // ── أسفل الكرت بكامل العرض: سطر القادم وتحته سطر كل إيمت بشكل واضح وبلا قصّ ──
                  if (nextSessionLabel != null)
                    Row(
                      key: ValueKey('nextSession-${event.id}'),
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: nextColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            nextSessionLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontSize: 11.5,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: nextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 3),
                  Row(
                    key: ValueKey('lessonSchedule-${event.id}'),
                    children: [
                      const MihrabColorIcon(MihrabIconType.scheduleRepeat, size: 12.5),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          scheduleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontSize: 11.2,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: blueColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // أزرار الإدارة والتسجيل والرفع أصبحت داخل نافذة التفاصيل عند النقر على الكرت
          // حفاظاً على تناسق وارتفاع الكروت الموحّد في شاشة الفعاليات.
        ],
      ),
    );
  }
}

/// الزرّان المتقوّسان على بعضهما (البنفسجيان في الرسمة): «سأحضر» و«اسأل».
/// كل نصف له حافة خارجية مقوّسة وحافة داخلية مستقيمة يفصلهما فراغ رشيق.
class _InterlockedActionPair extends StatelessWidget {
  final bool hasTapped;
  final bool showAsk;
  final VoidCallback onToggleAttend;
  final VoidCallback onAsk;

  const _InterlockedActionPair({
    required this.hasTapped,
    required this.showAsk,
    required this.onToggleAttend,
    required this.onAsk,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const attendGreen = Color(0xFF059669);
    const askBlue = Color(0xFF0284C7);

    // عند ظهور الزرين معاً يتقوّسان على بعضهما (حواف خارجية مقوّسة وداخلية مسطحة)
    final attendRadius = showAsk
        ? const BorderRadius.horizontal(
            right: Radius.circular(18),
            left: Radius.circular(5),
          )
        : BorderRadius.circular(18);
    const askRadius = BorderRadius.horizontal(
      left: Radius.circular(18),
      right: Radius.circular(5),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // النصف الأيمن: سأحضر
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onToggleAttend,
            borderRadius: attendRadius,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 44,
              padding: EdgeInsets.symmetric(horizontal: showAsk ? 8 : 11),
              decoration: BoxDecoration(
                color: hasTapped
                    ? attendGreen
                    : attendGreen.withValues(alpha: isDark ? 0.18 : 0.11),
                borderRadius: attendRadius,
                border: Border.all(
                  color: attendGreen.withValues(alpha: hasTapped ? 1.0 : 0.65),
                  width: 1.3,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  hasTapped
                      ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                      : const MihrabColorIcon(MihrabIconType.willAttend, size: 15),
                  const SizedBox(height: 1),
                  Text(
                    'سأحضر',
                    style: AppTypography.font(
                      fontSize: 10.5,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: hasTapped
                          ? Colors.white
                          : (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (showAsk) ...[
          const SizedBox(width: 3),
          // النصف الأيسر: اسأل
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onAsk,
              borderRadius: askRadius,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: askBlue.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: askRadius,
                  border: Border.all(
                    color: askBlue.withValues(alpha: 0.72),
                    width: 1.3,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const MihrabColorIcon(MihrabIconType.askQuestion, size: 15),
                    const SizedBox(height: 1),
                    Text(
                      'اسأل',
                      style: AppTypography.font(
                        fontSize: 10.5,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
