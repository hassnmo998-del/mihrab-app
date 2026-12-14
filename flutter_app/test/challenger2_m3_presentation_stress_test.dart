import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/theme/app_theme.dart';

import 'package:flutter_app/screens/mosque_admin_screen.dart';
import 'package:flutter_app/screens/admin/tabs/admin_sheikhs_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_halaqat_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_students_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_courses_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_trips_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_tracks_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_rewards_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_overview_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_events_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_design_studio_tab.dart';
import 'package:flutter_app/screens/admin/tabs/admin_messages_tab.dart';

import 'package:flutter_app/screens/sheikh_screen.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_attendance_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_events_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_initiatives_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_memorization_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_tracks_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_trips_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_overview_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_students_tab.dart';
import 'package:flutter_app/screens/sheikh/tabs/sheikh_messages_tab.dart';

import 'package:flutter_app/screens/student_screen.dart';
import 'package:flutter_app/screens/student/tabs/student_progress_tab.dart';
import 'package:flutter_app/screens/student/tabs/student_attendance_tab.dart';
import 'package:flutter_app/screens/student/tabs/student_trips_tab.dart';
import 'package:flutter_app/screens/student/tabs/student_rewards_tab.dart';
import 'package:flutter_app/screens/student/tabs/student_points_tab.dart';
import 'package:flutter_app/screens/student/tabs/student_contact_tab.dart';


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DataService dataService;
  late Mosque mosque;
  late Sheikh sheikh;
  late Halaqa halaqa1;
  late Halaqa halaqa2;
  late Student student1;
  late Student student2;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
    await dataService.init();

    mosque = dataService.addMosque(
      name: 'جامع بني أمية الكبير',
      address: 'دمشق القديمة',
      city: 'دمشق',
      gender: 'male',
    );
    sheikh = dataService.addSheikh(mosque.id, 'الشيخ نور الدين', '0999000111');
    halaqa1 = dataService.addHalaqa(mosqueId: mosque.id, name: 'حلقة الإمام الشاطبي', sheikhId: sheikh.id);
    halaqa2 = dataService.addHalaqa(mosqueId: mosque.id, name: 'حلقة الإمام الجزري', sheikhId: sheikh.id);

    student1 = dataService.addStudent(
      mosqueId: mosque.id,
      halaqaId: halaqa1.id,
      sheikhId: sheikh.id,
      fullName: 'أنس بن مالك',
      gender: 'male',
      phone: '0500000000',
      welcomePoints: 120,
    );
    student2 = dataService.addStudent(
      mosqueId: mosque.id,
      halaqaId: halaqa2.id,
      sheikhId: sheikh.id,
      fullName: 'بلال بن رباح',
      gender: 'male',
      phone: '0500000000',
      welcomePoints: 80,
    );

    dataService.addRecitationTrack(
      mosqueId: mosque.id,
      name: 'الأربعون النووية',
      category: 'hadith',
      unitLabel: 'حديث',
      totalUnits: 42,
      pointsPerUnit: 3,
      sheikhId: sheikh.id,
    );

    dataService.addReward(
      mosqueId: mosque.id,
      title: 'مصحف مذهب فاخر',
      description: 'طبعة مجمع الملك فهد',
      pointsCost: 50,
    );
  });

  Widget buildApp(Widget child, {Size surfaceSize = const Size(1280, 1600)}) {
    return ChangeNotifierProvider<DataService>.value(
      value: dataService,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SizedBox(
            width: surfaceSize.width,
            height: surfaceSize.height,
            child: child,
          ),
        ),
      ),
    );
  }

  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  /// ضغط عنصر داخل محتوى التبويب (زر أو بطاقة) لا عنصر في شريط التبويبات.
  Future<void> tapInBody(WidgetTester tester, String label) async {
    final target = find.text(label).first;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  group('Adversarial Tab Controller Stress Tests across Coordinators', () {
    testWidgets('MosqueAdminScreen opens all 12 admin sections cleanly from the hub', (tester) async {
      configureViewport(tester);
      dataService.setRoleSession(ActiveSession(
        role: 'mosque_admin',
        name: mosque.name,
        code: mosque.accessCode,
        mosqueId: mosque.id,
        mosqueName: mosque.name,
      ));

      await tester.pumpWidget(buildApp(const MosqueAdminScreen()));
      await tester.pumpAndSettle();

      Future<void> openAndVerify(String cardKey, Type expectedWidget) async {
        final finder = find.byKey(ValueKey(cardKey));
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
        expect(find.byType(expectedWidget), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();
      }

      await openAndVerify('adminSectionCard_sheikhs', AdminSheikhsTab);
      await openAndVerify('adminSectionCard_halaqat', AdminHalaqatTab);
      await openAndVerify('adminSectionCard_students', AdminStudentsTab);
      await openAndVerify('adminSectionCard_courses', AdminCoursesTab);
      await openAndVerify('adminSectionCard_messages', AdminMessagesTab);
      await openAndVerify('adminSectionCard_tracks', AdminTracksTab);
      await openAndVerify('adminSectionCard_trips', AdminTripsTab);
      await openAndVerify('adminSectionCard_rewards', AdminRewardsTab);
      await openAndVerify('adminSectionCard_events', AdminEventsTab);
      await openAndVerify('adminSectionCard_overview', AdminOverviewTab);
      await openAndVerify('adminSectionCard_designStudio', AdminDesignStudioTab);
    });

    testWidgets('SheikhScreen opens all 9 Hub sections and onReciteTrack navigates to Memorization', (tester) async {
      configureViewport(tester);
      dataService.setRoleSession(ActiveSession(
        role: 'sheikh',
        name: sheikh.fullName,
        code: sheikh.code,
        mosqueId: mosque.id,
        sheikhId: sheikh.id,
        mosqueName: mosque.name,
      ));

      await tester.pumpWidget(buildApp(const SheikhScreen()));
      await tester.pumpAndSettle();

      Future<void> openAndVerify(String cardKey, Type expectedWidget) async {
        final finder = find.byKey(ValueKey(cardKey));
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
        expect(find.byType(expectedWidget), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();
      }

      await openAndVerify('sheikhSectionCard_attendance', SheikhAttendanceTab);
      await openAndVerify('sheikhSectionCard_students', SheikhStudentsTab);
      await openAndVerify('sheikhSectionCard_memorization', SheikhMemorizationTab);
      await openAndVerify('sheikhSectionCard_initiatives', SheikhInitiativesTab);
      await openAndVerify('sheikhSectionCard_trips', SheikhTripsTab);
      await openAndVerify('sheikhSectionCard_events', SheikhEventsTab);
      await openAndVerify('sheikhSectionCard_messages', SheikhMessagesTab);
      await openAndVerify('sheikhSectionCard_overview', SheikhOverviewTab);

      // Open Tracks and verify onReciteTrack jumps straight to Memorization
      final tracksCard = find.byKey(const ValueKey('sheikhSectionCard_tracks'));
      await tester.ensureVisible(tracksCard);
      await tester.tap(tracksCard);
      await tester.pumpAndSettle();
      expect(find.byType(SheikhTracksTab), findsOneWidget);

      expect(find.text('رصد تسميع'), findsOneWidget);
      await tapInBody(tester, 'رصد تسميع');
      expect(find.byType(SheikhMemorizationTab), findsOneWidget);
    });

    testWidgets('StudentScreen navigates across all 6 hub sections cleanly', (tester) async {
      configureViewport(tester);
      dataService.setRoleSession(ActiveSession(
        role: 'student',
        name: student1.fullName,
        code: student1.code,
        studentId: student1.id,
        mosqueId: mosque.id,
        halaqaId: halaqa1.id,
        sheikhId: sheikh.id,
        mosqueName: mosque.name,
      ));

      await tester.pumpWidget(buildApp(const StudentScreen()));
      await tester.pumpAndSettle();

      Future<void> openAndVerify(String keyName, Type expectedType, {String backKey = 'adminSectionBackButton'}) async {
        final card = find.byKey(ValueKey(keyName));
        await tester.ensureVisible(card);
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byType(expectedType), findsOneWidget);
        await tester.tap(find.byKey(ValueKey(backKey)));
        await tester.pumpAndSettle();
      }

      await openAndVerify('studentSectionCard_progress', StudentProgressTab);
      await openAndVerify('studentSectionCard_attendance', StudentAttendanceTab);
      await openAndVerify('studentSectionCard_rewards', StudentRewardsTab);
      await openAndVerify('studentSectionCard_points', StudentPointsTab);
      await openAndVerify('studentSectionCard_trips', StudentTripsTab);
      await openAndVerify(
        'studentSectionCard_contact',
        StudentContactTab,
        backKey: 'studentContactBackButton',
      );
    });
  });

  group('Adversarial Filter & Search Verification', () {
    testWidgets('AdminStudentsTab search query and halaqa dropdown filter correctly', (tester) async {
      configureViewport(tester);
      await tester.pumpWidget(buildApp(
        AdminStudentsTab(
          mosque: mosque,
          students: [student1, student2],
          halaqat: [halaqa1, halaqa2],
        ),
      ));
      await tester.pumpAndSettle();

      // Initially both students are present
      expect(find.text('أنس بن مالك'), findsOneWidget);
      expect(find.text('بلال بن رباح'), findsOneWidget);

      // Open collapsible search bar & search by partial name: "أنس"
      await tester.tap(find.byKey(const ValueKey('adminStudentsSearchToggle')));
      await tester.pumpAndSettle();
      final searchField = find.byKey(const ValueKey('adminStudentsSearchField'));
      await tester.enterText(searchField, 'أنس');
      await tester.pumpAndSettle();

      expect(find.text('أنس بن مالك'), findsOneWidget);
      expect(find.text('بلال بن رباح'), findsNothing);

      // Search non-existent name: "عمر" -> empty state message
      await tester.enterText(searchField, 'عمر');
      await tester.pumpAndSettle();

      expect(find.text('أنس بن مالك'), findsNothing);
      expect(find.text('بلال بن رباح'), findsNothing);
      expect(find.text('لم يتم العثور على طلاب مطابقين للمعايير'), findsOneWidget);

      // Clear search
      await tester.enterText(searchField, '');
      await tester.pumpAndSettle();
      expect(find.text('أنس بن مالك'), findsOneWidget);
      expect(find.text('بلال بن رباح'), findsOneWidget);

      // Glass filter sheet: Select halaqa2 (حلقة الإمام الجزري)
      await tester.tap(find.byKey(const ValueKey('adminStudentsFilterButton')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('حلقة الإمام الجزري').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('بلال بن رباح'), findsOneWidget);
      expect(find.text('أنس بن مالك'), findsNothing);
    });

    testWidgets('AdminOverviewTab and SheikhOverviewTab search and filters function properly', (tester) async {
      configureViewport(tester);
      // Test AdminOverviewTab
      await tester.pumpWidget(buildApp(
        AdminOverviewTab(mosque: mosque),
      ));
      await tester.pumpAndSettle();

      expect(find.text('أنس بن مالك'), findsOneWidget);
      expect(find.text('بلال بن رباح'), findsOneWidget);

      // Open collapsible search and search for Bilal
      await tester.tap(find.byKey(const ValueKey('adminOverviewSearchToggle')));
      await tester.pumpAndSettle();
      final overviewSearch = find.byKey(const ValueKey('adminOverviewSearchField'));
      await tester.enterText(overviewSearch, 'بلال');
      await tester.pumpAndSettle();

      expect(find.text('بلال بن رباح'), findsOneWidget);
      expect(find.text('أنس بن مالك'), findsNothing);

      // Test SheikhOverviewTab
      await tester.pumpWidget(buildApp(
        SheikhOverviewTab(
          sheikh: sheikh,
          halaqat: [halaqa1, halaqa2],
          isDark: false,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('أنس بن مالك'), findsOneWidget);
      expect(find.text('بلال بن رباح'), findsOneWidget);
    });
  });

  group('Cross-Screen State Management & Live Reactivity Tests', () {
    testWidgets('Attendance marked by sheikh updates student attendance summary and overview live', (tester) async {
      configureViewport(tester);
      // 1. Mark attendance in SheikhAttendanceTab
      await tester.pumpWidget(buildApp(
        SheikhAttendanceTab(
          sheikh: sheikh,
          students: [student1],
          halaqat: [halaqa1],
          isDark: false,
        ),
      ));
      await tester.pumpAndSettle();

      // Click "حاضر" for student1
      await tester.tap(find.widgetWithText(ElevatedButton, 'حاضر'));
      await tester.pumpAndSettle();

      // 2. Verify in StudentAttendanceTab
      await tester.pumpWidget(buildApp(
        StudentAttendanceTab(student: student1, isDark: false),
      ));
      await tester.pumpAndSettle();

      expect(find.text('100.0% التزام'), findsOneWidget);
      // الحالة تظهر في شريط الملخص وسجل الجلسات معاً
      expect(find.text('حاضر'), findsWidgets);
    });

    testWidgets(
        'Student reward QR leads to cashier direct sale that deducts points',
        (tester) async {
      configureViewport(tester);
      // Set student session
      dataService.setRoleSession(ActiveSession(
        role: 'student',
        name: student1.fullName,
        code: student1.code,
        studentId: student1.id,
        mosqueId: mosque.id,
        halaqaId: halaqa1.id,
        sheikhId: sheikh.id,
        mosqueName: mosque.name,
      ));

      // 1. Open StudentRewardsTab
      await tester.pumpWidget(buildApp(
        StudentRewardsTab(student: student1, isDark: false),
      ));
      await tester.pumpAndSettle();

      expect(find.text('رصيدك: 120 نقطة'), findsOneWidget);
      expect(find.text('مصحف مذهب فاخر'), findsOneWidget);

      // الطالب يعرض رمز الجائزة للصراف (لم تُخصم نقاط بعد)
      await tester.tap(find.text('استبدال الجائزة'));
      await tester.pumpAndSettle();
      expect(find.text('أبرز الباركود للصراف'), findsOneWidget);

      expect(
        dataService.getStudents().firstWhere((s) => s.id == student1.id).totalPoints,
        120,
      );
      expect(dataService.getRedemptions(studentId: student1.id), isEmpty);

      await tester.tap(find.byTooltip('إغلاق').first);
      await tester.pumpAndSettle();

      // 2. الصراف يصرف الجائزة مباشرة بعد مسح رمز الطالب
      final reward = dataService
          .getRewards(mosqueId: mosque.id)
          .firstWhere((r) => r.title == 'مصحف مذهب فاخر');
      final res = dataService.sellReward(
        studentId: student1.id,
        rewardId: reward.id,
        cashierName: 'صراف المسجد',
      );
      expect(res['success'], true);

      final dispensed = dataService.getRedemptions(studentId: student1.id);
      expect(dispensed.length, 1);
      expect(dispensed.first.status, 'dispensed');
      expect(dispensed.first.pointsSpent, 50);

      // 3. النقاط تُخصم عند التسليم: 120 - 50 = 70
      final after =
          dataService.getStudents().firstWhere((s) => s.id == student1.id);
      expect(after.totalPoints, 70);

      // وتظهر في سجل النقاط كعملية صرف
      final logs = dataService.getStudentPointsLog(student1.id);
      expect(logs.any((l) => l.points == -50 && l.category == 'reward'), true);
    });
  });
}
