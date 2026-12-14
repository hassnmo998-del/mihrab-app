import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_app/core/di/injection.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/data/help_videos_data.dart';
import 'package:flutter_app/main.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/presentation/blocs/blocs.dart';
import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/management_portal/management_portal_screen.dart';
import 'package:flutter_app/services/data_service.dart';

/// Tabs unlocked from the authorization portal: the student tab appears only after a
/// student code is scanned, and rankings open with any unlocked tab except cashier-only.
void main() {
  late DataService data;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initInjection();
    data = sl<DataService>();
  });

  setUp(() {
    for (final role in ['mosque_admin', 'sheikh', 'cashier', 'student']) {
      data.disconnectRole(role);
    }
  });

  Future<void> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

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
          child: const MaterialApp(home: MainShell()),
        ),
      ),
    );
    await tester.pump();
  }

  ActiveSession session(String role, String code) =>
      ActiveSession(role: role, code: code, name: 'اختبار $role');

  testWidgets('Visitor: no student tab and no rankings', (tester) async {
    await pumpShell(tester);
    expect(find.text('تفاصيل الطالب'), findsNothing);
    expect(find.text('لوحة الترتيب'), findsNothing);
    expect(find.text('القرآن الكريم'), findsOneWidget);
  });

  testWidgets('Scanned student: student tab and rankings appear', (tester) async {
    data.setRoleSession(session('student', 'STD-TEST-1'));
    await pumpShell(tester);
    expect(find.text('تفاصيل الطالب'), findsOneWidget);
    expect(find.text('لوحة الترتيب'), findsOneWidget);
  });

  testWidgets('Scanned sheikh: rankings appear, student tab stays hidden', (tester) async {
    data.setRoleSession(session('sheikh', 'SHK-TEST-1'));
    await pumpShell(tester);
    expect(find.text('إدارة الحلقة'), findsOneWidget);
    expect(find.text('لوحة الترتيب'), findsOneWidget);
    expect(find.text('تفاصيل الطالب'), findsNothing);
  });

  testWidgets('Cashier only: no rankings', (tester) async {
    data.setRoleSession(session('cashier', 'CSH-TEST-1'));
    await pumpShell(tester);
    expect(find.text('صراف الجوائز'), findsOneWidget);
    expect(find.text('لوحة الترتيب'), findsNothing);
  });

  testWidgets('Portal lists a locked student card', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: data,
        child: const MaterialApp(home: ManagementPortalScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('الطالب وولي الأمر'), findsOneWidget);
  });

  testWidgets('بوابة التفويض: كروت زجاجية بلا فواصل وبلا إظهار الأكواد، وزر قفل الكل يفتح نافذة تأكيد زجاجية',
      (tester) async {
    data.setRoleSession(session('sheikh', 'SHK-991'));
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final sapphireTheme = AppTheme.buildTheme(isDark: true, paletteId: 'sapphire');
    addTearDown(() => AppTheme.buildTheme(isDark: false));

    await tester.pumpWidget(
      ChangeNotifierProvider<DataService>.value(
        value: data,
        child: MaterialApp(
          theme: sapphireTheme,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
              child: child!,
            ),
          ),
          home: const ManagementPortalScreen(bottomPadding: 90),
        ),
      ),
    );
    await tester.pump();

    // التدرّج العلوي حاضر، والجمل الزائدة أُزيلت بالكامل
    expect(find.byKey(const ValueKey('portalHeaderGradient')), findsOneWidget);
    expect(find.text('بوابة الإدارة والتفويض'), findsOneWidget);
    expect(find.text('الفتح التدريجي'), findsNothing);
    expect(find.text('بطاقات التفويض والاعتماد الإداري'), findsNothing);
    expect(find.textContaining('توجد جلسات مفوضة'), findsNothing);
    expect(find.text('قفل الكل'), findsOneWidget);

    // الرتب الخمس داخل كروت زجاجية هادئة (AdminCalmCard) وبلا فواصل وبلا إظهار الكود من الخارج
    expect(find.byType(AdminCalmCard), findsNWidgets(5));
    expect(find.byKey(const ValueKey('portalTopDivider')), findsNothing);
    expect(find.byKey(const ValueKey('portalBottomDivider')), findsNothing);
    for (var i = 1; i <= 4; i++) {
      expect(find.byKey(ValueKey('portalDivider_$i')), findsNothing);
    }
    expect(find.textContaining('SHK-991'), findsNothing);
    expect(find.text('الحساب المعتمد: اختبار sheikh'), findsOneWidget);
    for (final id in [
      HelpVideoIds.mosqueAdmin,
      HelpVideoIds.sheikh,
      HelpVideoIds.parent,
      HelpVideoIds.cashier,
      HelpVideoIds.women,
    ]) {
      expect(find.byKey(ValueKey('portalVideo_$id')), findsOneWidget);
    }

    // الرتبة الفعالة بلا تظليل/إضاءة خلفية زائدة وتكتفي بشارة «مفوض ومفتوح»
    expect(find.byKey(const ValueKey('portalRoleSection_sheikh')), findsOneWidget);
    expect(find.text('مفوض ومفتوح'), findsOneWidget);

    // النقر على «قفل» لرتبة واحدة لا يقفل فوراً بل يطلب تأكيداً زجاجياً
    final singleLock = find.text('قفل');
    await tester.ensureVisible(singleLock);
    await tester.tap(singleLock);
    await tester.pumpAndSettle();
    expect(find.text('تأكيد قفل الرتبة'), findsOneWidget);
    expect(data.getSessionForRole('sheikh'), isNotNull);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(data.getSessionForRole('sheikh'), isNotNull);

    // النقر على «قفل الكل» لا يقفل فوراً، بل يفتح نافذة التأكيد الزجاجية
    final lockAllBtn = find.byKey(const ValueKey('portalLockAllButton'));
    await tester.ensureVisible(lockAllBtn);
    await tester.tap(lockAllBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('portalLockAllConfirmSheet')), findsOneWidget);
    expect(data.getSessionForRole('sheikh'), isNotNull);

    // الإلغاء يُبقي الجلسة
    await tester.tap(find.byKey(const ValueKey('portalLockAllCancel')));
    await tester.pumpAndSettle();
    expect(data.getSessionForRole('sheikh'), isNotNull);

    // التأكيد يُنهي الجلسات ويُخفي زر قفل الكل
    await tester.tap(find.byKey(const ValueKey('portalLockAllButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('portalLockAllConfirm')));
    await tester.pumpAndSettle();
    expect(data.getSessionForRole('sheikh'), isNull);
    expect(find.byKey(const ValueKey('portalLockAllButton')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
