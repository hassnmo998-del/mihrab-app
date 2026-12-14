import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/presentation/widgets/mihrab_icons.dart';
import 'package:flutter_app/screens/admin/tabs/admin_courses_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_design_studio_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_events_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_halaqat_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_initiatives_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_messages_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_overview_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_rewards_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_sheikhs_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_students_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_tracks_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_trips_tab.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/admin/widgets/admin_header_banner.dart';
import 'package:flutter_app/screens/mosque_admin_screen.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/widgets/manual_points_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DataService dataService;
  late Mosque mosque;
  late Sheikh sheikh;
  late Halaqa halaqa1;
  late Halaqa halaqa2;
  late Student student1;
  late Student student2;

  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
    await dataService.init();

    mosque = dataService.addMosque(
      name: 'جامع الإيمان',
      city: 'دمشق',
      gender: 'male',
      address: 'حي المزة',
      phone: '0911223344',
    );
    sheikh = dataService.addSheikh(
      mosque.id,
      'الشيخ عبد الله النووي',
      '0933445566',
    );
    halaqa1 = dataService.addHalaqa(
      mosqueId: mosque.id,
      sheikhId: sheikh.id,
      name: 'حلقة الإمام الشاطبي',
      schedule: 'السبت - الإثنين (عصراً)',
      daysOfWeek: const [6, 1],
      ageGroupMin: 8,
      ageGroupMax: 15,
    );
    halaqa2 = dataService.addHalaqa(
      mosqueId: mosque.id,
      sheikhId: sheikh.id,
      name: 'حلقة الإمام الجزري',
      schedule: 'الأحد - الثلاثاء (مغرباً)',
      daysOfWeek: const [7, 2],
      ageGroupMin: 12,
      ageGroupMax: 20,
    );
    student1 = dataService.addStudent(
      mosqueId: mosque.id,
      halaqaId: halaqa1.id,
      fullName: 'أنس بن مالك',
      gender: 'male',
      phone: '0944112233',
      birthDate: '11',
      notes: 'متميز في التجويد',
      welcomePoints: 120,
    );
    student2 = dataService.addStudent(
      mosqueId: mosque.id,
      halaqaId: halaqa2.id,
      fullName: 'بلال بن رباح',
      gender: 'male',
      phone: '0955667788',
      birthDate: '14',
      welcomePoints: 250,
    );

    dataService.setRoleSession(
      ActiveSession(
        role: 'mosque_admin',
        name: mosque.name,
        code: mosque.accessCode,
        mosqueId: mosque.id,
        mosqueName: mosque.name,
      ),
    );
  });

  Widget buildApp(Widget child, {bool dark = false, double textScale = 1.15}) {
    return ChangeNotifierProvider<DataService>.value(
      value: dataService,
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, widget) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: widget!,
          ),
        ),
        home: Scaffold(body: SafeArea(child: child)),
      ),
    );
  }

  void configurePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  group('Wave 7: Mosque Admin Hub & Header Redesign', () {
    testWidgets(
      'renders clean gradient header, 12 section cards without dividers/TabBar, and zero overflows on 360px 115%',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(buildApp(const MosqueAdminScreen(), dark: true));
        await tester.pumpAndSettle();

        expect(find.byType(AdminHeaderBanner), findsOneWidget);
        expect(find.byType(TabBar), findsNothing);

        // اسم المسجد فقط بلا سطر الموقع ولا شارة الاعتماد القديمة
        expect(find.text('جامع الإيمان'), findsOneWidget);
        expect(find.textContaining('الموقع المعتمد'), findsNothing);
        expect(find.textContaining('مسجد معتمد رسمياً'), findsNothing);
        expect(find.textContaining('دمشق'), findsNothing);
        expect(find.textContaining('🧕🏻'), findsNothing);

        // أزرار الترويسة المطلوبة بأيقونة الباركود الحقيقية وإعداد التبرع
        expect(find.text('إعداد التبرع'), findsOneWidget);
        expect(find.byKey(const ValueKey('adminEditMosqueButton')), findsOneWidget);
        expect(find.byKey(const ValueKey('adminWomenBranchButton')), findsOneWidget);
        expect(find.byType(MihrabHijabIcon), findsOneWidget);
        expect(find.byIcon(Icons.female_rounded), findsNothing);
        expect(find.byKey(const ValueKey('adminDirectorQrButton')), findsOneWidget);
        expect(find.byKey(const ValueKey('adminCashierQrButton')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('adminDirectorQrButton')),
            matching: find.byIcon(Icons.qr_code_2_rounded),
          ),
          findsOneWidget,
        );

        // جميع الأقسام الـ 12 بالعناوين والترتيب المعتمد وبلا فواصل Divider
        expect(find.byType(Divider), findsNothing);
        const expectedTitles = [
          'مشايخ المسجد',
          'حلقات المسجد',
          'طلاب المسجد',
          'الدورات',
          'رسائل الطلاب',
          'المتون والمناهج',
          'المبادرات',
          'الرحلات',
          'الجوائز',
          'الفعاليات العامة',
          'جدول المتابعة الشاملة',
          'تصميم البطاقات',
        ];
        for (final title in expectedTitles) {
          expect(find.text(title), findsOneWidget);
        }

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'header buttons open glass bottom sheets (Donation, Director QR, Cashier QR) without print button',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(buildApp(const MosqueAdminScreen()));
        await tester.pumpAndSettle();

        // 1. إعداد التبرع
        await tester.tap(find.byKey(const ValueKey('adminDonationSettingsButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('تفعيل استقبال التبرعات'), findsOneWidget);
        await tester.tap(find.text('إلغاء'));
        await tester.pumpAndSettle();

        // 2. باركود الإدارة بلا زر طباعة
        await tester.tap(find.byKey(const ValueKey('adminDirectorQrButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('باركود الإدارة'), findsOneWidget);
        expect(find.text(mosque.accessCode), findsOneWidget);
        expect(find.text('نسخ الكود'), findsOneWidget);
        expect(find.text('مشاركة'), findsOneWidget);
        expect(find.text('طباعة'), findsNothing);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        // 3. باركود الصراف بلا زر طباعة
        await tester.tap(find.byKey(const ValueKey('adminCashierQrButton')));
        await tester.pumpAndSettle();
        expect(find.text('باركود الصراف'), findsOneWidget);
        expect(find.text(mosque.effectiveCashierCode), findsOneWidget);
        expect(find.text('طباعة'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tapping any section replaces mosque header with section header and back returns to hub',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(buildApp(const MosqueAdminScreen()));
        await tester.pumpAndSettle();

        // الدخول لقسم المشايخ
        await tester.tap(find.byKey(const ValueKey('adminSectionCard_sheikhs')));
        await tester.pumpAndSettle();
        expect(find.byType(AdminHeaderBanner), findsNothing);
        expect(find.byType(AdminSheikhsTab), findsOneWidget);
        expect(find.text('مشايخ المسجد'), findsOneWidget);

        // الرجوع للرئيسية
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();
        expect(find.byType(AdminHeaderBanner), findsOneWidget);

        // الدخول لقسم الدورات (قسم داخلي بغلاف الترويسة الجديدة)
        await tester.tap(find.byKey(const ValueKey('adminSectionCard_courses')));
        await tester.pumpAndSettle();
        expect(find.byType(AdminCoursesTab), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();
        expect(find.byType(AdminHeaderBanner), findsOneWidget);

        // التمرير للأسفل ثم فتح الجوائز والرجوع: يحفظ نفس موقع التمرير بلا عودة للأعلى
        final hubScrollFinder = find.byKey(const ValueKey('mosqueAdminHubScroll'));
        await tester.drag(hubScrollFinder, const Offset(0, -320));
        await tester.pumpAndSettle();
        final scrollableBefore =
            tester.state<ScrollableState>(find.descendant(of: hubScrollFinder, matching: find.byType(Scrollable)));
        final offsetBefore = scrollableBefore.position.pixels;
        expect(offsetBefore, greaterThan(100));

        await tester.tap(find.byKey(const ValueKey('adminSectionCard_rewards')));
        await tester.pumpAndSettle();
        expect(find.byType(AdminRewardsTab), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();

        final scrollableAfter =
            tester.state<ScrollableState>(find.descendant(of: hubScrollFinder, matching: find.byType(Scrollable)));
        expect(scrollableAfter.position.pixels, closeTo(offsetBefore, 1.0));
      },
    );
  });

  group('Wave 7: Sheikhs, Halaqat & Students Sections', () {
    testWidgets(
      'AdminSheikhsTab hides numbering/code/phone on card and shows phone + QR in bottom sheet on tap',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(
            AdminSheikhsTab(
              mosque: mosque,
              sheikhs: [sheikh],
              onBack: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('مشايخ المسجد'), findsOneWidget);
        expect(find.text('إضافة شيخ'), findsOneWidget);
        expect(find.text(sheikh.fullName), findsOneWidget);
        expect(find.text('عدد الطلاب: 2'), findsOneWidget);

        // لا ترقيم ولا كود ولا هاتف من الخارج
        expect(find.text('01'), findsNothing);
        expect(find.textContaining(sheikh.code), findsNothing);
        expect(find.textContaining('0933445566'), findsNothing);

        // النقر على الكرت يفتح نافذة التفاصيل السفلية مع الهاتف والباركود بلا طباعة
        await tester.tap(find.text(sheikh.fullName));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('تفاصيل الشيخ'), findsOneWidget);
        expect(find.text('0933445566'), findsOneWidget);
        expect(find.text(sheikh.code), findsOneWidget);
        expect(find.text('طباعة'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminHalaqatTab hides numbering, shows corner count, sheikh avatar, schedule/age, and glass add/edit sheet',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(
            AdminHalaqatTab(
              mosque: mosque,
              halaqat: [halaqa1],
              sheikhs: [sheikh],
              onBack: () {},
            ),
            dark: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('حلقات المسجد'), findsOneWidget);
        expect(find.text('إضافة حلقة'), findsOneWidget);
        expect(find.text('01'), findsNothing);
        expect(find.text(halaqa1.name), findsOneWidget);
        expect(find.text('1 طلاب'), findsOneWidget);
        expect(find.text('الشيخ: ${sheikh.fullName}'), findsOneWidget);
        expect(find.textContaining('الدوام:'), findsOneWidget);
        expect(find.text('الفئة: 8-15 سنة'), findsOneWidget);

        // فتح نافذة إضافة حلقة الزجاجية السفلية
        await tester.tap(find.byKey(const ValueKey('adminAddHalaqaButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('أيام الدوام'), findsOneWidget);
        expect(find.text('التوقيت بالنسبة للصلاة'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminStudentsTab supports collapsible search, glass filter sheet, minimal card, tap details & manual points sheet',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(
            AdminStudentsTab(
              mosque: mosque,
              students: [student1, student2],
              halaqat: [halaqa1, halaqa2],
              onBack: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('طلاب المسجد'), findsOneWidget);
        expect(find.text('إضافة طالب'), findsOneWidget);
        expect(find.text('01'), findsNothing);

        // الكرت الخارجي يظهر الاسم + الحلقة + النقاط فقط (بلا كود ولا هاتف ولا أجزاء)
        expect(find.text(student1.fullName), findsOneWidget);
        expect(find.text(halaqa1.name), findsOneWidget);
        expect(find.text('120 نقطة'), findsOneWidget);
        expect(find.textContaining(student1.code), findsNothing);
        expect(find.textContaining('0944112233'), findsNothing);
        expect(find.textContaining('/ 30 جزء'), findsNothing);

        // البحث المخفي يفتح عند النقر ويفلتر
        await tester.tap(find.byKey(const ValueKey('adminStudentsSearchToggle')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('adminStudentsSearchField')),
          'أنس',
        );
        await tester.pumpAndSettle();
        expect(find.text(student1.fullName), findsOneWidget);
        expect(find.text(student2.fullName), findsNothing);

        // تفريغ البحث وإغلاقه
        await tester.enterText(
          find.byKey(const ValueKey('adminStudentsSearchField')),
          '',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('طلاب المسجد'));
        await tester.pumpAndSettle();
        expect(find.text(student2.fullName), findsOneWidget);

        // الفرز بنافذة سفلية زجاجية
        await tester.tap(find.byKey(const ValueKey('adminStudentsFilterButton')));
        await tester.pumpAndSettle();
        expect(find.text('الفرز والترتيب'), findsOneWidget);
        await tester.tap(find.text(halaqa2.name).last);
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text(student2.fullName), findsOneWidget);
        expect(find.text(student1.fullName), findsNothing);

        // النقر على كرت الطالب يفتح التفاصيل السفلية مع الهاتف والأجزاء والباركود
        await tester.tap(find.text(student2.fullName));
        await tester.pumpAndSettle();
        expect(find.text('تفاصيل الطالب'), findsOneWidget);
        expect(find.text('0955667788'), findsOneWidget);
        expect(find.text('0 / 30 جزء'), findsOneWidget);
        expect(find.text(student2.code), findsOneWidget);
        expect(find.text('طباعة'), findsNothing);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        // زر النقاط اليدوية يفتح ManualPointsDialog بالستايل الزجاجي
        await tester.tap(find.byTooltip('وضع نقاط يدوي (إضافة / خصم)'));
        await tester.pumpAndSettle();
        expect(find.byType(ManualPointsDialog), findsOneWidget);
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Wave 8: Courses, Messages, Tracks, Initiatives, Trips & Rewards', () {
    testWidgets(
      'AdminCoursesTab shows corner participants count, removes fluff/numbering, and opens glass course sheet',
      (tester) async {
        configurePhoneViewport(tester);
        dataService.addIntensiveCourse(
          mosqueId: mosque.id,
          name: 'دورة تثبيت الحفظ',
          description: 'وصف',
          startDate: DateTime(2026, 6, 1),
          endDate: DateTime(2026, 6, 30),
          studentIds: [student1.id, student2.id],
          daysOfWeek: const [6, 1, 3],
          startTime: '16:00',
          endTime: '18:00',
          countsTowardsQuranProgress: true,
        );

        await tester.pumpWidget(
          buildApp(
            AdminCoursesTab(
              mosque: mosque,
              sheikhs: [sheikh],
              halaqat: [halaqa1, halaqa2],
              allStudents: [student1, student2],
              onBack: () {},
            ),
            dark: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('الدورات'), findsOneWidget);
        expect(find.text('إضافة دورة'), findsOneWidget);
        expect(find.text('دورة تثبيت الحفظ'), findsOneWidget);
        expect(find.text('2 مشارك'), findsOneWidget);
        expect(find.text('01'), findsNothing);
        expect(find.textContaining('معسكرات ومراجعات مكثفة'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('adminAddCourseButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('اسم الدورة *'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminMessagesTab renders calm cards and redesigned inner chat with sending message',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(
            AdminMessagesTab(
              mosque: mosque,
              isDark: true,
              onBack: () {},
            ),
            dark: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('رسائل الطلاب'), findsOneWidget);
        expect(find.textContaining('انقر لبدء محادثة رسمية'), findsNothing);
        expect(find.text(student1.fullName), findsOneWidget);

        // فتح المحادثة الداخلية وإرسال رسالة
        await tester.tap(find.text(student1.fullName));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('adminChatBackButton')), findsOneWidget);
        expect(find.byKey(const ValueKey('adminChatInputField')), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('adminChatInputField')),
          'أهلاً بكم في الحلقة',
        );
        await tester.tap(find.byKey(const ValueKey('adminChatSendButton')));
        await tester.pumpAndSettle();

        expect(find.text('أهلاً بكم في الحلقة'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminTracksTab fixes category display for fiqh/adhkar/custom, uses إضافة جديدة, and removes numbering',
      (tester) async {
        configurePhoneViewport(tester);
        dataService.addRecitationTrack(
          mosqueId: mosque.id,
          name: 'الأصول الثلاثة',
          category: 'fiqh',
          unitLabel: 'درس',
          totalUnits: 20,
          pointsPerUnit: 5,
        );
        dataService.addRecitationTrack(
          mosqueId: mosque.id,
          name: 'حصن المسلم',
          category: 'adhkar',
          unitLabel: 'ذكر',
          totalUnits: 50,
          pointsPerUnit: 2,
        );

        await tester.pumpWidget(
          buildApp(
            AdminTracksTab(mosque: mosque, onBack: () {}),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('المتون والمناهج'), findsOneWidget);
        expect(find.text('إضافة جديدة'), findsOneWidget);
        expect(find.text('01'), findsNothing);
        expect(find.textContaining('تتيح للمشايخ تسميع متون'), findsNothing);

        // التصنيفات الحقيقية تظهر بشكل صحيح بدلاً من حصرها في متن علمي
        expect(find.text('الأصول الثلاثة'), findsOneWidget);
        expect(find.text('فقه وعقيدة'), findsOneWidget);
        expect(find.text('حصن المسلم'), findsOneWidget);
        expect(find.text('أذكار وآداب'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('adminAddTrackButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminInitiativesTab, AdminTripsTab, and AdminRewardsTab render cleanly with glass sheets and zero overflows on 360px 115%',
      (tester) async {
        configurePhoneViewport(tester);
        dataService.addInitiative(mosqueId: mosque.id, name: 'مبادرة صلاة الفجر');
        dataService.addTrip(
          mosqueId: mosque.id,
          title: 'رحلة الربيع',
          destination: 'الغوطة',
          tripDate: DateTime.now().add(const Duration(days: 5)),
          meetingTime: '8:00 صباحاً',
          deadlineDate: DateTime.now().add(const Duration(days: 4)),
          requiredItems: 'مطرة ماء',
        );
        dataService.addReward(
          mosqueId: mosque.id,
          title: 'مصحف فاخر',
          description: 'طباعة ملونة',
          pointsCost: 150,
        );

        // 1. المبادرات
        await tester.pumpWidget(
          buildApp(
            AdminInitiativesTab(
              mosque: mosque,
              sheikhs: [sheikh],
              halaqat: [halaqa1, halaqa2],
              allStudents: [student1, student2],
              onBack: () {},
            ),
            dark: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('المبادرات'), findsOneWidget);
        expect(find.text('إضافة مبادرة'), findsOneWidget);
        expect(find.text('مبادرة صلاة الفجر'), findsOneWidget);
        expect(find.text('01'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('adminAddInitiativeButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('إلغاء'));
        await tester.pumpAndSettle();

        // 2. الرحلات
        await tester.pumpWidget(
          buildApp(
            AdminTripsTab(
              mosque: mosque,
              halaqat: [halaqa1, halaqa2],
              students: [student1, student2],
              sheikhs: [sheikh],
              onBack: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('الرحلات'), findsOneWidget);
        expect(find.text('إضافة رحلة'), findsOneWidget);
        expect(find.text('رحلة الربيع'), findsOneWidget);
        expect(find.text('01'), findsNothing);
        expect(find.textContaining('🚌'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('adminAddTripButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('إلغاء'));
        await tester.pumpAndSettle();

        // 3. الجوائز
        await tester.pumpWidget(
          buildApp(
            AdminRewardsTab(mosque: mosque, onBack: () {}),
            dark: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('الجوائز'), findsOneWidget);
        expect(find.text('إضافة جائزة'), findsOneWidget);
        expect(find.text('مصحف فاخر'), findsOneWidget);
        expect(find.text('150 نقطة'), findsOneWidget);
        expect(find.text(mosque.effectiveCashierCode), findsOneWidget);
        expect(find.text('01'), findsNothing);
        expect(find.textContaining('🎁'), findsNothing);
        expect(find.textContaining('🪙'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('adminRewardsCashierQrButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('طباعة'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Wave 9: Public Events, Comprehensive Overview & Design Studio', () {
    testWidgets(
      'AdminEventsTab uses إعلان مجلس عام, lesson-like card order, and مفعّل / غير مفعّل toggle without overflows',
      (tester) async {
        configurePhoneViewport(tester);
        dataService.addCommunityEvent(
          mosqueId: mosque.id,
          sheikhId: sheikh.id,
          organizerType: 'sheikh',
          organizerName: sheikh.fullName,
          title: 'شرح كتاب التوحيد',
          description: '',
          eventType: 'lesson',
          timingType: 'custom_time',
          targetAudience: 'general',
          eventDateTime: DateTime.now().add(const Duration(hours: 6)),
          isRecurring: true,
          recurringDays: 'السبت, الإثنين',
        );

        await tester.pumpWidget(
          buildApp(
            AdminEventsTab(mosque: mosque, onBack: () {}),
            dark: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('الفعاليات العامة'), findsOneWidget);
        expect(find.text('إعلان مجلس عام'), findsOneWidget);
        expect(find.text('شرح كتاب التوحيد'), findsOneWidget);
        expect(find.text('01'), findsNothing);
        expect(find.text('مفعّل'), findsOneWidget);

        // تبديل السويتش يحوّل التسمية إلى «غير مفعّل»
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();
        expect(find.text('غير مفعّل'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminOverviewTab removes donation banner, places date beside search/filter, uses mobile cards on 360px, and filters via glass sheet',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(
            AdminOverviewTab(mosque: mosque, onBack: () {}),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('جدول المتابعة الشاملة'), findsOneWidget);
        expect(find.textContaining('شام كاش'), findsNothing);
        expect(find.byKey(const ValueKey('adminOverviewSearchToggle')), findsOneWidget);
        expect(find.byKey(const ValueKey('adminOverviewFilterButton')), findsOneWidget);
        expect(find.byKey(const ValueKey('adminOverviewDateButton')), findsOneWidget);
        // على شاشة 360px يعرض بطاقات منظّمة بلا DataTable عريض
        expect(find.byType(DataTable), findsNothing);
        expect(find.text(student1.fullName), findsOneWidget);
        expect(find.text(student2.fullName), findsOneWidget);

        // فتح الفرز الزجاجي والتصفية حسب الحلقة الثانية
        await tester.tap(find.byKey(const ValueKey('adminOverviewFilterButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        await tester.tap(find.text(halaqa2.name).last);
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        expect(find.text(student2.fullName), findsOneWidget);
        expect(find.text(student1.fullName), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminDesignStudioTab removes fluff banner & heavy control cards, switches modes cleanly on 360px 115%',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(
            AdminDesignStudioTab(mosque: mosque, onBack: () {}),
            dark: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('تصميم البطاقات'), findsOneWidget);
        expect(find.textContaining('مركز التصاميم والطباعة المعتمدة'), findsNothing);
        expect(find.textContaining('منظومة متكاملة لإنتاج'), findsNothing);
        expect(find.text('بطاقات الهوية'), findsOneWidget);
        expect(find.text('لوحات الشرف'), findsOneWidget);
        expect(find.text('مشاركة البطاقة'), findsOneWidget);

        // التبديل إلى لوحات الشرف بلا فيض
        await tester.tap(find.text('لوحات الشرف'));
        await tester.pumpAndSettle();
        expect(find.text('مشاركة البوستر'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Wave 10: Admin Polish & Glass Sheets Verification', () {
    testWidgets(
      'AdminEventsTab opens glass add/edit sheets and aligns منشور للجمهور flush to the trailing corner',
      (tester) async {
        configurePhoneViewport(tester);
        dataService.addCommunityEvent(
          mosqueId: mosque.id,
          sheikhId: sheikh.id,
          organizerType: 'sheikh',
          organizerName: sheikh.fullName,
          title: 'درس الفقه الشافعي',
          description: '',
          eventType: 'lesson',
          timingType: 'custom_time',
          targetAudience: 'general',
          eventDateTime: DateTime.now().add(const Duration(hours: 6)),
          isRecurring: true,
          recurringDays: 'السبت',
        );

        await tester.pumpWidget(
          buildApp(AdminEventsTab(mosque: mosque, onBack: () {}), dark: true),
        );
        await tester.pumpAndSettle();

        // شارة «منشور للجمهور» ملاصقة للزاوية الطرفية (في RTL الطرف الأيسر للكرت)
        final cardRect = tester.getRect(find.byType(AdminCalmCard).first);
        final statusRect = tester.getRect(find.text('منشور للجمهور'));
        expect((statusRect.left - cardRect.left).abs(), lessThan(26));

        // فتح نافذة الإضافة بالستايل الزجاجي الجديد
        await tester.tap(find.text('إعلان مجلس عام'));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('إعلان درس أو مجلس (إدارة المسجد)'), findsOneWidget);
        await tester.tap(find.text('إلغاء'));
        await tester.pumpAndSettle();

        // فتح نافذة التعديل بالستايل الزجاجي الجديد
        await tester.tap(find.byTooltip('تعديل').first);
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text('تعديل الدرس'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminOverviewTab mobile card puts Halaqa and Sheikh on two separate lines so neither is clipped',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(AdminOverviewTab(mosque: mosque, onBack: () {})),
        );
        await tester.pumpAndSettle();

        final halaqaRect = tester.getRect(
          find.byKey(ValueKey('overviewCardHalaqa-${student1.id}')),
        );
        final sheikhRect = tester.getRect(
          find.byKey(ValueKey('overviewCardSheikh-${student1.id}')),
        );
        expect(halaqaRect.bottom, lessThanOrEqualTo(sheikhRect.top));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdminDesignStudioTab switches use white active thumb and keep preview stage height fixed on toggle',
      (tester) async {
        configurePhoneViewport(tester);
        await tester.pumpWidget(
          buildApp(AdminDesignStudioTab(mosque: mosque, onBack: () {}), dark: true),
        );
        await tester.pumpAndSettle();

        final beforeStageHeight =
            tester.getSize(find.byKey(const ValueKey('badgePreviewStage'))).height;

        // فتح «العناصر الظاهرة» وتبديل عدة عناصر
        await tester.ensureVisible(find.text('العناصر الظاهرة'));
        await tester.tap(find.text('العناصر الظاهرة'));
        await tester.pumpAndSettle();

        final switchTile = tester.widget<SwitchListTile>(
          find.byType(SwitchListTile).first,
        );
        expect(switchTile.activeThumbColor, Colors.white);

        await tester.ensureVisible(find.text('رمز QR'));
        await tester.tap(find.text('رمز QR'));
        await tester.pumpAndSettle();

        final afterStageHeight =
            tester.getSize(find.byKey(const ValueKey('badgePreviewStage'))).height;
        expect(afterStageHeight, equals(beforeStageHeight));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
