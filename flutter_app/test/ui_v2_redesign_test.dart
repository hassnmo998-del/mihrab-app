import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/di/injection.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/main.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/presentation/blocs/blocs.dart';
import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/discover/discover_navigation.dart';
import 'package:flutter_app/screens/discover/widgets/discover_lesson_card.dart';
import 'package:flutter_app/screens/discover/widgets/lesson_record_split_button.dart';
import 'package:flutter_app/screens/discover/widgets/quran_audio_bar.dart';
import 'package:flutter_app/screens/discover/widgets/quran_reader_view.dart';
import 'package:flutter_app/screens/discover_screen.dart';
import 'package:flutter_app/screens/settings_screen.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/services/lesson_schedule.dart';
import 'package:flutter_app/services/quran_service.dart';
import 'package:flutter_app/widgets/app_header_date_widget.dart';
import 'package:flutter_app/widgets/help_app_bar_button.dart';

/// اختبارات النسخة الجديدة من الواجهة:
/// - إصلاح AppColors.isDarkMode في الوضع النهاري
/// - الشريط العلوي (بلا أيقونة التطبيق، ترس الإعدادات، زر التبرع بقلب نابض، التاريخ بلا تقويم)
/// - الشريط السفلي العائم الزجاجي بالاختصارات الجديدة (الأذكار، الأذان، الأبطال)
/// - شريط القبة المسطحة + التمرير العرضي بين المجالس والمسجلة والتبرع
/// - كرت الدرس الجديد (العنوان المدمج، اختصار الأيام، ألوان القرب الزمني، زرا سأحضر واسأل)
/// - نقل الملف الشخصي إلى الإعدادات، وعدم وجود فيض على عرض 360px بخط 115%
void main() {
  late DataService data;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initInjection();
    data = sl<DataService>();
  });

  setUp(() {
    DiscoverNavigation.requestedPage.value = null;
    DiscoverNavigation.currentPage.value = DiscoverNavigation.lessonsPage;
    for (final role in ['mosque_admin', 'sheikh', 'cashier', 'student']) {
      data.disconnectRole(role);
    }
  });

  group('تنسيق كرت الدرس الجديد (LessonCardFormatting)', () {
    CommunityEvent makeEvent({
      String title = 'قضايا اجتماعية',
      String organizer = 'الشيخ أحمد العلي',
      bool recurring = true,
      String? days,
      String timingType = 'prayer_linked',
      String? prayerName = 'asr',
      String? prayerRelation = 'after',
      DateTime? when,
    }) =>
        CommunityEvent(
          id: 'ev-fmt',
          mosqueId: 'm-1',
          title: title,
          description: '',
          eventType: 'lesson',
          timingType: timingType,
          prayerName: prayerName,
          prayerRelation: prayerRelation,
          targetAudience: 'general',
          eventDateTime: when ?? DateTime(2026, 12, 10, 18, 0),
          organizerType: 'sheikh',
          organizerName: organizer,
          isRecurring: recurring,
          recurringDays: days,
        );

    test('يدمج عنوان الدرس مع الجامع واسم الشيخ بصياغة عربية طبيعية', () {
      expect(
        LessonCardFormatting.mergedTitle(makeEvent(), mosqueName: 'الجامع الشافعي'),
        'قضايا اجتماعية في الجامع الشافعي (للشيخ أحمد العلي)',
      );
      expect(
        LessonCardFormatting.mergedTitle(
          makeEvent(organizer: 'خالد الشامي'),
          mosqueName: 'جامع النور',
        ),
        'قضايا اجتماعية في جامع النور (للشيخ خالد الشامي)',
      );
      expect(
        LessonCardFormatting.mergedTitle(
          makeEvent(organizer: 'إدارة المسجد'),
          mosqueName: 'جامع الهدى',
        ),
        'قضايا اجتماعية في جامع الهدى (لإدارة المسجد)',
      );
      expect(
        LessonCardFormatting.mergedTitle(
          makeEvent(organizer: 'أساتذة المسجد'),
          mosqueName: 'مسجد الإمام الشافعي',
        ),
        'قضايا اجتماعية في مسجد الإمام الشافعي (لأساتذة المسجد)',
      );
    });

    test('يختصر أيام التكرار بذكاء: كل الأيام، ماعدا يوم أو يومين، أيام محددة، وفقط يوم لغير المتكرر', () {
      expect(
        LessonCardFormatting.compactSchedule(makeEvent(
          days: 'السبت, الأحد, الاثنين, الثلاثاء, الأربعاء, الخميس, الجمعة',
        )),
        'كل الأيام • بعد العصر',
      );
      expect(
        LessonCardFormatting.compactSchedule(makeEvent(
          days: 'السبت, الأحد, الاثنين, الثلاثاء, الأربعاء, الخميس',
        )),
        'كل الأيام ماعدا الجمعة • بعد العصر',
      );
      expect(
        LessonCardFormatting.compactSchedule(makeEvent(
          days: 'السبت, الأحد, الاثنين, الثلاثاء, الأربعاء',
        )),
        'كل الأيام ماعدا الخميس والجمعة • بعد العصر',
      );
      expect(
        LessonCardFormatting.compactSchedule(makeEvent(
          days: 'السبت, الاثنين',
        )),
        'السبت والاثنين • بعد العصر',
      );
      expect(
        LessonCardFormatting.compactSchedule(makeEvent(
          recurring: false,
          timingType: 'custom_time',
          prayerName: null,
          when: DateTime(2026, 12, 10, 18, 0), // الخميس
        )),
        'فقط يوم الخميس • 6:00 م',
      );
    });

    test('ألوان القرب الزمني للجلسة القادمة: أحمر <= 12 ساعة، أصفر <= 24 ساعة، رمادي > 24 ساعة', () {
      final now = DateTime(2026, 12, 8, 12, 0);
      final urgent = makeEvent(
        recurring: false,
        timingType: 'custom_time',
        prayerName: null,
        when: now.add(const Duration(hours: 6)),
      );
      final medium = makeEvent(
        recurring: false,
        timingType: 'custom_time',
        prayerName: null,
        when: now.add(const Duration(hours: 18)),
      );
      final far = makeEvent(
        recurring: false,
        timingType: 'custom_time',
        prayerName: null,
        when: now.add(const Duration(hours: 48)),
      );

      expect(
        LessonCardFormatting.nextSessionColor(
          event: urgent,
          now: now,
          isLive: false,
          isPast: false,
          isDark: false,
        ),
        const Color(0xFFDC2626),
      );
      expect(
        LessonCardFormatting.nextSessionColor(
          event: medium,
          now: now,
          isLive: false,
          isPast: false,
          isDark: false,
        ),
        const Color(0xFFB45309),
      );
      expect(
        LessonCardFormatting.nextSessionColor(
          event: far,
          now: now,
          isLive: false,
          isPast: false,
          isDark: false,
        ),
        const Color(0xFF64748B),
      );
    });
  });

  test('AppTheme.buildTheme لا يفسد AppColors.isDarkMode عند بناء الثيم الليلي بعد النهاري', () {
    AppColors.isDarkMode = false;
    AppTheme.buildTheme(isDark: false, paletteId: 'kaaba');
    AppTheme.buildTheme(isDark: true, paletteId: 'kaaba');
    expect(AppColors.isDarkMode, isFalse);
  });

  testWidgets('الهيكل الرئيسي على هاتف ضيق 360px بخط 115%: بلا فيض + زر التبرع + شريط عائم بالأسماء المختصرة',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final mosque = data.addMosque(name: 'الجامع الشافعي', address: 'الميدان', city: 'دمشق', gender: 'male');
    data.updateMosqueDonationSettings(
      mosqueId: mosque.id,
      isEnabled: true,
      accountName: 'صندوق الجامع الشافعي',
      accountNumber: 'SHAM-9988',
    );
    final ev = data.addCommunityEvent(
      mosqueId: mosque.id,
      title: 'كتاب الأذكار للإمام النووي وشرح مسائله الفقهية',
      description: 'شرح تربوي مهم',
      eventType: 'lesson',
      timingType: 'custom_time',
      targetAudience: 'general',
      eventDateTime: LessonSchedule.clock().add(const Duration(hours: 5)),
      organizerType: 'sheikh',
      organizerName: 'الشيخ أحمد العلي',
      isRecurring: true,
      recurringDays: 'السبت, الأحد, الاثنين, الثلاثاء, الأربعاء',
      isQaEnabled: true,
    );

    // إضافة عدة دروس لاحقة (بعد بضعة أيام) ليبقى الدرس الرئيسي في الأعلى كل أيام الأسبوع
    for (int i = 1; i <= 4; i++) {
      data.addCommunityEvent(
        mosqueId: mosque.id,
        title: 'درس تطبيقي رقم $i',
        description: '',
        eventType: 'lesson',
        timingType: 'custom_time',
        targetAudience: 'general',
        eventDateTime: LessonSchedule.clock().add(Duration(days: 3 + i)),
        organizerType: 'sheikh',
        organizerName: 'الشيخ خالد',
      );
    }

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<SessionBloc>(create: (_) => sl<SessionBloc>()),
          BlocProvider<ThemeCubit>(create: (_) => sl<ThemeCubit>()),
          BlocProvider<TripsBloc>(create: (_) => sl<TripsBloc>()),
          BlocProvider<CoursesBloc>(create: (_) => sl<CoursesBloc>()),
          BlocProvider<AttendanceBloc>(create: (_) => sl<AttendanceBloc>()),
          BlocProvider<RewardsBloc>(create: (_) => sl<RewardsBloc>()),
          BlocProvider<CompetitionsBloc>(create: (_) => sl<CompetitionsBloc>()),
          BlocProvider<RecitationBloc>(create: (_) => sl<RecitationBloc>()),
        ],
        child: ChangeNotifierProvider<DataService>.value(
          value: data,
          child: MaterialApp(
            locale: const Locale('ar'),
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
                child: child!,
              ),
            ),
            home: const MainShell(),
          ),
        ),
      ),
    );
    await tester.pump();

    // التحقق من الشريط السفلي العائم والاختصارات المطلوبة
    expect(find.byKey(const ValueKey('floatingGlassBottomNav')), findsOneWidget);
    expect(find.text('الأذكار'), findsOneWidget);
    expect(find.text('الأذان'), findsOneWidget);
    expect(find.text('الأذكار والرقية'), findsNothing);
    expect(find.text('الأذان والمواقيت'), findsNothing);

    // التحقق من وجود زر التبرع في الهيدر، والقبة المسطحة، وكرت الدرس المدمج بزري سأحضر واسأل
    expect(find.byKey(const ValueKey('headerDonationButton')), findsOneWidget);
    expect(find.byKey(const ValueKey('discoverDomeTabs')), findsOneWidget);
    expect(find.text('مجالس العلم العامة'), findsOneWidget);
    expect(find.textContaining('كتاب الأذكار للإمام النووي'), findsOneWidget);
    expect(find.text('سأحضر'), findsWidgets);
    expect(find.text('اسأل'), findsWidgets);

    // 1) زر «؟» بجانب «مَنَصَّة مِحْرَاب» مباشرة، والتاريخ يأخذ مساحة مريحة حتى على 360px بخط 115%
    final titleBlockRect = tester.getRect(find.byKey(const ValueKey('headerTitleBlock')));
    final brandRect = tester.getRect(find.text('مَنَصَّة مِحْرَاب'));
    final helpRect = tester.getRect(find.byType(HelpAppBarButton));
    final dateRect = tester.getRect(find.byType(AppHeaderDateWidget));
    final donationRect = tester.getRect(find.byKey(const ValueKey('headerDonationButton')));
    expect((helpRect.center.dy - brandRect.center.dy).abs(), lessThan(8));
    expect(helpRect.right, lessThanOrEqualTo(brandRect.left));
    expect(titleBlockRect.width, greaterThanOrEqualTo(140));
    expect(dateRect.width, lessThanOrEqualTo(titleBlockRect.width + 0.5));
    expect(donationRect.right, lessThan(dateRect.left));

    // 2) جملة «مجالس العلم العامة» وسطر الوصف فوق صف الأزرار (بحث / فرز / إعلان درس)
    expect(find.text('مواعيد الدروس والمجالس الشرعية في المساجد.'), findsOneWidget);
    final headingRect = tester.getRect(find.text('مجالس العلم العامة'));
    final searchToggleRect = tester.getRect(find.byKey(const ValueKey('discoverSearchToggle')));
    expect(headingRect.bottom, lessThanOrEqualTo(searchToggleRect.top));

    // 3) خط إضاءة القبة المسطحة ملتصق بأعلى القبة ولا يتقاطع مع كلمة «مجالس العلم»
    final domeRectLessons = tester.getRect(find.byKey(const ValueKey('discoverDomeTabs')));
    final indicatorLessonsRect = tester.getRect(find.byKey(const ValueKey('domeTabIndicator')));
    final tabLabelRect = tester.getRect(find.text('مجالس العلم'));
    expect(indicatorLessonsRect.bottom, lessThan(tabLabelRect.top));

    // 4) داخل كرت الدرس: اسم الشيخ في السطر العلوي، وسطرا القادم وكل إيمت فوق بعضهما
    expect(find.byKey(ValueKey('lessonSpeaker-${ev.id}')), findsOneWidget);
    expect(find.text('الشيخ أحمد العلي'), findsWidgets);
    final nextRect = tester.getRect(find.byKey(ValueKey('nextSession-${ev.id}')));
    final scheduleRect = tester.getRect(find.byKey(ValueKey('lessonSchedule-${ev.id}')));
    expect(nextRect.bottom, lessThanOrEqualTo(scheduleRect.top));

    // 4.5) عند السكرول العمودي للأسفل تصعد التدرجة والقبة ديناميكياً مع الكروت ثم تعود بالرجوع للأعلى
    await tester.drag(find.byKey(ValueKey('lessonCard-${ev.id}')), const Offset(0, -140));
    await tester.pumpAndSettle();
    final domeRectScrolled = tester.getRect(find.byKey(const ValueKey('discoverDomeTabs')));
    expect(domeRectScrolled.top, lessThan(domeRectLessons.top));

    await tester.drag(find.byType(NestedScrollView), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('discoverDomeTabs'))), equals(domeRectLessons));

    // 5) عند الانتقال إلى «الدروس المسجلة» تبقى القبة ثابتة في مكانها تماماً وتنزلق الإضاءة نحو اليسار (RTL)
    await tester.tap(find.byKey(const ValueKey('discoverDomeTab_archive')));
    await tester.pumpAndSettle();
    final domeRectArchive = tester.getRect(find.byKey(const ValueKey('discoverDomeTabs')));
    final indicatorArchiveRect = tester.getRect(find.byKey(const ValueKey('domeTabIndicator')));
    expect(domeRectArchive, equals(domeRectLessons));
    expect(indicatorArchiveRect.center.dx, lessThan(indicatorLessonsRect.center.dx));

    // 6) الضغط على زر التبرع ينقل إلى صفحة التبرع مع بقاء القبة ثابتة في مكانها وتلاشي إضاءتها
    await tester.tap(find.byKey(const ValueKey('headerDonationButton')));
    await tester.pumpAndSettle();
    expect(find.text('التبرع الإلكتروني ودعم بيوت الله'), findsOneWidget);
    expect(DiscoverNavigation.currentPage.value, DiscoverNavigation.donationsPage);
    final domeRectDonations = tester.getRect(find.byKey(const ValueKey('discoverDomeTabs')));
    expect(domeRectDonations, equals(domeRectLessons));
    expect(find.byKey(const ValueKey('domeTabIndicator')), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets('الإعدادات تحتوي قسم الملف الشخصي والحساب بعد نقله من الشريط العلوي', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [BlocProvider<ThemeCubit>(create: (_) => sl<ThemeCubit>())],
        child: ChangeNotifierProvider<DataService>.value(
          value: data,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settingsAccountSection')), findsOneWidget);
    expect(find.text('الحساب والأقسام'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('شريط البحث في مجالس العلم يفتح بالنقر ويختفي عند النقر خارجه وهو فارغ', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: data,
        child: MaterialApp(home: Scaffold(body: DiscoverScreen(onOpenScanner: () {}))),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('discoverSearchField')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('discoverSearchToggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('discoverSearchField')), findsOneWidget);

    // النقر خارج حقل البحث وهو فارغ يطويه
    await tester.tap(find.text('مجالس العلم العامة'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('discoverSearchField')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('على Android: الدروس التي تصل لاحقاً تظهر فوراً والسحب للتحديث من وسط القائمة يعمل',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // تنظيف كل الدروس لمحاكاة تشغيل أولي نظيف بوضع Debug قبل وصول المزامنة
    for (final e in List<CommunityEvent>.from(data.getCommunityEvents())) {
      data.deleteCommunityEvent(e.id);
    }

    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: data,
        child: MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
          home: Scaffold(body: DiscoverScreen(onOpenScanner: () {})),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('لا توجد مجالس قادمة حالياً'), findsOneWidget);

    // وصول الدروس لاحقاً كما يحدث بعد syncWithSupabase / refreshDiscoverEvents
    final m = data.addMosque(name: 'جامع الإيمان', address: 'المزرعة', city: 'دمشق', gender: 'male');
    data.addCommunityEvent(
      mosqueId: m.id,
      title: 'درس العقيدة الطحاوية',
      description: '',
      eventType: 'lesson',
      timingType: 'custom_time',
      targetAudience: 'general',
      eventDateTime: LessonSchedule.clock().add(const Duration(hours: 3)),
      organizerType: 'sheikh',
      organizerName: 'الشيخ سعيد',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('درس العقيدة الطحاوية'), findsOneWidget);

    // تمرير عرضي بالإصبع على Android
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(DiscoverNavigation.currentPage.value, DiscoverNavigation.archivePage);

    // عودة بالتمرير العرضي
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(DiscoverNavigation.currentPage.value, DiscoverNavigation.lessonsPage);
    expect(find.textContaining('درس العقيدة الطحاوية'), findsOneWidget);

    // التحقق من السحب للتحديث من وسط القائمة (body) على Android
    final refreshIndicator = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator));
    expect(refreshIndicator.notificationPredicate, isNotNull);
    await tester.fling(find.textContaining('درس العقيدة الطحاوية'), const Offset(0, 320), 800);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('فهرس القرآن الجديد: بلا شريط صوت، قبة ثلاثية نصية منزلقة، كروت موحدة بلا إيموجي، وتمرير عرضي',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    QuranService.setMockLoadedForTesting();

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
            child: child!,
          ),
        ),
        home: Scaffold(body: QuranReaderView(onExit: () {})),
      ),
    );
    await tester.pumpAndSettle();

    // لا يوجد شريط صوت في شاشة الفهرس
    expect(find.byType(QuranAudioBar), findsNothing);
    expect(find.text('القرآن الكريم'), findsOneWidget);

    // القبة الثلاثية النصية بالتسميات المطلوبة فقط (بلا أيقونات ولا إيموجي)
    expect(find.byKey(const ValueKey('quranDomeTabs')), findsOneWidget);
    expect(find.text('السور'), findsOneWidget);
    expect(find.text('الأجزاء'), findsOneWidget);
    expect(find.text('الصفحات'), findsOneWidget);
    expect(find.textContaining('🕋'), findsNothing);
    expect(find.textContaining('🕌'), findsNothing);
    expect(find.text('مكية'), findsWidgets);

    // ثبات القبة وانزلاق شعاع الإضاءة عند الانتقال بين السور → الأجزاء → الصفحات
    final domeRect0 = tester.getRect(find.byKey(const ValueKey('quranDomeTabs')));
    final ind0 = tester.getRect(find.byKey(const ValueKey('quranDomeIndicator')));

    await tester.tap(find.byKey(const ValueKey('quranDomeTab_1')));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('quranDomeTabs'))), equals(domeRect0));
    final ind1 = tester.getRect(find.byKey(const ValueKey('quranDomeIndicator')));
    expect(ind1.center.dx, lessThan(ind0.center.dx));
    expect(find.textContaining('الجزء 1'), findsWidgets);

    // تمرير عرضي بالإصبع إلى «الصفحات»
    await tester.drag(find.byType(PageView), const Offset(280, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('quranDomeTabs'))), equals(domeRect0));
    final ind2 = tester.getRect(find.byKey(const ValueKey('quranDomeIndicator')));
    expect(ind2.center.dx, lessThan(ind1.center.dx));

    // فتح البحث من أيقونته وإغلاقه بالنقر خارجه وهو فارغ
    expect(find.byKey(const ValueKey('quranIndexSearchField')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('quranIndexSearchToggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quranIndexSearchField')), findsOneWidget);
    await tester.tap(find.text('القرآن الكريم'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quranIndexSearchField')), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'موجة 10 في الفعاليات: صاحب الدرس يرى «درسك» وأزرار بدء الدرس ورفع الملف والتعديل والحذف داخل نافذة التفاصيل الزجاجية، وكل النوافذ موحدة',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final mosque = data.addMosque(
        name: 'جامع الإيمان',
        address: 'حي السبيل',
        city: 'حلب',
        gender: 'male',
      );
      final sheikh = data.addSheikh(mosque.id, 'الشيخ زكريا', '0911');
      final otherSheikh = data.addSheikh(mosque.id, 'الشيخ محمود', '0922');

      final myLesson = data.addCommunityEvent(
        mosqueId: mosque.id,
        title: 'شرح الأصول الثلاثة',
        description: 'محاور الدرس المختصرة',
        eventType: 'lesson',
        timingType: 'custom_time',
        targetAudience: 'general',
        eventDateTime: DateTime.now().add(const Duration(hours: 4)),
        organizerType: 'sheikh',
        organizerName: sheikh.fullName,
        sheikhId: sheikh.id,
        isQaEnabled: true,
        isRecurring: true,
        recurringDays: 'السبت',
      );
      final otherLesson = data.addCommunityEvent(
        mosqueId: mosque.id,
        title: 'درس الفقه الميسر',
        description: 'درس شيخ آخر في نفس الجامع',
        eventType: 'lesson',
        timingType: 'custom_time',
        targetAudience: 'general',
        eventDateTime: DateTime.now().add(const Duration(hours: 6)),
        organizerType: 'sheikh',
        organizerName: otherSheikh.fullName,
        sheikhId: otherSheikh.id,
        isQaEnabled: true,
        isRecurring: true,
        recurringDays: 'الأحد',
      );

      // سيناريو الجلستين معاً (شيخ + مدير مسجد):
      // «درسك» و«إدارة دروسي» تقتصران على دروس الشيخ نفسه فقط لا كل الجامع!
      data.setRoleSession(ActiveSession(
        role: 'sheikh',
        name: sheikh.fullName,
        code: sheikh.code,
        mosqueId: mosque.id,
        sheikhId: sheikh.id,
        gender: 'male',
      ));
      data.setRoleSession(ActiveSession(
        role: 'mosque_admin',
        name: mosque.name,
        code: mosque.accessCode,
        mosqueId: mosque.id,
        gender: 'male',
      ));

      await tester.pumpWidget(
        ChangeNotifierProvider<DataService>.value(
          value: data,
          child: MaterialApp(
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.15),
                ),
                child: child!,
              ),
            ),
            home: Scaffold(body: DiscoverScreen(onOpenScanner: () {})),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // درس الشيخ المسجّل يظهر عليه «درسك»، ودرس الشيخ الآخر في نفس الجامع يُبقي اسم الشيخ الحقيقي
      expect(
        tester.widget<Text>(find.byKey(ValueKey('lessonSpeaker-${myLesson.id}'))).data,
        'درسك',
      );
      expect(
        tester.widget<Text>(find.byKey(ValueKey('lessonSpeaker-${otherLesson.id}'))).data,
        'الشيخ محمود',
      );
      expect(find.byType(LessonRecordSplitButton), findsNothing);

      // التحقق من تمييز «في جامع الإيمان» بلون رمادي مختلف عن لون عنوان الدرس
      final titleWidget = tester.widget<Text>(
        find.byKey(ValueKey('lessonTitle-${myLesson.id}')),
      );
      final titleSpans = titleWidget.textSpan! as TextSpan;
      expect(titleSpans.children!.length, 2);
      expect(
        (titleSpans.children![0] as TextSpan).style!.color,
        isNot(equals((titleSpans.children![1] as TextSpan).style!.color)),
      );

      // النقر على الكرت يفتح نافذة التفاصيل الزجاجية وفيها الزران الجديدان بدء الدرس + رفع ملف + تعديل + حذف
      await tester.tap(find.byKey(ValueKey('lessonCard-${myLesson.id}')));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('تفاصيل الدرس'), findsOneWidget);
      expect(find.byType(LessonRecordSplitButton), findsOneWidget);
      expect(find.text('بدء الدرس'), findsOneWidget);
      expect(find.text('رفع ملف صوتي'), findsOneWidget);
      expect(find.text('تعديل الدرس'), findsOneWidget);
      expect(find.text('حذف'), findsOneWidget);

      // فتح نافذة التعديل الزجاجية من التفاصيل
      await tester.tap(find.text('تعديل الدرس'));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('تعديل الدرس'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();

      // فتح نافذة «إدارة دروسي» — يجب أن تعرض درس الشيخ فقط وليس درس الشيخ الآخر في الجامع!
      await tester.tap(find.byKey(const ValueKey('manageMyLessonsButton')));
      await tester.pumpAndSettle();
      final mgmtSheet = find.byType(MihrabGlassSheetContainer);
      expect(mgmtSheet, findsOneWidget);
      expect(
        find.descendant(of: mgmtSheet, matching: find.text('شرح الأصول الثلاثة')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: mgmtSheet, matching: find.text('درس الفقه الميسر')),
        findsNothing,
      );
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();

      // فتح نافذة فرز المجالس بالستايل الزجاجي الجديد
      await tester.tap(find.byKey(const ValueKey('discoverFilterButton')));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('فرز مجالس العلم حسب النوع'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );
}
