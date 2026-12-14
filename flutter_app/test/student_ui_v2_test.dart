import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/student_screen.dart';
import 'package:flutter_app/services/data_service.dart';

void main() {
  late DataService dataService;
  late Mosque mosque;
  late Sheikh sheikh;
  late Halaqa halaqa;
  late Student student1;
  late Student student2;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dataService = DataService();
    await dataService.init();
    final ds = dataService.localDataSource;

    mosque = Mosque(
      id: 'm-stu-v2',
      name: 'جامع الفرقان',
      city: 'دمشق',
      gender: 'male',
      accessCode: 'MSQ-STUV2',
    );
    sheikh = Sheikh(
      id: 'sh-stu-v2',
      mosqueId: mosque.id,
      fullName: 'أحمد العلي',
      code: 'SHK-STUV2',
    );
    halaqa = Halaqa(
      id: 'hlq-stu-v2',
      mosqueId: mosque.id,
      name: 'حلقة الإتقان',
      sheikhId: sheikh.id,
    );
    student1 = Student(
      id: 'std-v2-1',
      mosqueId: mosque.id,
      halaqaId: halaqa.id,
      sheikhId: sheikh.id,
      fullName: 'عبد الله الحسن',
      gender: 'male',
      phone: '099111222',
      totalPoints: 140,
      code: 'STD-V201',
    );
    student2 = Student(
      id: 'std-v2-2',
      mosqueId: mosque.id,
      halaqaId: halaqa.id,
      sheikhId: sheikh.id,
      fullName: 'يوسف الحسن',
      gender: 'male',
      phone: '099111223',
      totalPoints: 95,
      code: 'STD-V202',
    );

    ds.mosques.removeWhere((m) => m.id == mosque.id);
    ds.sheikhs.removeWhere((s) => s.id == sheikh.id);
    ds.halaqat.removeWhere((h) => h.id == halaqa.id);
    ds.students.removeWhere((s) => s.id == student1.id || s.id == student2.id);

    ds.mosques.add(mosque);
    ds.sheikhs.add(sheikh);
    ds.halaqat.add(halaqa);
    ds.students.addAll([student1, student2]);

    dataService.addInitiative(
      mosqueId: mosque.id,
      name: 'مبادرة الفجر المبارك',
      halaqaIds: [halaqa.id],
    );
    dataService.addReward(
      mosqueId: mosque.id,
      title: 'مصحف تجويد ملون',
      pointsCost: 80,
      description: 'طبعة فاخرة بحجم متوسط',
    );
    dataService.addTrip(
      mosqueId: mosque.id,
      title: 'رحلة ربيع الشام',
      destination: 'غوطة دمشق',
      tripDate: DateTime.now().add(const Duration(days: 5)),
      deadlineDate: DateTime.now().add(const Duration(days: 2)),
      meetingTime: '8:00 ص',
      requiredItems: 'زجاجة ماء وقبعة',
      targetHalaqaIds: [halaqa.id],
      targetStudentIds: [student1.id, student2.id],
    );
    dataService.recordAttendance(
      studentId: student1.id,
      halaqaId: halaqa.id,
      status: 'present',
      sessionDate: '2026-12-11',
    );
    ds.pointsLogs.add(
      PointsLog(
        id: 'pl-stuv2-1',
        studentId: student1.id,
        points: 30,
        reason: 'تسميع سورة النبأ',
        category: 'memorization',
        createdAt: DateTime.now(),
      ),
    );
    ds.pointsLogs.add(
      PointsLog(
        id: 'pl-stuv2-1b',
        studentId: student1.id,
        points: 110,
        reason: 'نقاط تفوق وحفظ سابق',
        category: 'bonus',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    );
    ds.pointsLogs.add(
      PointsLog(
        id: 'pl-stuv2-2',
        studentId: student1.id,
        points: -20,
        reason: 'استبدال جائزة',
        category: 'reward',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    );
  });

  Widget buildApp(Widget child, {bool dark = true}) {
    return ChangeNotifierProvider<DataService>.value(
      value: dataService,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, w) => Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.15),
            ),
            child: w!,
          ),
        ),
        home: child,
      ),
    );
  }

  void activateMultiChildren() {
    for (final s in List<ActiveSession>.from(dataService.getStudentSessions())) {
      dataService.removeStudentSession(s.studentId ?? s.code);
    }
    dataService.addStudentSession(ActiveSession(
      role: 'student',
      name: student1.fullName,
      code: student1.code,
      studentId: student1.id,
      mosqueId: mosque.id,
      halaqaId: halaqa.id,
      sheikhId: sheikh.id,
      mosqueName: mosque.name,
    ));
    dataService.addStudentSession(ActiveSession(
      role: 'student',
      name: student2.fullName,
      code: student2.code,
      studentId: student2.id,
      mosqueId: mosque.id,
      halaqaId: halaqa.id,
      sheikhId: sheikh.id,
      mosqueName: mosque.name,
    ));
    dataService.setActiveStudent(student1.id);
  }

  group('StudentScreen Mihrab v2 UI (360x740 @ 1.15x)', () {
    testWidgets(
      'Hub renders multi-child switcher, 3-metric header, QR sheet, and 6 clean cards in Dark mode',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 740));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        activateMultiChildren();
        await tester.pumpWidget(buildApp(const StudentScreen(), dark: true));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TabBar), findsNothing);
        expect(find.text(student1.fullName), findsWidgets);
        expect(find.text(student2.fullName), findsOneWidget);
        expect(find.text('إضافة ابن'), findsOneWidget);
        expect(find.text('النقاط'), findsOneWidget);
        expect(find.text('الترتيب'), findsOneWidget);
        expect(find.text('#1'), findsOneWidget);

        // 6 hub cards visible (no redundant rankings card)
        expect(find.text('الحفظ والمناهج'), findsOneWidget);
        expect(find.text('الحضور والالتزام'), findsOneWidget);
        expect(find.text('الجوائز'), findsOneWidget);
        expect(find.text('سجل النقاط'), findsOneWidget);
        expect(find.text('الرحلات والأنشطة'), findsOneWidget);
        expect(find.text('التواصل'), findsOneWidget);
        expect(find.text('ترتيب الطالب'), findsNothing);

        // Open QR glass sheet (no print button)
        await tester.tap(find.byKey(const ValueKey('studentQrButton')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        expect(find.text(student1.code), findsOneWidget);
        expect(find.textContaining('طباعة'), findsNothing);
        await tester.tap(find.byTooltip('إغلاق').first);
        await tester.pumpAndSettle();

        // Switch active child via multi-profile pill
        final secondChildPill = find.byKey(ValueKey('studentProfilePill_${student2.id}'));
        await tester.ensureVisible(secondChildPill);
        await tester.tap(secondChildPill);
        await tester.pumpAndSettle();
        expect(find.text('95'), findsOneWidget);
      },
    );

    testWidgets(
      'All 6 inner sections, 30-Juz grid modal, attendance picker, rewards QR, and contact chat work cleanly on 360px Light mode',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 740));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        activateMultiChildren();
        await tester.pumpWidget(buildApp(const StudentScreen(), dark: false));
        await tester.pumpAndSettle();

        // 1. Progress + 30-Juz Grid + Glass Juz Sheet
        await tester.tap(find.byKey(const ValueKey('studentSectionCard_progress')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('studentAjzaGrid')), findsOneWidget);
        expect(find.byKey(const ValueKey('studentJuzTile_1')), findsOneWidget);
        expect(find.byKey(const ValueKey('studentJuzTile_30')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('studentJuzTile_1')));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        await tester.tap(find.text('إغلاق'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();

        // 2. Attendance + Glass Initiative Picker
        await tester.tap(find.byKey(const ValueKey('studentSectionCard_attendance')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('studentAttendanceFilterPill')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('studentAttendanceFilterPill')));
        await tester.pumpAndSettle();
        expect(find.text('مبادرة الفجر المبارك'), findsOneWidget);
        await tester.tap(find.text('مبادرة الفجر المبارك'));
        await tester.pumpAndSettle();
        expect(find.text('مبادرة الفجر المبارك'), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();

        // 3. Rewards + Glass QR Sheet
        await tester.tap(find.byKey(const ValueKey('studentSectionCard_rewards')));
        await tester.pumpAndSettle();
        expect(find.text('مصحف تجويد ملون'), findsOneWidget);
        await tester.tap(find.text('استبدال الجائزة'));
        await tester.pumpAndSettle();
        expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
        await tester.tap(find.byTooltip('إغلاق').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();

        // 4. Points
        final pointsCard = find.byKey(const ValueKey('studentSectionCard_points'));
        await tester.ensureVisible(pointsCard);
        await tester.tap(pointsCard);
        await tester.pumpAndSettle();
        expect(find.text('تسميع سورة النبأ'), findsOneWidget);
        expect(find.text('+30 نقطة'), findsOneWidget);
        expect(find.text('-20 نقطة'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();

        // 5. Trips
        final tripsCard = find.byKey(const ValueKey('studentSectionCard_trips'));
        await tester.ensureVisible(tripsCard);
        await tester.tap(tripsCard);
        await tester.pumpAndSettle();
        expect(find.text('رحلة ربيع الشام'), findsOneWidget);
        expect(find.textContaining('زجاجة ماء وقبعة'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('adminSectionBackButton')));
        await tester.pumpAndSettle();

        // 6. Contact + switch target + send message
        final contactCard = find.byKey(const ValueKey('studentSectionCard_contact'));
        await tester.ensureVisible(contactCard);
        await tester.tap(contactCard);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('studentChatTargetAdmin')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('studentChatInputField')),
          'السلام عليكم للإدارة',
        );
        await tester.tap(find.byKey(const ValueKey('studentChatSendButton')));
        await tester.pumpAndSettle();
        expect(find.text('السلام عليكم للإدارة'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('studentContactBackButton')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Student header rank matches global Champions (الأبطال) rank across mosques',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 740));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ds = dataService.localDataSource;
        final otherMosque = Mosque(
          id: 'm-other-rank',
          name: 'مسجد الإمام الشافعي',
          city: 'دمشق',
          gender: 'male',
          accessCode: 'MSQ-OTHR1',
        );
        final topOtherStudent = Student(
          id: 'std-other-top',
          mosqueId: otherMosque.id,
          halaqaId: 'hlq-other',
          fullName: 'إبراهيم عبد الرحمن',
          gender: 'male',
          phone: '',
          totalPoints: 250,
          code: 'STD-OTHR1',
        );
        final topLog = PointsLog(
          id: 'pl-other-top',
          studentId: topOtherStudent.id,
          points: 250,
          reason: 'حفظ متميز',
          category: 'memorization',
          createdAt: DateTime.now(),
        );
        ds.mosques.add(otherMosque);
        ds.students.add(topOtherStudent);
        ds.pointsLogs.add(topLog);
        addTearDown(() {
          ds.mosques.removeWhere((m) => m.id == otherMosque.id);
          ds.students.removeWhere((s) => s.id == topOtherStudent.id);
          ds.pointsLogs.removeWhere((p) => p.id == topLog.id);
        });

        activateMultiChildren();
        await tester.pumpWidget(buildApp(const StudentScreen(), dark: true));
        await tester.pumpAndSettle();

        // student1 لديه 140 نقطة خلف topOtherStudent (250 نقطة من مسجد آخر)
        // فيكون ترتيبه #2 مطابقاً تماماً لترتيبه في شاشة الأبطال
        final globalRank = dataService
            .getRankings(gender: 'male')
            .firstWhere((r) => (r['student'] as Student).id == student1.id)['rank'];
        expect(globalRank, 2);
        expect(find.text('#2'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
