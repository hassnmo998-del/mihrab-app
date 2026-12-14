import 'package:flutter/material.dart';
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
import 'package:flutter_app/screens/management_portal/management_portal_screen.dart';
import 'package:flutter_app/screens/mosque_admin_screen.dart';
import 'package:flutter_app/screens/settings_screen.dart';
import 'package:flutter_app/screens/sheikh_screen.dart';
import 'package:flutter_app/screens/student_screen.dart';
import 'package:flutter_app/services/data_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DataService data;

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    SharedPreferences.setMockInitialValues({});
    await initInjection();
    data = sl<DataService>();

    final ds = data.localDataSource;
    final m1 = Mosque(
      id: 'm-resp-1',
      name: 'مسجد الإمام الشافعي',
      city: 'دمشق',
      gender: 'male',
      accessCode: 'MSQ-RESP1',
    );
    final sh1 = Sheikh(
      id: 'sh-resp-1',
      mosqueId: m1.id,
      fullName: 'الشيخ زكريا',
      code: 'SHK-RESP1',
    );
    final h1 = Halaqa(
      id: 'hlq-resp-1',
      mosqueId: m1.id,
      name: 'حلقة الإتقان',
      sheikhId: sh1.id,
    );
    final st1 = Student(
      id: 'std-resp-1',
      mosqueId: m1.id,
      halaqaId: h1.id,
      sheikhId: sh1.id,
      fullName: 'عبد الله الحسن',
      gender: 'male',
      phone: '',
      totalPoints: 80,
      code: 'STD-RESP1',
    );
    ds.mosques.add(m1);
    ds.sheikhs.add(sh1);
    ds.halaqat.add(h1);
    ds.students.add(st1);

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
      code: st1.code,
      name: st1.fullName,
      studentId: st1.id,
      mosqueId: m1.id,
      halaqaId: h1.id,
      sheikhId: sh1.id,
      mosqueName: m1.name,
    ));
    data.setRoleSession(ActiveSession(
      role: 'cashier',
      code: 'CSH-RESP1',
      name: 'صراف الجامع',
      mosqueId: m1.id,
      mosqueName: m1.name,
    ));
  });

  Widget wrap(Widget child) {
    return MultiBlocProvider(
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
          theme: AppTheme.darkTheme,
          builder: (context, w) => Directionality(
            textDirection: TextDirection.rtl,
            child: w!,
          ),
          home: child,
        ),
      ),
    );
  }

  group('Desktop Floating Glass Sidebar & Mobile Parity', () {
    testWidgets('Desktop 1366x768 & 960x768 show floating glass sidebar with collapse toggle (no mobile bottom bar)', (tester) async {
      for (final size in const [Size(1366, 768), Size(960, 768)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(wrap(const MainShell()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const ValueKey('desktopFloatingGlassSidebar')), findsOneWidget);
        expect(find.byKey(const ValueKey('floatingGlassBottomNav')), findsNothing);
        expect(find.text('طي القائمة'), findsOneWidget);

        // طيّ وتوسيع الشريط الجانبي العائم
        await tester.tap(find.byKey(const ValueKey('desktopSidebarToggleButton')));
        await tester.pumpAndSettle();
        expect(find.text('طي القائمة'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('desktopSidebarToggleButton')));
        await tester.pumpAndSettle();
        expect(find.text('طي القائمة'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Mobile 360x740 keeps floating bottom nav and hides desktop sidebar', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(wrap(const MainShell()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('floatingGlassBottomNav')), findsOneWidget);
      expect(find.byKey(const ValueKey('desktopFloatingGlassSidebar')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Desktop 3-tier Font Scale vs Mobile 2-tier Font Scale', () {
    testWidgets('Desktop Settings (1366x768) shows صغير / متوسط / كبير (115%)', (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(wrap(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('صغير'), findsOneWidget);
      expect(find.text('متوسط'), findsOneWidget);
      expect(find.text('كبير'), findsOneWidget);

      await tester.tap(find.text('كبير'));
      await tester.pumpAndSettle();
      final cubit = BlocProvider.of<ThemeCubit>(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(cubit.state.fontScale, equals(1.15));

      // إعادة للوضع الافتراضي لبقية الاختبارات
      cubit.setFontScale(1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mobile Settings (360x800) shows only صغير / كبير (max 1.0)', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(wrap(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('صغير'), findsOneWidget);
      expect(find.text('كبير'), findsOneWidget);
      expect(find.text('متوسط'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Desktop Multi-Column Grid Screens Render Cleanly (1366x768 & 960x768)', () {
    testWidgets('Portal, MosqueAdmin, Sheikh, Student, Champions, Cashier render cleanly without overflow', (tester) async {
      for (final size in const [Size(1366, 768), Size(960, 768)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final screen in [
          const Scaffold(body: ManagementPortalScreen()),
          Scaffold(body: MosqueAdminScreen(session: data.getSessionForRole('mosque_admin'))),
          Scaffold(body: SheikhScreen(session: data.getSessionForRole('sheikh'))),
          Scaffold(body: StudentScreen(session: data.getActiveStudentSession())),
          const Scaffold(body: CompetitionScreen()),
          const Scaffold(body: CashierScreen()),
        ]) {
          await tester.pumpWidget(wrap(screen));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}
