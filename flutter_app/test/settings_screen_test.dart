import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_app/core/di/injection.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/presentation/blocs/blocs.dart';
import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/install_stats/install_stats_screen.dart';
import 'package:flutter_app/screens/settings_screen.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/core/theme/app_colors.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initInjection();
  });

  group('SettingsScreen Redesign Tests', () {
    testWidgets('SettingsScreen renders correct order and no palette titles', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final dataService = sl<DataService>();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ThemeCubit>(create: (_) => sl<ThemeCubit>()),
          ],
          child: ChangeNotifierProvider<DataService>.value(
            value: dataService,
            child: const MaterialApp(
              home: SettingsScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 1. Live Preview Ayah exists
      expect(find.text('معاينة حيّة مباشرة'), findsOneWidget);
      expect(find.text('﴿ إِنَّ هَٰذَا الْقُرْآنَ يَهْدِي لِلَّتِي هِيَ أَقْوَمُ ﴾'), findsOneWidget);

      // 2. Font Size (only صغير & كبير) and Font Family options exist
      expect(find.text('حجم الخط العام'), findsOneWidget);
      expect(find.text('نوع وشكل الخط المعتمد'), findsOneWidget);
      expect(find.text('صغير'), findsOneWidget);
      expect(find.text('كبير'), findsOneWidget);
      expect(find.text('افتراضي (100%)'), findsNothing);
      expect(find.text('كبير (115%)'), findsNothing);

      // 3. Theme title exists, but palette names and subtitles are NOT rendered
      expect(find.text('ثيم التطبيق والألوان'), findsOneWidget);
      for (final pal in AppColors.palettes) {
        expect(find.text(pal.name), findsNothing);
        expect(find.text(pal.subtitle), findsNothing);
      }

      // 4. App Usage Mode options have been completely removed
      expect(find.text('نمط تشغيل واستخدام التطبيق'), findsNothing);
      expect(find.text('استخدام شخصي وعام'), findsNothing);
      expect(find.text('إدارة وكوادر المسجد'), findsNothing);

      expect(tester.takeException(), isNull);
    });

    testWidgets('أرقام التطبيق نُقلت من الإعدادات، وتسجيل الخروج لكل قسم وللكل يتطلب تأكيداً زجاجياً', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final data = sl<DataService>();
      data.setRoleSession(ActiveSession(role: 'sheikh', code: 'SHK-S1', name: 'الشيخ طارق'));
      data.setRoleSession(ActiveSession(role: 'cashier', code: 'CSH-S1', name: 'الصراف عمر'));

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

      // 1. النقر المتكرر على رقم الإصدار لم يعد يفتح أرقام التطبيق من الإعدادات
      final badge = find.byKey(const ValueKey('versionBadge'));
      await tester.ensureVisible(badge);
      await tester.pumpAndSettle();
      for (var i = 0; i < 7; i++) {
        await tester.tap(badge);
      }
      await tester.pumpAndSettle();
      expect(find.byType(InstallStatsScreen), findsNothing);

      // 2. تسجيل الخروج لقسم واحد يتطلب تأكيداً ولا يخرج فوراً
      final sheikhLogout = find.byKey(const ValueKey('settingsLogoutRole_sheikh'));
      await tester.ensureVisible(sheikhLogout);
      await tester.pumpAndSettle();
      await tester.tap(sheikhLogout);
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(data.getSessionForRole('sheikh'), isNotNull);

      // إلغاء يُبقي الجلسة
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(data.getSessionForRole('sheikh'), isNotNull);

      // تأكيد يُنهي جلسة الشيخ وحدها ويُبقي الصراف
      await tester.tap(sheikhLogout);
      await tester.pumpAndSettle();
      await tester.tap(find.text('تسجيل الخروج'));
      await tester.pumpAndSettle();
      expect(data.getSessionForRole('sheikh'), isNull);
      expect(data.getSessionForRole('cashier'), isNotNull);

      // 3. زر خروج من الكل يفتح نافذة التأكيد ولا ينسف الجلسات فوراً
      final allLogout = find.byKey(const ValueKey('settingsLogoutAllButton'));
      ScaffoldMessenger.of(tester.element(allLogout)).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(allLogout);
      await tester.pumpAndSettle();
      await tester.tap(allLogout);
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(data.getSessionForRole('cashier'), isNotNull);
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      data.disconnectRole('cashier');
    });
  });
}
