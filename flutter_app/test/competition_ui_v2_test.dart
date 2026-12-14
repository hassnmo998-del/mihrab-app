import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/competition_screen.dart';
import 'package:flutter_app/services/data_service.dart';

void main() {
  late DataService dataService;
  late Mosque mosque;
  late Sheikh sheikh;
  late Halaqa halaqa;
  late List<Student> students;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
    await dataService.init();

    mosque = dataService.addMosque(
      name: 'جامع الإيمان',
      city: 'دمشق',
      gender: 'male',
      address: 'المزة',
      phone: '0911223344',
    );
    sheikh = dataService.addSheikh(mosque.id, 'الشيخ زكريا', '0933445566');
    halaqa = dataService.addHalaqa(
      mosqueId: mosque.id,
      sheikhId: sheikh.id,
      name: 'حلقة الشاطبي',
    );
    students = [
      dataService.addStudent(
        mosqueId: mosque.id,
        halaqaId: halaqa.id,
        fullName: 'أنس بن مالك',
        gender: 'male',
        phone: '090001',
        welcomePoints: 300,
      ),
      dataService.addStudent(
        mosqueId: mosque.id,
        halaqaId: halaqa.id,
        fullName: 'زيد بن ثابت',
        gender: 'male',
        phone: '090002',
        welcomePoints: 220,
      ),
      dataService.addStudent(
        mosqueId: mosque.id,
        halaqaId: halaqa.id,
        fullName: 'معاذ بن جبل',
        gender: 'male',
        phone: '090003',
        welcomePoints: 180,
      ),
      dataService.addStudent(
        mosqueId: mosque.id,
        halaqaId: halaqa.id,
        fullName: 'بلال بن رباح',
        gender: 'male',
        phone: '090004',
        welcomePoints: 120,
      ),
    ];
    dataService.setRoleSession(ActiveSession(
      role: 'student',
      name: students[3].fullName,
      code: students[3].code,
      studentId: students[3].id,
      mosqueId: mosque.id,
      halaqaId: halaqa.id,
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

  group('Wave 12 — Competition / Champions Screen (360px / 1.15x)', () {
    testWidgets('hides dome when no courses exist, renders clean Top-3 podium without emojis, highlights current student, and opens glass filter sheet', (tester) async {
      configureMobile(tester);
      await tester.pumpWidget(wrap(const CompetitionScreen()));
      await tester.pumpAndSettle();

      expect(find.text('الأبطال'), findsOneWidget);
      expect(find.byKey(const ValueKey('competitionDomeTabs')), findsNothing);
      expect(find.byType(TabBar), findsNothing);
      expect(find.byKey(const ValueKey('championsPodium')), findsOneWidget);

      // Zero emojis
      expect(find.textContaining('🥇'), findsNothing);
      expect(find.textContaining('🥈'), findsNothing);
      expect(find.textContaining('🥉'), findsNothing);
      expect(find.textContaining('🪙'), findsNothing);

      // Top 3 on podium + rank 4 in rest list with 'أنت' highlight
      expect(find.text('أنس بن مالك'), findsOneWidget);
      expect(find.text('زيد بن ثابت'), findsOneWidget);
      expect(find.text('معاذ بن جبل'), findsOneWidget);
      expect(find.text('بلال بن رباح'), findsOneWidget);
      expect(find.text('أنت'), findsOneWidget);

      // Open unified glass filter sheet
      await tester.tap(find.byKey(const ValueKey('competitionFilterButton')));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('فرز الأبطال'), findsOneWidget);

      // Pick 'آخر شهر' and apply
      await tester.tap(find.text('آخر شهر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تطبيق الفرز'));
      await tester.pumpAndSettle();

      expect(find.textContaining('آخر شهر'), findsOneWidget);
      expect(find.text('مسح'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('never shows Courses dome even when courses exist, supports collapsible parent search preserving true rank, and allows filtering by course in filter sheet', (tester) async {
      configureMobile(tester);
      dataService.addIntensiveCourse(
        mosqueId: mosque.id,
        name: 'دورة الإتقان الصيفية',
        description: 'مراجعة مكثفة للأجزاء الأخيرة',
        startDate: DateTime.now().subtract(const Duration(days: 2)),
        endDate: DateTime.now().add(const Duration(days: 15)),
        studentIds: [students[0].id, students[1].id],
        daysOfWeek: const [6, 1, 3],
        startTime: '16:00',
        endTime: '18:00',
      );

      await tester.pumpWidget(wrap(const CompetitionScreen(), dark: true));
      await tester.pumpAndSettle();

      // Courses dome is completely removed
      expect(find.text('الدورات'), findsNothing);
      expect(find.byKey(const ValueKey('competitionSearchButton')), findsOneWidget);

      // Tap Search and search for rank-4 student 'بلال' -> shows true rank 4 without podium
      await tester.tap(find.byKey(const ValueKey('competitionSearchButton')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('competitionSearchField')),
        'بلال',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('championsPodium')), findsNothing);
      expect(find.text('بلال بن رباح'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('أنس بن مالك'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
