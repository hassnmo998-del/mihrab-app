import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../../services/data_service.dart';
import '../../../services/lesson_schedule.dart';
import '../../../widgets/qr_dialogs.dart';
import '../../admin/widgets/admin_glass_sheets.dart';
import '../widgets/discover_event_management_view.dart';
import 'lesson_speakers_field.dart';

class DiscoverEventDialog {
  static const List<String> kWeekDays = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  /// خيارات "الفئة المستهدفة" مقيَّدة بفرع الجهة المُعلِنة:
  /// القسم النسائي لا يمكنه إعلان درس للرجال، وفرع الرجال لا يمكنه إعلان درس
  /// للنساء.
  static List<DropdownMenuItem<String>> _audienceItems(
    String branch,
    Color textPrimary,
  ) {
    final style = AppTypography.font(fontSize: 13.5, color: textPrimary);
    if (branch == 'female') {
      return [
        DropdownMenuItem(value: 'female', child: Text('نساء فقط (القسم النسائي)', style: style)),
        DropdownMenuItem(value: 'general', child: Text('عائلي (للكل)', style: style)),
      ];
    }
    return [
      DropdownMenuItem(value: 'male', child: Text('رجال فقط (افتراضي)', style: style)),
      DropdownMenuItem(value: 'general', child: Text('عائلي (للكل)', style: style)),
    ];
  }

  /// القسم النسائي لا يعلن دروساً عامة من أي مدخل (شاشة الفعاليات، تبويب الإدارة،
  /// تبويب المعلمة).
  static bool _blockedForWomenBranch(
    BuildContext context,
    DataService data,
    ActiveSession session,
  ) {
    if (data.branchOfSession(session) != 'female') return false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'القسم النسائي لا يعلن دروساً عامة. الدروس العامة والأرشيف متاحة للاستماع.',
        ),
      ),
    );
    return true;
  }

  /// درس لمرة واحدة بموعد مضى يختفي من القائمة فور نشره: يُنبَّه صاحبه قبل الحفظ.
  static bool _isPastOneTimeLesson(
    BuildContext context, {
    required bool isRecurring,
    required String timingType,
    required DateTime when,
  }) {
    if (isRecurring || timingType != 'custom_time') return false;
    final over = when.add(const Duration(minutes: 60)).add(LessonSchedule.endGrace);
    if (over.isAfter(DateTime.now())) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'موعد هذا الدرس مضى. اختر تاريخاً ووقتاً قادمين، أو فعّل «درس دائم ومتكرر».',
        ),
      ),
    );
    return true;
  }

  /// يُثبّت القيمة داخل الخيارات المسموحة لفرع المُعلِن.
  static String _coerceAudience(String branch, String audience) {
    if (branch == 'female') {
      return audience == 'general' ? 'general' : 'female';
    }
    return audience == 'general' ? 'general' : 'male';
  }

  // =========================================================================
  // نافذة «إدارة دروسي» السفلية الزجاجية
  // =========================================================================
  static void showManagementModal(
    BuildContext context,
    DataService data,
    ActiveSession session,
  ) {
    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final sheetHeight = (MediaQuery.sizeOf(ctx).height * 0.68).clamp(320.0, 620.0);
        return MihrabGlassSheetContainer(
          title: 'إدارة دروسي',
          icon: Icons.event_note_outlined,
          maxHeightFactor: 0.88,
          bodyPadding: const EdgeInsets.only(top: 6),
          body: SizedBox(
            height: sheetHeight,
            child: DiscoverEventManagementView(
              session: session,
              isDark: isDark,
              bottomPadding: 14,
            ),
          ),
        );
      },
    );
  }

  // --- دالة مساعدة لمسح باركود المسجد أو ربطه بحساب الشيخ ---
  static void _scanAndLinkMosque({
    required BuildContext modalCtx,
    required StateSetter setMState,
    required BuildContext parentContext,
    required DataService data,
    required ActiveSession session,
    required List<Mosque> availableMosques,
    required void Function(String mosqueId) onMosqueSelected,
  }) {
    showDialog(
      context: parentContext,
      builder: (scannerCtx) => UniversalQrScannerDialog(
        title: 'اعتماد المشيخة في جامع آخر',
        hintText:
            'امسح باركود المسجد أو أدخل كوده الرسمي (مثال: MSQ-XXXX) لربطه بحسابك كشيخ',
        onCodeScanned: (scannedCode) {
          Navigator.pop(scannerCtx);
          final cleanCode = scannedCode.trim().toUpperCase();
          final foundMosque = data
              .getMosques()
              .where(
                (m) =>
                    m.accessCode.trim().toUpperCase() == cleanCode ||
                    m.id.trim().toUpperCase() == cleanCode ||
                    m.accessCode.replaceAll('MSQ-', '').toUpperCase() ==
                        cleanCode.replaceAll('MSQ-', ''),
              )
              .firstOrNull;

          if (foundMosque == null) {
            ScaffoldMessenger.of(parentContext).showSnackBar(
              SnackBar(
                content: Text('تعذر العثور على مسجد بهذا الرمز: $scannedCode'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          if (data.branchOfMosque(foundMosque.id) != data.branchOfSession(session)) {
            ScaffoldMessenger.of(parentContext).showSnackBar(
              const SnackBar(
                content: Text(
                  'هذا الكود يخص فرعاً آخر (رجال/نساء) ولا يمكن ربطه بحسابك.',
                ),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          var sheikhInMosque = data
              .getSheikhs(mosqueId: foundMosque.id)
              .where(
                (s) =>
                    (session.sheikhId != null && s.id == session.sheikhId) ||
                    (session.code.isNotEmpty &&
                        s.code.trim().toUpperCase() ==
                            session.code.trim().toUpperCase()) ||
                    (s.fullName.trim() == session.name.trim()),
              )
              .firstOrNull;

          final existingSheikh =
              session.sheikhId != null ? data.getSheikhById(session.sheikhId!) : null;
          sheikhInMosque ??= data.addSheikh(
            foundMosque.id,
            session.name,
            existingSheikh?.phone ?? '',
            profileImageUrl:
                existingSheikh?.profileImageUrl ?? session.profileImageUrl,
          );

          setMState(() {
            if (!availableMosques.any((m) => m.id == foundMosque.id)) {
              availableMosques.add(foundMosque);
            }
            onMosqueSelected(foundMosque.id);
          });

          ScaffoldMessenger.of(parentContext).showSnackBar(
            SnackBar(
              content: Text(
                'تم ربط واعتماد مشيختك في جامع (${foundMosque.name}) بنجاح وتم اختياره لإعلان درسك!',
              ),
              backgroundColor: Theme.of(parentContext).colorScheme.primary,
            ),
          );
        },
      ),
    );
  }

  // =========================================================================
  // 1. نافذة إعلان درس عام للشيخ (شاشة الفعاليات وشاشة الشيخ)
  // =========================================================================
  static void showSheikhAddPublicEventModal(
    BuildContext context,
    DataService data,
    ActiveSession session,
  ) {
    if (_blockedForWomenBranch(context, data, session)) return;
    final mosques = data.getVisibleMosques();

    final activeSheikhs = data
        .getSheikhs()
        .where(
          (s) =>
              (session.sheikhId != null && s.id == session.sheikhId) ||
              (session.code.isNotEmpty &&
                  s.code.trim().toUpperCase() == session.code.trim().toUpperCase()) ||
              (s.fullName.trim() == session.name.trim()),
        )
        .toList();

    final Set<String> sheikhMosqueIds = activeSheikhs.map((s) => s.mosqueId).toSet();
    if (session.mosqueId != null && session.mosqueId!.isNotEmpty) {
      sheikhMosqueIds.add(session.mosqueId!);
    }

    final List<Mosque> availableMosques =
        mosques.where((m) => sheikhMosqueIds.contains(m.id)).toList();
    String selectedMosqueId = availableMosques.isNotEmpty
        ? (availableMosques.any((m) => m.id == session.mosqueId)
            ? session.mosqueId!
            : availableMosques.first.id)
        : (session.mosqueId ?? (mosques.isNotEmpty ? mosques.first.id : ''));

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final customTypeCtrl = TextEditingController();
    String eventType = 'lesson';
    String timingType = 'prayer_linked';
    String prayerName = 'maghrib';
    String prayerRelation = 'after';
    String audience = 'male';

    DateTime selectedCustomDate = DateTime.now().add(const Duration(hours: 2));
    TimeOfDay selectedCustomTime = TimeOfDay.fromDateTime(selectedCustomDate);

    bool isQaEnabled = false;
    int maxQuestions = 10;
    bool isRecurring = true;
    final Set<String> selectedWeekDays = {'السبت', 'الاثنين', 'الخميس'};

    bool isGroupLesson = false;
    final Set<String> coSheikhIds = {};

    bool isAnnouncer(Sheikh s) =>
        (session.sheikhId != null && s.id == session.sheikhId) ||
        (session.code.isNotEmpty &&
            s.code.trim().toUpperCase() == session.code.trim().toUpperCase()) ||
        (s.fullName.trim() == session.name.trim());

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setMState) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
          final announcerBranch = data.branchOfMosque(selectedMosqueId);
          audience = _coerceAudience(announcerBranch, audience);
          final mosqueSheikhs = data.getSheikhs(mosqueId: selectedMosqueId);
          final announcer = mosqueSheikhs.where(isAnnouncer).firstOrNull;

          return MihrabGlassSheetContainer(
            title: 'إعلان درس عام (فضيلة الشيخ)',
            icon: Icons.record_voice_over_outlined,
            maxHeightFactor: 0.90,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // بطاقة المحاضر المعتمد
                _buildIdentityCard(
                  icon: Icons.verified_user_rounded,
                  iconColor: AppColors.goldDark,
                  label: 'المحاضر المعتمد',
                  value: session.name,
                  badgeText: 'فضيلة الشيخ',
                  badgeColor: AppColors.goldDark,
                  isDark: isDark,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),

                LessonSpeakersField(
                  isGroup: isGroupLesson,
                  onFormatChanged: (v) => setMState(() => isGroupLesson = v),
                  sheikhs: mosqueSheikhs,
                  selectedIds: {if (announcer != null) announcer.id, ...coSheikhIds},
                  lockedSheikhId: announcer?.id,
                  onSelectionChanged: (ids) => setMState(() {
                    coSheikhIds
                      ..clear()
                      ..addAll(ids.where((id) => id != announcer?.id));
                  }),
                ),

                // اختيار المسجد أو مسح باركود مسجد آخر
                if (availableMosques.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: availableMosques.any((m) => m.id == selectedMosqueId)
                        ? selectedMosqueId
                        : availableMosques.first.id,
                    isExpanded: true,
                    dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                    decoration: adminInputDecoration(
                      ctx,
                      label: 'المسجد المضيف *',
                      prefixIcon: Icons.mosque_outlined,
                    ),
                    items: availableMosques.map((m) {
                      final addr = (m.address != null && m.address!.trim().isNotEmpty)
                          ? ' - ${m.address!.trim()}'
                          : '';
                      return DropdownMenuItem<String>(
                        value: m.id,
                        child: Text(
                          '${m.name}$addr',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: textPrimary,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setMState(() {
                      selectedMosqueId = v ?? selectedMosqueId;
                    }),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      side: BorderSide(color: primary.withValues(alpha: 0.45)),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                    label: Text(
                      'اعتماد المشيخة بباركود مسجد آخر',
                      style: AppTypography.font(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.2,
                        color: primary,
                      ),
                    ),
                    onPressed: () => _scanAndLinkMosque(
                      modalCtx: ctx,
                      setMState: setMState,
                      parentContext: context,
                      data: data,
                      session: session,
                      availableMosques: availableMosques,
                      onMosqueSelected: (id) => selectedMosqueId = id,
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: isDark ? 0.14 : 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.add_location_alt_outlined,
                          size: 32,
                          color: AppColors.goldDark,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'امسح باركود أي جامع لاعتماد مشيختك وإعلان الدرس فيه مباشرة:',
                          textAlign: TextAlign.center,
                          style: AppTypography.font(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.8,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                          label: Text(
                            'مسح باركود المسجد الآن',
                            style: AppTypography.font(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          onPressed: () => _scanAndLinkMosque(
                            modalCtx: ctx,
                            setMState: setMState,
                            parentContext: context,
                            data: data,
                            session: session,
                            availableMosques: availableMosques,
                            onMosqueSelected: (id) => selectedMosqueId = id,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                ..._buildCommonEventFields(
                  ctx: ctx,
                  isDark: isDark,
                  primary: primary,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  titleCtrl: titleCtrl,
                  titleLabel: 'عنوان الفعالية أو الدرس *',
                  titleHint: 'مثال: شرح رياض الصالحين',
                  descCtrl: descCtrl,
                  descLabel: 'وصف مختصر أو محاور الدرس',
                  customTypeCtrl: customTypeCtrl,
                  eventType: eventType,
                  onEventTypeChanged: (v) => setMState(() => eventType = v),
                  timingType: timingType,
                  onTimingTypeChanged: (v) => setMState(() => timingType = v),
                  prayerRelation: prayerRelation,
                  onPrayerRelationChanged: (v) =>
                      setMState(() => prayerRelation = v),
                  prayerName: prayerName,
                  onPrayerNameChanged: (v) => setMState(() => prayerName = v),
                  selectedCustomDate: selectedCustomDate,
                  selectedCustomTime: selectedCustomTime,
                  onCustomDateChanged: (d) =>
                      setMState(() => selectedCustomDate = d),
                  onCustomTimeChanged: (t, d) => setMState(() {
                    selectedCustomTime = t;
                    selectedCustomDate = d;
                  }),
                  audience: audience,
                  announcerBranch: announcerBranch,
                  onAudienceChanged: (v) => setMState(
                    () => audience = _coerceAudience(announcerBranch, v),
                  ),
                  isRecurring: isRecurring,
                  onRecurringChanged: (v) => setMState(() => isRecurring = v),
                  selectedWeekDays: selectedWeekDays,
                  onToggleAllDays: () => setMState(() {
                    if (selectedWeekDays.length == kWeekDays.length) {
                      selectedWeekDays.clear();
                    } else {
                      selectedWeekDays.addAll(kWeekDays);
                    }
                  }),
                  onToggleDay: (day, sel) => setMState(() {
                    if (sel) {
                      selectedWeekDays.add(day);
                    } else {
                      selectedWeekDays.remove(day);
                    }
                  }),
                  isQaEnabled: isQaEnabled,
                  onQaChanged: (v) => setMState(() => isQaEnabled = v),
                  maxQuestions: maxQuestions,
                  onMaxQuestionsChanged: (n) => setMState(() => maxQuestions = n),
                ),
              ],
            ),
            actions: [
              _cancelButton(ctx, isDark),
              _primarySubmitButton(
                primary: primary,
                label: 'نشر الدرس العام',
                onPressed: () {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يرجى إدخال عنوان الفعالية أو الدرس'),
                      ),
                    );
                    return;
                  }
                  if (selectedMosqueId.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'يرجى اختيار المسجد أو مسح باركود المسجد لربطه أولاً',
                        ),
                      ),
                    );
                    return;
                  }

                  final customName =
                      eventType == 'custom' ? customTypeCtrl.text.trim() : null;
                  if (eventType == 'custom' &&
                      (customName == null || customName.isEmpty)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يرجى إدخال اسم التصنيف المخصص'),
                      ),
                    );
                    return;
                  }

                  final calculatedDateTime = timingType == 'custom_time'
                      ? DateTime(
                          selectedCustomDate.year,
                          selectedCustomDate.month,
                          selectedCustomDate.day,
                          selectedCustomTime.hour,
                          selectedCustomTime.minute,
                        )
                      : DateTime.now().add(const Duration(hours: 2));
                  if (_isPastOneTimeLesson(
                    context,
                    isRecurring: isRecurring,
                    timingType: timingType,
                    when: calculatedDateTime,
                  )) {
                    return;
                  }

                  final coIds = LessonSpeakersField.orderedSelection(
                    data.getSheikhs(mosqueId: selectedMosqueId),
                    coSheikhIds,
                  );
                  if (isGroupLesson && coIds.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('اختر شيخاً آخر على الأقل للدرس الجماعي'),
                      ),
                    );
                    return;
                  }

                  var sheikhInMosque = data
                      .getSheikhs(mosqueId: selectedMosqueId)
                      .where(isAnnouncer)
                      .firstOrNull;
                  sheikhInMosque ??= data.addSheikh(
                    selectedMosqueId,
                    session.name,
                    '',
                    profileImageUrl: session.profileImageUrl,
                  );
                  final announcerId = sheikhInMosque.id;
                  final groupIds = isGroupLesson
                      ? [announcerId, ...coIds.where((id) => id != announcerId)]
                      : const <String>[];
                  final organizer = isGroupLesson
                      ? LessonSpeakersField.joinNames([
                          session.name,
                          ...groupIds
                              .skip(1)
                              .map((id) => data.getSheikhById(id)?.fullName ?? ''),
                        ])
                      : session.name;

                  try {
                    final newEv = data.addCommunityEvent(
                      mosqueId: selectedMosqueId,
                      title: title,
                      description: descCtrl.text.trim(),
                      eventType: eventType,
                      customTypeName: customName,
                      timingType: timingType,
                      prayerName:
                          timingType == 'prayer_linked' ? prayerName : null,
                      prayerRelation: prayerRelation,
                      targetAudience: audience,
                      eventDateTime: calculatedDateTime,
                      organizerType: 'sheikh',
                      organizerName: organizer,
                      isQaEnabled: isQaEnabled,
                      maxQuestions: maxQuestions,
                      isRecurring: isRecurring,
                      recurringDays: isRecurring && selectedWeekDays.isNotEmpty
                          ? selectedWeekDays.join(', ')
                          : null,
                      sheikhId: announcerId,
                      lessonFormat: isGroupLesson ? 'group' : 'single',
                      sheikhIds: groupIds,
                    );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'تم نشر الدرس العام (${newEv.title}) بنجاح',
                          style: AppTypography.buttonText(),
                        ),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 3),
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تعذر نشر الفعالية: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  // =========================================================================
  // 2. نافذة إعلان درس أو مجلس علم للإدارة (شاشة إدارة المسجد)
  // =========================================================================
  static void showAdminAddPublicEventModal(
    BuildContext context,
    DataService data,
    ActiveSession session,
  ) {
    if (_blockedForWomenBranch(context, data, session)) return;
    final mosques = data.getVisibleMosques();
    final selectedMosqueId =
        session.mosqueId ?? (mosques.isNotEmpty ? mosques.first.id : '');
    final currentMosque =
        mosques.where((m) => m.id == selectedMosqueId).firstOrNull;

    final List<Sheikh> mosqueSheikhs = data.getSheikhs(mosqueId: selectedMosqueId);
    String? selectedSheikhId;

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final speakerCtrl = TextEditingController();
    final customTypeCtrl = TextEditingController();

    String eventType = 'lesson';
    String timingType = 'prayer_linked';
    String prayerName = 'maghrib';
    String prayerRelation = 'after';
    String audience = 'male';

    DateTime selectedCustomDate = DateTime.now().add(const Duration(hours: 2));
    TimeOfDay selectedCustomTime = TimeOfDay.fromDateTime(selectedCustomDate);

    bool isQaEnabled = false;
    int maxQuestions = 10;
    bool isRecurring = true;
    final Set<String> selectedWeekDays = {'السبت', 'الاثنين', 'الخميس'};

    bool isGroupLesson = false;
    final Set<String> groupSheikhIds = {};

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setMState) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
          final announcerBranch = data.branchOfMosque(selectedMosqueId);
          audience = _coerceAudience(announcerBranch, audience);

          return MihrabGlassSheetContainer(
            title: 'إعلان درس أو مجلس (إدارة المسجد)',
            icon: Icons.campaign_outlined,
            maxHeightFactor: 0.90,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildIdentityCard(
                  icon: Icons.mosque_outlined,
                  iconColor: primary,
                  label: 'المسجد المضيف',
                  value: currentMosque?.name ?? 'مسجد الإدارة',
                  badgeText: 'إدارة المسجد',
                  badgeColor: primary,
                  isDark: isDark,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),

                LessonSpeakersField(
                  isGroup: isGroupLesson,
                  onFormatChanged: (v) => setMState(() => isGroupLesson = v),
                  sheikhs: mosqueSheikhs,
                  selectedIds: groupSheikhIds,
                  onSelectionChanged: (ids) => setMState(() {
                    groupSheikhIds
                      ..clear()
                      ..addAll(ids);
                  }),
                  singleChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String?>(
                        key: ValueKey('admin_sheikh_select_$selectedSheikhId'),
                        initialValue:
                            mosqueSheikhs.any((s) => s.id == selectedSheikhId)
                                ? selectedSheikhId
                                : null,
                        isExpanded: true,
                        dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                        decoration: adminInputDecoration(
                          ctx,
                          label: 'المحاضر / الشيخ المشرف',
                          hint: 'اختر الشيخ من القائمة',
                          prefixIcon: Icons.person_outline,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: null,
                            child: Text(
                              'محاضر خارجي (كتابة يدوية)',
                              style: AppTypography.font(
                                fontSize: 13.5,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          ...mosqueSheikhs.map(
                            (s) => DropdownMenuItem(
                              value: s.id,
                              child: Text(
                                s.fullName,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.font(
                                  fontSize: 13.5,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => setMState(() {
                          selectedSheikhId = v;
                          if (v != null) {
                            final s =
                                mosqueSheikhs.firstWhere((sh) => sh.id == v);
                            speakerCtrl.text = s.fullName;
                          } else {
                            speakerCtrl.clear();
                          }
                        }),
                      ),
                      const SizedBox(height: 12),
                      if (selectedSheikhId == null) ...[
                        TextField(
                          controller: speakerCtrl,
                          style: AppTypography.font(
                            fontSize: 13.5,
                            color: textPrimary,
                          ),
                          decoration: adminInputDecoration(
                            ctx,
                            label: 'اسم المحاضر الخارجي *',
                            hint: 'أدخل اسم الشيخ يدوياً',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),

                ..._buildCommonEventFields(
                  ctx: ctx,
                  isDark: isDark,
                  primary: primary,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  titleCtrl: titleCtrl,
                  titleLabel: 'عنوان الفعالية أو الدرس *',
                  titleHint: 'مثال: شرح صحيح البخاري',
                  descCtrl: descCtrl,
                  descLabel: 'وصف مختصر أو محاور الدرس',
                  customTypeCtrl: customTypeCtrl,
                  eventType: eventType,
                  onEventTypeChanged: (v) => setMState(() => eventType = v),
                  timingType: timingType,
                  onTimingTypeChanged: (v) => setMState(() => timingType = v),
                  prayerRelation: prayerRelation,
                  onPrayerRelationChanged: (v) =>
                      setMState(() => prayerRelation = v),
                  prayerName: prayerName,
                  onPrayerNameChanged: (v) => setMState(() => prayerName = v),
                  selectedCustomDate: selectedCustomDate,
                  selectedCustomTime: selectedCustomTime,
                  onCustomDateChanged: (d) =>
                      setMState(() => selectedCustomDate = d),
                  onCustomTimeChanged: (t, d) => setMState(() {
                    selectedCustomTime = t;
                    selectedCustomDate = d;
                  }),
                  audience: audience,
                  announcerBranch: announcerBranch,
                  onAudienceChanged: (v) => setMState(
                    () => audience = _coerceAudience(announcerBranch, v),
                  ),
                  isRecurring: isRecurring,
                  onRecurringChanged: (v) => setMState(() => isRecurring = v),
                  selectedWeekDays: selectedWeekDays,
                  onToggleAllDays: () => setMState(() {
                    if (selectedWeekDays.length == kWeekDays.length) {
                      selectedWeekDays.clear();
                    } else {
                      selectedWeekDays.addAll(kWeekDays);
                    }
                  }),
                  onToggleDay: (day, sel) => setMState(() {
                    if (sel) {
                      selectedWeekDays.add(day);
                    } else {
                      selectedWeekDays.remove(day);
                    }
                  }),
                  isQaEnabled: isQaEnabled,
                  onQaChanged: (v) => setMState(() => isQaEnabled = v),
                  maxQuestions: maxQuestions,
                  onMaxQuestionsChanged: (n) => setMState(() => maxQuestions = n),
                ),
              ],
            ),
            actions: [
              _cancelButton(ctx, isDark),
              _primarySubmitButton(
                primary: primary,
                label: 'نشر الفعالية',
                onPressed: () {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يرجى إدخال عنوان الفعالية أو الدرس'),
                      ),
                    );
                    return;
                  }

                  final groupIds = LessonSpeakersField.orderedSelection(
                    mosqueSheikhs,
                    groupSheikhIds,
                  );
                  if (isGroupLesson &&
                      groupIds.length < LessonSpeakersField.minGroupSize) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('اختر شيخين على الأقل للدرس الجماعي'),
                      ),
                    );
                    return;
                  }

                  final speakerName = speakerCtrl.text.trim();
                  if (!isGroupLesson &&
                      speakerName.isEmpty &&
                      selectedSheikhId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'يرجى اختيار المحاضر أو إدخال اسم المحاضر الخارجي',
                        ),
                      ),
                    );
                    return;
                  }

                  final customName =
                      eventType == 'custom' ? customTypeCtrl.text.trim() : null;
                  if (eventType == 'custom' &&
                      (customName == null || customName.isEmpty)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يرجى إدخال اسم التصنيف المخصص'),
                      ),
                    );
                    return;
                  }

                  final calculatedDateTime = timingType == 'custom_time'
                      ? DateTime(
                          selectedCustomDate.year,
                          selectedCustomDate.month,
                          selectedCustomDate.day,
                          selectedCustomTime.hour,
                          selectedCustomTime.minute,
                        )
                      : DateTime.now().add(const Duration(hours: 2));
                  if (_isPastOneTimeLesson(
                    context,
                    isRecurring: isRecurring,
                    timingType: timingType,
                    when: calculatedDateTime,
                  )) {
                    return;
                  }

                  try {
                    final newEv = data.addCommunityEvent(
                      mosqueId: selectedMosqueId,
                      title: title,
                      description: descCtrl.text.trim(),
                      eventType: eventType,
                      customTypeName: customName,
                      timingType: timingType,
                      prayerName:
                          timingType == 'prayer_linked' ? prayerName : null,
                      prayerRelation: prayerRelation,
                      targetAudience: audience,
                      eventDateTime: calculatedDateTime,
                      organizerType: 'mosque_admin',
                      organizerName: isGroupLesson
                          ? LessonSpeakersField.joinNames(
                              groupIds.map(
                                (id) => mosqueSheikhs
                                    .firstWhere((s) => s.id == id)
                                    .fullName,
                              ),
                            )
                          : (speakerName.isNotEmpty
                              ? speakerName
                              : 'إدارة المسجد'),
                      isQaEnabled: isQaEnabled,
                      maxQuestions: maxQuestions,
                      isRecurring: isRecurring,
                      recurringDays: isRecurring && selectedWeekDays.isNotEmpty
                          ? selectedWeekDays.join(', ')
                          : null,
                      sheikhId: isGroupLesson ? groupIds.first : selectedSheikhId,
                      lessonFormat: isGroupLesson ? 'group' : 'single',
                      sheikhIds: isGroupLesson ? groupIds : const [],
                    );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'تم نشر الفعالية (${newEv.title}) بنجاح',
                          style: AppTypography.buttonText(),
                        ),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 3),
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تعذر نشر الفعالية: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  // موجه موحد للتوافق مع أي استدعاء قديم
  static void showAddPublicEventModal(
    BuildContext context,
    DataService data,
    ActiveSession session, {
    bool isFromAdmin = false,
  }) {
    if (isFromAdmin || session.role == 'mosque_admin') {
      showAdminAddPublicEventModal(context, data, session);
    } else {
      showSheikhAddPublicEventModal(context, data, session);
    }
  }

  // =========================================================================
  // 3. نافذة تعديل الدرس العام
  // =========================================================================
  static void showEditPublicEventModal(
    BuildContext context,
    DataService data,
    CommunityEvent ev, {
    bool isFromAdmin = false,
  }) {
    final mosques = data.getVisibleMosques();
    String selectedMosqueId = mosques.any((m) => m.id == ev.mosqueId)
        ? ev.mosqueId
        : (mosques.isNotEmpty ? mosques.first.id : ev.mosqueId);

    List<Sheikh> mosqueSheikhs = data.getSheikhs(mosqueId: selectedMosqueId);
    String? selectedSheikhId = ev.sheikhId;
    bool isGroupLesson = ev.lessonFormat == 'group';
    final Set<String> groupSheikhIds = {...ev.allSheikhIds};

    final titleCtrl = TextEditingController(text: ev.title);
    final descCtrl = TextEditingController(text: ev.description);
    final speakerCtrl = TextEditingController(text: ev.organizerName);
    final customTypeCtrl = TextEditingController(text: ev.customTypeName);
    String eventType = ev.eventType;
    String timingType = ev.timingType;
    String prayerName = ev.prayerName ?? 'maghrib';
    String prayerRelation = ev.prayerRelation ?? 'after';
    String audience = ev.targetAudience;

    bool isQaEnabled = ev.isQaEnabled;
    int maxQuestions = ev.maxQuestions;
    bool isRecurring = ev.isRecurring;

    DateTime selectedCustomDate = ev.eventDateTime;
    TimeOfDay selectedCustomTime = TimeOfDay.fromDateTime(ev.eventDateTime);

    final Set<String> selectedWeekDays =
        (ev.recurringDays != null && ev.recurringDays!.trim().isNotEmpty)
            ? ev.recurringDays!
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toSet()
            : {'السبت', 'الاثنين', 'الخميس'};

    showMihrabGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setMState) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;
          final primary = theme.colorScheme.primary;
          final textPrimary = isDark ? Colors.white : AppColors.lightTextPrimary;
          final textSecondary =
              isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
          final announcerBranch = data.branchOfMosque(selectedMosqueId);
          audience = _coerceAudience(announcerBranch, audience);

          return MihrabGlassSheetContainer(
            title: 'تعديل الدرس',
            icon: Icons.edit_outlined,
            maxHeightFactor: 0.90,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isFromAdmin && mosques.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: mosques.any((m) => m.id == selectedMosqueId)
                        ? selectedMosqueId
                        : mosques.first.id,
                    isExpanded: true,
                    dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                    decoration: adminInputDecoration(
                      ctx,
                      label: 'المسجد المقامة فيه الفعالية *',
                      prefixIcon: Icons.mosque_outlined,
                    ),
                    items: mosques.map((m) {
                      final addr = (m.address != null && m.address!.trim().isNotEmpty)
                          ? ' - ${m.address!.trim()}'
                          : '';
                      return DropdownMenuItem<String>(
                        value: m.id,
                        child: Text(
                          '${m.name}$addr',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: textPrimary,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setMState(() {
                      selectedMosqueId = v ?? selectedMosqueId;
                      mosqueSheikhs = data.getSheikhs(mosqueId: selectedMosqueId);
                      selectedSheikhId = null;
                      groupSheikhIds.clear();
                      speakerCtrl.clear();
                    }),
                  ),
                  const SizedBox(height: 12),
                ],

                LessonSpeakersField(
                  isGroup: isGroupLesson,
                  onFormatChanged: (v) => setMState(() => isGroupLesson = v),
                  sheikhs: mosqueSheikhs,
                  selectedIds: groupSheikhIds,
                  onSelectionChanged: (ids) => setMState(() {
                    groupSheikhIds
                      ..clear()
                      ..addAll(ids);
                  }),
                  singleChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String?>(
                        key: ValueKey('sheikh_select_edit_$selectedSheikhId'),
                        initialValue:
                            mosqueSheikhs.any((s) => s.id == selectedSheikhId)
                                ? selectedSheikhId
                                : null,
                        isExpanded: true,
                        dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                        decoration: adminInputDecoration(
                          ctx,
                          label: 'المحاضر / الشيخ المشرف',
                          hint: 'اختر الشيخ من القائمة',
                          prefixIcon: Icons.person_outline,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: null,
                            child: Text(
                              'محاضر خارجي (كتابة يدوية)',
                              style: AppTypography.font(
                                fontSize: 13.5,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          ...mosqueSheikhs.map(
                            (s) => DropdownMenuItem(
                              value: s.id,
                              child: Text(
                                s.fullName,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.font(
                                  fontSize: 13.5,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => setMState(() {
                          selectedSheikhId = v;
                          if (v != null) {
                            final s =
                                mosqueSheikhs.firstWhere((sh) => sh.id == v);
                            speakerCtrl.text = s.fullName;
                          }
                        }),
                      ),
                      const SizedBox(height: 12),
                      if (selectedSheikhId == null) ...[
                        TextField(
                          controller: speakerCtrl,
                          style: AppTypography.font(
                            fontSize: 13.5,
                            color: textPrimary,
                          ),
                          decoration: adminInputDecoration(
                            ctx,
                            label: 'اسم المحاضر الخارجي *',
                            hint: 'أدخل اسم الشيخ يدوياً',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),

                ..._buildCommonEventFields(
                  ctx: ctx,
                  isDark: isDark,
                  primary: primary,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  titleCtrl: titleCtrl,
                  titleLabel: 'عنوان الفعالية *',
                  titleHint: 'مثال: شرح رياض الصالحين',
                  descCtrl: descCtrl,
                  descLabel: 'الوصف أو المحاور',
                  customTypeCtrl: customTypeCtrl,
                  eventType: eventType,
                  onEventTypeChanged: (v) => setMState(() => eventType = v),
                  timingType: timingType,
                  onTimingTypeChanged: (v) => setMState(() => timingType = v),
                  prayerRelation: prayerRelation,
                  onPrayerRelationChanged: (v) =>
                      setMState(() => prayerRelation = v),
                  prayerName: prayerName,
                  onPrayerNameChanged: (v) => setMState(() => prayerName = v),
                  selectedCustomDate: selectedCustomDate,
                  selectedCustomTime: selectedCustomTime,
                  onCustomDateChanged: (d) =>
                      setMState(() => selectedCustomDate = d),
                  onCustomTimeChanged: (t, d) => setMState(() {
                    selectedCustomTime = t;
                    selectedCustomDate = d;
                  }),
                  audience: audience,
                  announcerBranch: announcerBranch,
                  onAudienceChanged: (v) => setMState(
                    () => audience = _coerceAudience(announcerBranch, v),
                  ),
                  isRecurring: isRecurring,
                  onRecurringChanged: (v) => setMState(() => isRecurring = v),
                  selectedWeekDays: selectedWeekDays,
                  onToggleAllDays: () => setMState(() {
                    if (selectedWeekDays.length == kWeekDays.length) {
                      selectedWeekDays.clear();
                    } else {
                      selectedWeekDays.addAll(kWeekDays);
                    }
                  }),
                  onToggleDay: (day, sel) => setMState(() {
                    if (sel) {
                      selectedWeekDays.add(day);
                    } else {
                      selectedWeekDays.remove(day);
                    }
                  }),
                  isQaEnabled: isQaEnabled,
                  onQaChanged: (v) => setMState(() => isQaEnabled = v),
                  maxQuestions: maxQuestions,
                  onMaxQuestionsChanged: (n) => setMState(() => maxQuestions = n),
                ),
              ],
            ),
            actions: [
              _cancelButton(ctx, isDark),
              _primarySubmitButton(
                primary: primary,
                label: 'حفظ التعديلات',
                onPressed: () {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  final groupIds = LessonSpeakersField.orderedSelection(
                    mosqueSheikhs,
                    groupSheikhIds,
                  );
                  if (isGroupLesson &&
                      groupIds.length < LessonSpeakersField.minGroupSize) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('اختر شيخين على الأقل للدرس الجماعي'),
                      ),
                    );
                    return;
                  }
                  final calculatedDateTime = timingType == 'custom_time'
                      ? DateTime(
                          selectedCustomDate.year,
                          selectedCustomDate.month,
                          selectedCustomDate.day,
                          selectedCustomTime.hour,
                          selectedCustomTime.minute,
                        )
                      : (ev.timingType != 'prayer_linked' ||
                              (!isRecurring &&
                                  LessonSchedule.hasEnded(ev, DateTime.now())))
                          ? DateTime.now().add(const Duration(hours: 2))
                          : ev.eventDateTime;

                  data.updateCommunityEvent(
                    eventId: ev.id,
                    title: title,
                    description: descCtrl.text.trim(),
                    eventType: eventType,
                    customTypeName:
                        eventType == 'custom' ? customTypeCtrl.text.trim() : null,
                    timingType: timingType,
                    prayerName:
                        timingType == 'prayer_linked' ? prayerName : null,
                    prayerRelation: prayerRelation,
                    targetAudience: audience,
                    organizerName: isGroupLesson
                        ? LessonSpeakersField.joinNames(
                            groupIds.map(
                              (id) => mosqueSheikhs
                                  .firstWhere((s) => s.id == id)
                                  .fullName,
                            ),
                          )
                        : speakerCtrl.text.trim(),
                    eventDateTime: calculatedDateTime,
                    isQaEnabled: isQaEnabled,
                    maxQuestions: maxQuestions,
                    isRecurring: isRecurring,
                    recurringDays: isRecurring && selectedWeekDays.isNotEmpty
                        ? selectedWeekDays.join(', ')
                        : null,
                    sheikhId: isGroupLesson ? groupIds.first : selectedSheikhId,
                    lessonFormat: isGroupLesson ? 'group' : 'single',
                    sheikhIds: isGroupLesson ? groupIds : const [],
                  );
                  Navigator.pop(ctx);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  // =========================================================================
  // حقول النموذج المشتركة بستايل محراب الزجاجي الموحّد
  // =========================================================================

  static Widget _buildIdentityCard({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required String badgeText,
    required Color badgeColor,
    required bool isDark,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: badgeColor.withValues(alpha: isDark ? 0.36 : 0.24),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.font(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: textSecondary,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.font(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: isDark ? 0.24 : 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badgeText,
              style: AppTypography.font(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static List<Widget> _buildCommonEventFields({
    required BuildContext ctx,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
    required TextEditingController titleCtrl,
    required String titleLabel,
    required String titleHint,
    required TextEditingController descCtrl,
    required String descLabel,
    required TextEditingController customTypeCtrl,
    required String eventType,
    required ValueChanged<String> onEventTypeChanged,
    required String timingType,
    required ValueChanged<String> onTimingTypeChanged,
    required String prayerRelation,
    required ValueChanged<String> onPrayerRelationChanged,
    required String prayerName,
    required ValueChanged<String> onPrayerNameChanged,
    required DateTime selectedCustomDate,
    required TimeOfDay selectedCustomTime,
    required ValueChanged<DateTime> onCustomDateChanged,
    required void Function(TimeOfDay, DateTime) onCustomTimeChanged,
    required String audience,
    required String announcerBranch,
    required ValueChanged<String> onAudienceChanged,
    required bool isRecurring,
    required ValueChanged<bool> onRecurringChanged,
    required Set<String> selectedWeekDays,
    required VoidCallback onToggleAllDays,
    required void Function(String day, bool selected) onToggleDay,
    required bool isQaEnabled,
    required ValueChanged<bool> onQaChanged,
    required int maxQuestions,
    required ValueChanged<int> onMaxQuestionsChanged,
  }) {
    final dropdownBg = isDark ? AppColors.darkCard : Colors.white;
    final itemStyle = AppTypography.font(fontSize: 13.5, color: textPrimary);

    return [
      TextField(
        controller: titleCtrl,
        style: itemStyle,
        decoration: adminInputDecoration(
          ctx,
          label: titleLabel,
          hint: titleHint,
        ),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: eventType,
        isExpanded: true,
        dropdownColor: dropdownBg,
        decoration: adminInputDecoration(ctx, label: 'نوع الفعالية'),
        items: [
          DropdownMenuItem(value: 'lesson', child: Text('درس علم وفقه', style: itemStyle)),
          DropdownMenuItem(
            value: 'mawlid',
            child: Text('مجلس صلاة على النبي ﷺ', style: itemStyle),
          ),
          DropdownMenuItem(value: 'tajweed', child: Text('دورة تجويد وإتقان', style: itemStyle)),
          DropdownMenuItem(value: 'dhikr_circle', child: Text('مجلس ذكر وتلاوة', style: itemStyle)),
          DropdownMenuItem(value: 'general', child: Text('محاضرة عامة', style: itemStyle)),
          DropdownMenuItem(value: 'custom', child: Text('مخصص (تصنيف جديد)', style: itemStyle)),
        ],
        onChanged: (v) => onEventTypeChanged(v ?? 'lesson'),
      ),
      if (eventType == 'custom') ...[
        const SizedBox(height: 10),
        TextField(
          controller: customTypeCtrl,
          style: itemStyle,
          decoration: adminInputDecoration(
            ctx,
            label: 'اسم التصنيف المخصص *',
            hint: 'مثال: السيرة النبوية، التفسير، العقيدة...',
          ),
        ),
      ],
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: timingType,
        isExpanded: true,
        dropdownColor: dropdownBg,
        decoration: adminInputDecoration(ctx, label: 'نظام التوقيت'),
        items: [
          DropdownMenuItem(
            value: 'prayer_linked',
            child: Text('مرتبط بمواقيت الصلاة', style: itemStyle),
          ),
          DropdownMenuItem(
            value: 'custom_time',
            child: Text('تاريخ ووقت مخصص', style: itemStyle),
          ),
        ],
        onChanged: (v) => onTimingTypeChanged(v ?? 'prayer_linked'),
      ),
      if (timingType == 'prayer_linked') ...[
        const SizedBox(height: 10),
        Builder(
          builder: (context) {
            final isNarrow = MediaQuery.sizeOf(context).width < 420;
            final relField = DropdownButtonFormField<String>(
              initialValue: prayerRelation,
              isExpanded: true,
              dropdownColor: dropdownBg,
              decoration: adminInputDecoration(ctx, label: 'العلاقة'),
              items: [
                DropdownMenuItem(value: 'after', child: Text('مباشرة بعد', style: itemStyle)),
                DropdownMenuItem(
                  value: 'between_adhan_iqama',
                  child: Text('بين أذان وإقامة', style: itemStyle),
                ),
                DropdownMenuItem(value: 'before', child: Text('قبل أذان', style: itemStyle)),
              ],
              onChanged: (v) => onPrayerRelationChanged(v ?? 'after'),
            );
            final pField = DropdownButtonFormField<String>(
              initialValue: prayerName,
              isExpanded: true,
              dropdownColor: dropdownBg,
              decoration: adminInputDecoration(ctx, label: 'الصلاة'),
              items: [
                DropdownMenuItem(value: 'fajr', child: Text('صلاة الفجر', style: itemStyle)),
                DropdownMenuItem(value: 'dhuhr', child: Text('صلاة الظهر', style: itemStyle)),
                DropdownMenuItem(value: 'asr', child: Text('صلاة العصر', style: itemStyle)),
                DropdownMenuItem(value: 'maghrib', child: Text('صلاة المغرب', style: itemStyle)),
                DropdownMenuItem(value: 'isha', child: Text('صلاة العشاء', style: itemStyle)),
                DropdownMenuItem(value: 'jumua', child: Text('صلاة الجمعة', style: itemStyle)),
              ],
              onChanged: (v) => onPrayerNameChanged(v ?? 'maghrib'),
            );

            if (isNarrow) {
              return Column(
                children: [
                  relField,
                  const SizedBox(height: 10),
                  pField,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: relField),
                const SizedBox(width: 8),
                Expanded(child: pField),
              ],
            );
          },
        ),
      ] else ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final now = DateTime.now();
                  final minDate = now.subtract(const Duration(days: 30));
                  final maxDate = now.add(const Duration(days: 365 * 2));
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedCustomDate,
                    firstDate: selectedCustomDate.isBefore(minDate)
                        ? selectedCustomDate
                        : minDate,
                    lastDate: selectedCustomDate.isAfter(maxDate)
                        ? selectedCustomDate
                        : maxDate,
                  );
                  if (picked != null) {
                    onCustomDateChanged(
                      DateTime(
                        picked.year,
                        picked.month,
                        picked.day,
                        selectedCustomTime.hour,
                        selectedCustomTime.minute,
                      ),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.white.withValues(alpha: 0.85),
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.30 : 0.22),
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_month_outlined, size: 19, color: primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${selectedCustomDate.year}/${selectedCustomDate.month.toString().padLeft(2, '0')}/${selectedCustomDate.day.toString().padLeft(2, '0')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: ctx,
                    initialTime: selectedCustomTime,
                  );
                  if (picked != null) {
                    onCustomTimeChanged(
                      picked,
                      DateTime(
                        selectedCustomDate.year,
                        selectedCustomDate.month,
                        selectedCustomDate.day,
                        picked.hour,
                        picked.minute,
                      ),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.white.withValues(alpha: 0.85),
                    border: Border.all(
                      color: primary.withValues(alpha: isDark ? 0.30 : 0.22),
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time_rounded, size: 19, color: primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          selectedCustomTime.format(ctx),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.font(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: audience,
        isExpanded: true,
        dropdownColor: dropdownBg,
        decoration: adminInputDecoration(ctx, label: 'الفئة المستهدفة'),
        items: _audienceItems(announcerBranch, textPrimary),
        onChanged: (v) => onAudienceChanged(v ?? audience),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: descCtrl,
        style: itemStyle,
        maxLines: 2,
        decoration: adminInputDecoration(ctx, label: descLabel),
      ),
      const SizedBox(height: 14),

      // خيار الدرس الدائم وأيام التكرار
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: isDark ? 0.08 : 0.045),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primary.withValues(alpha: isDark ? 0.28 : 0.18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              title: Text(
                'درس دائم ومتكرر',
                style: AppTypography.font(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: textPrimary,
                ),
              ),
              subtitle: Text(
                'يعيد نفسه تلقائياً حسب الأيام المحددة',
                style: AppTypography.font(fontSize: 11.8, color: textSecondary),
              ),
              value: isRecurring,
              activeThumbColor: Colors.white,
              activeTrackColor: primary,
              inactiveThumbColor: isDark ? Colors.white70 : Colors.grey.shade600,
              inactiveTrackColor: isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.black.withValues(alpha: 0.10),
              trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
              onChanged: onRecurringChanged,
            ),
            if (isRecurring) ...[
              Divider(
                height: 1,
                color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'أيام الانعقاد أسبوعياً:',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.font(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.2,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: onToggleAllDays,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                          ),
                          child: Text(
                            selectedWeekDays.length == kWeekDays.length
                                ? 'مسح الكل'
                                : 'كل الأيام',
                            style: AppTypography.font(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w800,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: kWeekDays.map((day) {
                        final isSelected = selectedWeekDays.contains(day);
                        return FilterChip(
                          label: Text(day),
                          selected: isSelected,
                          selectedColor: primary,
                          checkmarkColor: Colors.white,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white,
                          side: BorderSide(
                            color: isSelected
                                ? primary
                                : primary.withValues(alpha: isDark ? 0.30 : 0.20),
                          ),
                          labelStyle: AppTypography.font(
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? Colors.white : textPrimary,
                          ),
                          onSelected: (sel) => onToggleDay(day, sel),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),

      // استقبال الأسئلة المجهولة
      Container(
        decoration: BoxDecoration(
          color: primary.withValues(alpha: isDark ? 0.08 : 0.045),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primary.withValues(alpha: isDark ? 0.28 : 0.18),
          ),
        ),
        child: Column(
          children: [
            SwitchListTile(
              title: Text(
                'استقبال الأسئلة المجهولة',
                style: AppTypography.font(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: textPrimary,
                ),
              ),
              subtitle: Text(
                'يسمح للجمهور بطرح أسئلة دون كشف هويتهم',
                style: AppTypography.font(fontSize: 11.8, color: textSecondary),
              ),
              value: isQaEnabled,
              activeThumbColor: Colors.white,
              activeTrackColor: primary,
              inactiveThumbColor: isDark ? Colors.white70 : Colors.grey.shade600,
              inactiveTrackColor: isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.black.withValues(alpha: 0.10),
              trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
              onChanged: onQaChanged,
            ),
            if (isQaEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: TextFormField(
                  initialValue: maxQuestions.toString(),
                  keyboardType: TextInputType.number,
                  style: itemStyle,
                  decoration: adminInputDecoration(
                    ctx,
                    label: 'الحد الأقصى للأسئلة المسموحة',
                    hint: 'مثال: 10',
                  ),
                  onChanged: (v) =>
                      onMaxQuestionsChanged(int.tryParse(v) ?? 10),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  static Widget _cancelButton(BuildContext ctx, bool isDark) => TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: Text(
          'إلغاء',
          style: AppTypography.font(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white70 : AppColors.lightTextSecondary,
          ),
        ),
      );

  static Widget _primarySubmitButton({
    required Color primary,
    required String label,
    required VoidCallback onPressed,
  }) =>
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
        ),
        onPressed: onPressed,
        child: Text(
          label,
          style: AppTypography.font(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      );
}
