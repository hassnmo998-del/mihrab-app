import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_attendance_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_events_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_initiatives_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_memorization_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_messages_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_overview_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_students_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_tracks_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_trips_tab.dart';
import 'package:flutter_app/screens/sheikh/widgets/sheikh_header_banner.dart';
import 'package:flutter_app/screens/sheikh/widgets/sheikh_quran_recitation_inputs.dart';
import 'package:flutter_app/screens/sheikh/widgets/sheikh_today_recitations_card.dart';
import 'package:flutter_app/screens/sheikh_screen.dart';
import 'package:flutter_app/services/data_service.dart';

void main() {
  late DataService dataService;
  late Mosque mosque;
  late Sheikh sheikh;
  late Halaqa halaqa1;
  late Halaqa halaqa2;
  late Student student1;
  late Student student2;
  late RecitationTrack customTrack;

  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
    await dataService.init();

    mosque = dataService.addMosque(
      name: 'جامع النور',
      city: 'دمشق',
      gender: 'male',
      address: 'حي المهاجرين',
      phone: '0911223344',
    );
    sheikh = dataService.addSheikh(
      mosque.id,
      'الشيخ أبو بكر الصديق',
      '0933445566',
    );
    halaqa1 = dataService.addHalaqa(
      mosqueId: mosque.id,
      sheikhId: sheikh.id,
      name: 'حلقة الإتقان',
      schedule: 'السبت - الإثنين (عصراً)',
      daysOfWeek: const [6, 1],
      ageGroupMin: 8,
      ageGroupMax: 15,
    );
    halaqa2 = dataService.addHalaqa(
      mosqueId: mosque.id,
      sheikhId: sheikh.id,
      name: 'حلقة التلاوة',
      schedule: 'الأحد - الثلاثاء (مغرباً)',
      daysOfWeek: const [7, 2],
      ageGroupMin: 12,
      ageGroupMax: 19,
    );
    student1 = dataService.addStudent(
      mosqueId: mosque.id,
      halaqaId: halaqa1.id,
      fullName: 'زيد بن ثابت',
      gender: 'male',
      phone: '0944112233',
      birthDate: '12',
      notes: 'متقن في الحفظ',
      welcomePoints: 95,
    );
    student2 = dataService.addStudent(
      mosqueId: mosque.id,
      halaqaId: halaqa2.id,
      fullName: 'معاذ بن جبل',
      gender: 'male',
      phone: '0955667788',
      birthDate: '14',
      welcomePoints: 60,
    );
    customTrack = dataService.addRecitationTrack(
      mosqueId: mosque.id,
      name: 'متن الجزرية',
      category: 'matn',
      unitLabel: 'بيت',
      totalUnits: 109,
      pointsPerUnit: 2,
      targetHalaqaIds: [halaqa1.id],
      sheikhId: sheikh.id,
    );
    dataService.addInitiative(
      mosqueId: mosque.id,
      name: 'مبادرة الفجر',
      description: 'صلاة الفجر في المسجد',
      presentPoints: 15,
      halaqaIds: [halaqa1.id],
    );
    dataService.addTrip(
      mosqueId: mosque.id,
      title: 'رحلة الغوطة',
      destination: 'حديقة تشرين',
      tripDate: DateTime.now().add(const Duration(days: 5)),
      meetingTime: '8:00 ص',
      deadlineDate: DateTime.now().add(const Duration(days: 3)),
      requiredItems: 'مصحف وماء',
      targetHalaqaIds: [halaqa1.id],
      targetStudentIds: [student1.id],
      description: 'رحلة ترفيهية',
    );
    dataService.setRoleSession(ActiveSession(
      role: 'sheikh',
      name: sheikh.fullName,
      code: sheikh.code,
      mosqueId: mosque.id,
      sheikhId: sheikh.id,
      mosqueName: mosque.name,
    ));
  });

  Widget wrap(Widget child, {bool dark = false, double textScale = 1.15}) {
    return ChangeNotifierProvider<DataService>.value(
      value: dataService,
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, w) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: w!,
          ),
        ),
        home: Scaffold(body: child),
      ),
    );
  }

  void configureMobile(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Wave 11 — Sheikh Hub & Header (360px / 1.15x)', () {
    testWidgets('Hub displays exact 9 section titles in exact order, no TabBar, QR sheet without print button, and preserves scroll offset', (tester) async {
      configureMobile(tester);
      await tester.pumpWidget(wrap(const SheikhScreen()));
      await tester.pumpAndSettle();

      expect(find.byType(SheikhHeaderBanner), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(find.text(sheikh.fullName), findsOneWidget);

      const expectedOrder = [
        'رصد الحضور',
        'طلاب الحلقة',
        'التسميع',
        'المبادرات',
        'المناهج الخاصة بالحلقة',
        'رحلات وأنشطة الحلقة',
        'إدارة مجالسي العامة',
        'التواصل',
        'جدول المتابعة الشاملة',
      ];

      double previousDy = -1;
      for (final title in expectedOrder) {
        final finder = find.text(title);
        expect(finder, findsOneWidget);
        final dy = tester.getTopLeft(finder).dy;
        expect(dy, greaterThan(previousDy), reason: 'Order mismatch at $title');
        previousDy = dy;
      }

      // Tap Sheikh QR button -> glass sheet opens without print button
      await tester.tap(find.byKey(const ValueKey('sheikhQrButton')));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('باركود المحفظ'), findsWidgets);
      expect(find.text('طباعة'), findsNothing);
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();

      // Scroll down to bottom card, open Overview, go back -> scroll offset preserved!
      final hubScroll = find.byKey(const ValueKey('sheikhHubScroll'));
      await tester.drag(hubScroll, const Offset(0, -300));
      await tester.pumpAndSettle();
      final scrollBefore =
          tester.widget<SingleChildScrollView>(hubScroll).controller!.offset;
      expect(scrollBefore, greaterThan(0));

      final overviewCard =
          find.byKey(const ValueKey('sheikhSectionCard_overview'));
      await tester.ensureVisible(overviewCard);
      await tester.tap(overviewCard);
      await tester.pumpAndSettle();
      expect(find.byType(SheikhOverviewTab), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
      await tester.pumpAndSettle();
      final scrollAfter =
          tester.widget<SingleChildScrollView>(hubScroll).controller!.offset;
      expect(scrollAfter, closeTo(scrollBefore, 20));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Hub renders cleanly in dark mode without overflow', (tester) async {
      configureMobile(tester);
      await tester.pumpWidget(wrap(const SheikhScreen(), dark: true));
      await tester.pumpAndSettle();

      expect(find.byType(SheikhHeaderBanner), findsOneWidget);
      expect(find.text('رصد الحضور'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Wave 11 — Individual Sheikh Sections (360px / 1.15x)', () {
    testWidgets('SheikhAttendanceTab shows clean cards (name only, no points/numbering, 3 buttons) and opens glass points sheet', (tester) async {
      configureMobile(tester);
      await tester.pumpWidget(wrap(
        SheikhAttendanceTab(
          sheikh: sheikh,
          students: [student1, student2],
          halaqat: [halaqa1, halaqa2],
          isDark: false,
          onBack: () {},
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('رصد الحضور'), findsOneWidget);
      expect(find.text(student1.fullName), findsOneWidget);
      // Back arrow uses Icons.arrow_back_rounded (never inverted arrow_forward_rounded)
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
      // No serial numbering 01 and no points displayed on attendance card
      expect(find.text('01'), findsNothing);
      expect(find.text('95 نقطة'), findsNothing);
      final presentBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'حاضر').first,
      );
      expect(
        presentBtn.style?.shape?.resolve({}),
        isA<RoundedRectangleBorder>(),
      );
      expect(find.text('متأخر'), findsWidgets);
      expect(find.text('غائب'), findsWidgets);

      // Open Attendance Points glass sheet
      await tester.tap(find.text('نقاط الحضور'));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('نقاط الحضور والغياب'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SheikhStudentsTab supports collapsible search, glass filter sheet, and manual points tooltip', (tester) async {
      configureMobile(tester);
      await tester.pumpWidget(wrap(
        SheikhStudentsTab(
          sheikh: sheikh,
          students: [student1, student2],
          halaqat: [halaqa1, halaqa2],
          isDark: false,
          onBack: () {},
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('طلاب الحلقة'), findsOneWidget);
      expect(find.text('01'), findsNothing);
      expect(find.byTooltip('وضع نقاط يدوي (إضافة / خصم)'), findsWidgets);

      // Open filter sheet
      await tester.tap(find.byTooltip('فرز وترتيب'));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();

      // Open collapsible search
      await tester.tap(find.byTooltip('بحث'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SheikhMemorizationTab renders cleanly, switches all 3 Quran modes, opens glass multi-surah sheet, and preselects initialTrackId', (tester) async {
      configureMobile(tester);
      await tester.pumpWidget(wrap(
        SheikhMemorizationTab(
          sheikh: sheikh,
          students: [student1, student2],
          halaqat: [halaqa1, halaqa2],
          isDark: false,
          onBack: () {},
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('التسميع'), findsOneWidget);
      expect(find.byType(SheikhQuranRecitationInputs), findsOneWidget);
      expect(find.byType(SheikhTodayRecitationsCard), findsOneWidget);

      // Switch to Multi-Surah and open glass sheet
      await tester.tap(find.text('سور كاملة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('اختيار السور'));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('اختيار سور التسميع (تعدد)'), findsOneWidget);
      await tester.tap(find.textContaining('تم ('));
      await tester.pumpAndSettle();

      // Switch to Multi-Juz
      await tester.tap(find.text('أجزاء كاملة'));
      await tester.pumpAndSettle();
      expect(find.text('الأجزاء المسمّعة'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify initialTrackId pre-selection from Tracks
      await tester.pumpWidget(wrap(
        SheikhMemorizationTab(
          sheikh: sheikh,
          students: [student1, student2],
          halaqat: [halaqa1, halaqa2],
          isDark: true,
          onBack: () {},
          initialTrackId: customTrack.id,
        ),
        dark: true,
      ));
      await tester.pumpAndSettle();
      expect(find.text('حفظ تسميع متن الجزرية ورصد النقاط'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SheikhTracksTab, SheikhTripsTab, SheikhInitiativesTab, SheikhEventsTab, SheikhMessagesTab, and SheikhOverviewTab render cleanly without overflow', (tester) async {
      configureMobile(tester);

      // 1. Tracks + Add Track glass sheet
      String? jumpedTrackId;
      await tester.pumpWidget(wrap(
        SheikhTracksTab(
          sheikh: sheikh,
          halaqat: [halaqa1, halaqa2],
          isDark: false,
          onBack: () {},
          onReciteTrack: (id) => jumpedTrackId = id,
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('المناهج الخاصة بالحلقة'), findsOneWidget);
      expect(find.text('متن الجزرية'), findsOneWidget);
      expect(find.text('01'), findsNothing);
      await tester.tap(find.text('رصد تسميع').first);
      await tester.pumpAndSettle();
      expect(jumpedTrackId, isNotNull);

      await tester.tap(find.text('إضافة منهج'));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      await tester.tap(find.byTooltip('إغلاق'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'SheikhTracksTab overflow');

      // 2. Trips
      await tester.pumpWidget(wrap(
        SheikhTripsTab(
          sheikh: sheikh,
          students: [student1, student2],
          halaqat: [halaqa1, halaqa2],
          allSheikhs: [sheikh],
          isDark: false,
          onBack: () {},
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('رحلات وأنشطة الحلقة'), findsOneWidget);
      expect(find.text('رحلة الغوطة'), findsOneWidget);
      expect(find.text('01'), findsNothing);
      expect(tester.takeException(), isNull, reason: 'SheikhTripsTab overflow');

      // 3. Initiatives
      await tester.pumpWidget(wrap(
        SheikhInitiativesTab(
          sheikh: sheikh,
          isDark: false,
          onBack: () {},
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('المبادرات'), findsOneWidget);
      expect(find.text('مبادرة الفجر'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'SheikhInitiativesTab overflow');

      // 4. Events
      await tester.pumpWidget(wrap(
        SheikhEventsTab(
          sheikh: sheikh,
          isDark: false,
          onBack: () {},
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('إدارة مجالسي العامة'), findsOneWidget);
      expect(find.text('إعلان درس جديد'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'SheikhEventsTab overflow');

      // 5. Messages
      await tester.pumpWidget(wrap(
        SheikhMessagesTab(
          sheikh: sheikh,
          halaqat: [halaqa1, halaqa2],
          isDark: false,
          onBack: () {},
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('التواصل'), findsOneWidget);
      expect(find.text(student1.fullName), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'SheikhMessagesTab overflow');

      // 6. Overview (mobile card layout + glass filter sheet)
      await tester.pumpWidget(wrap(
        SheikhOverviewTab(
          sheikh: sheikh,
          halaqat: [halaqa1, halaqa2],
          isDark: true,
          onBack: () {},
        ),
        dark: true,
      ));
      await tester.pumpAndSettle();
      expect(find.text('جدول المتابعة الشاملة'), findsOneWidget);
      expect(find.text(student1.fullName), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'SheikhOverviewTab overflow');
    });
  });
}
