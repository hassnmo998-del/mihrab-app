import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/di/injection.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/main.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/presentation/blocs/blocs.dart';
import 'package:flutter_app/screens/cashier_screen.dart';
import 'package:flutter_app/screens/competition_screen.dart';
import 'package:flutter_app/screens/discover/widgets/islamic_zad_hub_view.dart';
import 'package:flutter_app/screens/discover/widgets/prayer_times_qibla_view.dart';
import 'package:flutter_app/screens/discover/widgets/quran_reader_view.dart';
import 'package:flutter_app/screens/discover_screen.dart';
import 'package:flutter_app/screens/help/help_center_screen.dart';
import 'package:flutter_app/screens/library/library_screen.dart';
import 'package:flutter_app/screens/management_portal/management_portal_screen.dart';
import 'package:flutter_app/screens/mosque_admin_screen.dart';
import 'package:flutter_app/screens/settings_screen.dart';
import 'package:flutter_app/screens/sheikh_screen.dart';
import 'package:flutter_app/screens/student_screen.dart';
import 'package:flutter_app/screens/super_admin_screen.dart';
import 'package:flutter_app/services/data_service.dart';

/// أداة التقاط لقطات حقيقية لشاشات سطح المكتب (1366×768) بالخطوط العربية الحقيقية
/// لمراجعة التصميم بصرياً قبل وبعد تحسينات الشاشات الكبيرة.
/// تُشغَّل عند الطلب فقط:
/// flutter test --no-pub --dart-define=DESKTOP_SHOTS=true --dart-define=SHOT_PHASE=before test/desktop_audit_shots_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const enabled = bool.fromEnvironment('DESKTOP_SHOTS');
  const phase = String.fromEnvironment('SHOT_PHASE', defaultValue: 'before');
  const widthVal = int.fromEnvironment('SHOT_W', defaultValue: 1366);
  const heightVal = int.fromEnvironment('SHOT_H', defaultValue: 768);

  late DataService data;

  setUpAll(() async {
    if (!enabled) return;
    await initializeDateFormatting('ar', null);
    SharedPreferences.setMockInitialValues({});
    await initInjection();
    data = sl<DataService>();
    final ds = data.localDataSource;

    final m1 = Mosque(
      id: 'm-desk-1',
      name: 'مسجد الإمام الشافعي',
      city: 'دمشق',
      address: 'حي الميدان — شارع الجزماتية',
      gender: 'male',
      accessCode: 'MSQ-DESK1',
    );
    final m2 = Mosque(
      id: 'm-desk-2',
      name: 'مسجد أمهات المؤمنين',
      city: 'دمشق',
      address: 'ركن الدين',
      gender: 'male',
      accessCode: 'MSQ-DESK2',
    );
    final sh1 = Sheikh(
      id: 'sh-desk-1',
      mosqueId: m1.id,
      fullName: 'الشيخ زكريا حامد',
      phone: '0991112233',
      code: 'SHK-DESK1',
    );
    final sh2 = Sheikh(
      id: 'sh-desk-2',
      mosqueId: m1.id,
      fullName: 'الشيخ أسامة النابلسي',
      phone: '0994445566',
      code: 'SHK-DESK2',
    );
    final h1 = Halaqa(
      id: 'hlq-desk-1',
      mosqueId: m1.id,
      name: 'حلقة سيدنا أنس بن مالك',
      sheikhId: sh1.id,
    );
    final h2 = Halaqa(
      id: 'hlq-desk-2',
      mosqueId: m1.id,
      name: 'حلقة الإتقان والتجويد',
      sheikhId: sh2.id,
    );

    ds.mosques.addAll([m1, m2]);
    ds.sheikhs.addAll([sh1, sh2]);
    ds.halaqat.addAll([h1, h2]);

    final names = [
      ('عبد الله فيومي', 95),
      ('أنس أبو شام', 88),
      ('عبد الله عيد', 79),
      ('إبراهيم عبد الرحمن', 64),
      ('أمير توتونجي', 55),
      ('نور الدين العادل', 48),
      ('يوسف الحسن', 40),
    ];
    for (var i = 0; i < names.length; i++) {
      final st = Student(
        id: 'std-desk-$i',
        mosqueId: i == 4 ? m2.id : m1.id,
        halaqaId: i.isEven ? h1.id : h2.id,
        sheikhId: i.isEven ? sh1.id : sh2.id,
        fullName: names[i].$1,
        gender: 'male',
        phone: '09900000$i',
        totalPoints: names[i].$2,
        code: 'STD-D00$i',
      );
      ds.students.add(st);
      ds.pointsLogs.add(
        PointsLog(
          id: 'pl-desk-$i',
          studentId: st.id,
          points: names[i].$2,
          reason: 'تسميع ومراجعة متميزة',
          category: 'memorization',
          createdAt: DateTime.now(),
        ),
      );
    }

    for (var i = 0; i < 4; i++) {
      ds.communityEvents.add(
        CommunityEvent(
          id: 'ev-desk-$i',
          mosqueId: m1.id,
          sheikhId: i.isEven ? sh1.id : sh2.id,
          title: [
            'شرح كتاب الأذكار للإمام النووي',
            'قضايا اجتماعية وتربوية معاصرة',
            'روائع البيان في تفسير آيات الأحكام',
            'السيرة النبوية دروس وعبر',
          ][i],
          description: 'درس أسبوعي عام للجميع مع باب للأسئلة',
          eventType: ['حديث', 'فقه', 'تفسير', 'سيرة'][i],
          prayerName: i.isEven ? 'العشاء' : 'المغرب',
          targetAudience: 'all',
          eventDateTime: DateTime.now().add(Duration(hours: 3 + i * 12)),
          organizerType: 'sheikh',
          organizerName: i.isEven ? sh1.fullName : sh2.fullName,
          attendanceCount: 12 + i * 7,
          recurringDays: 'السبت، الاثنين',
          isQaEnabled: true,
        ),
      );
    }

    data.addReward(
      mosqueId: m1.id,
      title: 'مصحف تجويد فاخر',
      pointsCost: 60,
      description: 'طبعة ملونة بغلاف جلدي',
    );
    data.addReward(
      mosqueId: m1.id,
      title: 'ساعة يد رياضية',
      pointsCost: 100,
      description: 'مكافأة المتميزين في الحفظ',
    );

    data.setRoleSession(ActiveSession(
      role: 'mosque_admin',
      code: m1.accessCode,
      name: m1.name,
      mosqueId: m1.id,
      mosqueName: m1.name,
    ));
    data.setRoleSession(ActiveSession(
      role: 'sheikh',
      code: sh1.code,
      name: sh1.fullName,
      mosqueId: m1.id,
      sheikhId: sh1.id,
      halaqaId: h1.id,
      mosqueName: m1.name,
    ));
    data.addStudentSession(ActiveSession(
      role: 'student',
      code: 'STD-D000',
      name: 'عبد الله فيومي',
      studentId: 'std-desk-0',
      mosqueId: m1.id,
      halaqaId: h1.id,
      sheikhId: sh1.id,
      mosqueName: m1.name,
    ));
    data.setRoleSession(ActiveSession(
      role: 'cashier',
      code: 'CSH-DESK1',
      name: 'صراف الجامع',
      mosqueId: m1.id,
      mosqueName: m1.name,
    ));
  });

  Future<void> loadFonts(WidgetTester tester) async {
    await tester.runAsync(() async {
      final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? 'C:/flutter';
      final iconCandidates = [
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'C:/src/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ];
      final iconPath = iconCandidates.firstWhere(
        (p) => File(p).existsSync(),
        orElse: () => '',
      );

      final families = <(String, List<String>)>[
        ('Amiri', ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']),
        ('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']),
        ('Cairo', ['assets/fonts/Cairo-Regular.ttf']),
        if (iconPath.isNotEmpty) ('MaterialIcons', [iconPath]),
      ];

      for (final (family, files) in families) {
        final loader = FontLoader(family);
        for (final path in files) {
          if (File(path).existsSync()) {
            loader.addFont(
              Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
            );
          }
        }
        await loader.load();
      }
    });
  }

  testWidgets('capture desktop audit screenshots', (tester) async {
    await loadFonts(tester);

    final outDir = Directory('build/desktop_audit/$phase');
    outDir.createSync(recursive: true);

    Future<void> snap(String fileName, Widget body, {bool inShell = false}) async {
      final key = GlobalKey();
      tester.view.physicalSize = Size(widthVal.toDouble(), heightVal.toDouble());
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      AppTypography.currentFontFamily = 'Tajawal';
      final theme = AppTheme.buildTheme(isDark: true, paletteId: 'terracotta');

      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MultiBlocProvider(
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
                debugShowCheckedModeBanner: false,
                theme: theme,
                builder: (context, child) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: child!,
                ),
                home: inShell ? body : Scaffold(body: body),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump(const Duration(milliseconds: 120));

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${outDir.path}/$fileName').writeAsBytesSync(
          bytes!.buffer.asUint8List(),
        );
      });
    }

    await snap('01_shell.png', const MainShell(), inShell: true);
    await snap('02_portal.png', const ManagementPortalScreen());
    await snap('03_discover.png', DiscoverScreen(onOpenScanner: () {}));
    await snap('04_athkar.png', const IslamicZadHubView(isDark: true));
    await snap('05_library.png', const LibraryScreen());
    await snap(
      '06_prayer.png',
      const SingleChildScrollView(child: PrayerTimesQiblaView(isDark: true)),
    );
    await snap(
      '07_mosque_admin.png',
      MosqueAdminScreen(session: data.getSessionForRole('mosque_admin')),
    );
    await snap(
      '08_sheikh.png',
      SheikhScreen(session: data.getSessionForRole('sheikh')),
    );
    await snap(
      '09_student.png',
      StudentScreen(session: data.getActiveStudentSession()),
    );
    await snap('10_champions.png', const CompetitionScreen());
    await snap('11_cashier.png', const CashierScreen());
    await snap('12_settings.png', const SettingsScreen(), inShell: true);
    await snap(
      '13_super_admin.png',
      const SuperAdminScreen(showDevInbox: false),
      inShell: true,
    );
    await snap('14_help_center.png', const HelpCenterScreen(), inShell: true);
    await snap(
      '15_quran_index.png',
      QuranReaderView(isDark: true, onExit: () {}),
    );
  }, skip: !enabled);
}
