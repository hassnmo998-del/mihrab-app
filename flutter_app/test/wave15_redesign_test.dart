import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/core/utils/hijri_date_helper.dart';
import 'package:flutter_app/data/datasources/datasources.dart';
import 'package:flutter_app/models/install_stats.dart';
import 'package:flutter_app/screens/discover/dialogs/adhan_sound_picker_dialog.dart';
import 'package:flutter_app/screens/discover/dialogs/prayer_settings_dialog.dart';
import 'package:flutter_app/screens/super_admin_screen.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/widgets/code_scanner_dialog.dart';
import 'package:flutter_app/widgets/qr_dialogs.dart';

class _FakeMinistryRemote extends MinistryRemote {
  _FakeMinistryRemote() : super(SupabaseRemoteDataSource());

  @override
  Future<MinistryResult<MinistryOverview>> overview() async =>
      const MinistryResult(
        MinistryStatus.ok,
        MinistryOverview(
          mosquesMen: 45,
          mosquesWomen: 9,
          students: 90210,
          sheikhs: 310,
          halaqat: 410,
          attendanceToday: 777,
          activeMosques7d: 40,
          newMosques30d: 4,
          cities: [MinistryCity('دمشق', 25)],
        ),
      );

  @override
  Future<MinistryResult<MinistryPage>> mosques({
    String search = '',
    String? city,
    int limit = 40,
    int offset = 0,
  }) async =>
      const MinistryResult(MinistryStatus.ok, MinistryPage(0, []));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HijriDateHelper — Umm al-Qura exact calibration & zero duplication', () {
    test('matches official Umm al-Qura calendar for 1447–1449 AH without 1-day lag', () {
      // Dec 8, 2026 = 28 Jumada II 1448 (was lagged at 27 before fix)
      final dec8 = HijriDateHelper.convertToHijri(DateTime(2026, 12, 8));
      expect(dec8.year, 1448);
      expect(dec8.month, 6);
      expect(dec8.day, 28);

      // Dec 10, 2026 = 1 Rajab 1448
      final dec10 = HijriDateHelper.convertToHijri(DateTime(2026, 12, 10));
      expect(dec10.year, 1448);
      expect(dec10.month, 7);
      expect(dec10.day, 1);

      // Dec 12, 2026 = 3 Rajab 1448 (was lagged at 2 before fix)
      final dec12 = HijriDateHelper.convertToHijri(DateTime(2026, 12, 12));
      expect(dec12.year, 1448);
      expect(dec12.month, 7);
      expect(dec12.day, 3);

      // Feb 8, 2027 = 1 Ramadan 1448
      final ramadan = HijriDateHelper.convertToHijri(DateTime(2027, 2, 8));
      expect(ramadan.year, 1448);
      expect(ramadan.month, 9);
      expect(ramadan.day, 1);
    });

    test('formatHijri and formatGregorian omit suffixes cleanly when includeSuffix=false', () {
      final d = DateTime(2026, 12, 12);
      final h = HijriDateHelper.formatHijri(d, includeSuffix: false);
      final g = HijriDateHelper.formatGregorian(d, includeSuffix: false);

      expect(h, 'السبت، ٣ رجب ١٤٤٨');
      expect(h.contains('هـ'), isFalse);
      expect(g, 'السبت، ١٢ كانون الأول ٢٠٢٦');
      expect(g.endsWith('م'), isFalse);
    });
  });

  group('Adhan & Prayer Glass Sheets (360x740 @ 1.15x)', () {
    testWidgets('PrayerSettingsDialog & AdhanSoundPickerDialog render cleanly in Dark and Light', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final dark in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.15),
                ),
                child: child!,
              ),
            ),
            home: Scaffold(
              body: PrayerSettingsDialog(isDark: dark),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('إعدادات المواقيت والموقع'), findsOneWidget);
        expect(find.text('الموقع'), findsOneWidget);
        expect(find.text('الحساب'), findsOneWidget);
        expect(find.text('الدقائق'), findsOneWidget);

        await tester.tap(find.text('الحساب'));
        await tester.pumpAndSettle();
        expect(find.text('مذهب صلاة العصر'), findsOneWidget);

        await tester.tap(find.text('الدقائق'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('إعادة ضبط الدقائق إلى الصفر'),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('إعادة ضبط الدقائق إلى الصفر'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.15),
                ),
                child: child!,
              ),
            ),
            home: Scaffold(
              body: AdhanSoundPickerDialog(isDark: dark),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('أصوات الأذان'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('SuperAdminScreen secret owner stats reveal', () {
    late DataService data;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      data = DataService();
      await data.init();
    });

    testWidgets('5 taps on header title + server-verified owner secret gates ALL Super Admin stats', (tester) async {
      const testOwnerSecret = 'test-owner-secret';
      await tester.binding.setSurfaceSize(const Size(360, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(SuperAdminScreen.ownerStatsRevealedPrefsKey);

      final fakeStats = InstallStats(
        today: DateTime(2026, 12, 12),
        countingSince: DateTime(2026, 11, 12),
        installed: 420,
        total: 500,
        openedToday: 90,
        opened7d: 260,
        new7d: 18,
        byPlatform: const [InstallCount('android', 320), InstallCount('windows', 100)],
        byVersion: const [InstallCount('1.0.23', 420)],
        daily: const [],
      );

      Widget buildSuperAdmin() => ChangeNotifierProvider<DataService>.value(
            value: data,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
              home: SuperAdminScreen(
                showDevInbox: false,
                ministryRemote: _FakeMinistryRemote(),
                loadInstallStats: (secret) async {
                  if (secret == testOwnerSecret) {
                    return fakeStats;
                  }
                  throw const InstallStatsException(InstallStatsError.wrongSecret);
                },
              ),
            ),
          );

      await tester.pumpWidget(buildSuperAdmin());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // كل الإحصائيات (إحصائيات المنصة + أرقام التطبيق) مخفية تماماً قبل التحقق من رمز المالك
      expect(find.byKey(const ValueKey('installStatsCard')), findsNothing);
      expect(find.byKey(const ValueKey('ownerInlineSecretCard')), findsNothing);
      expect(find.text('90210'), findsNothing);
      expect(find.text('إحصائيات المنصة'), findsNothing);

      // 5 نقرات متتالية على عنوان «لوحة المشرف العام» تفتح نافذة رمز المالك الزجاجية
      final trigger = find.byKey(const ValueKey('superAdminSecretTrigger'));
      for (int i = 0; i < 5; i++) {
        await tester.tap(trigger);
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('superAdminSecretSheet')), findsOneWidget);

      // أي رمز خاطئ يُرفض من الخادم وتبقى الإحصائيات مخفية
      await tester.enterText(
        find.byKey(const ValueKey('superAdminSecretInput')),
        'wrong-code',
      );
      await tester.tap(find.byKey(const ValueKey('superAdminSecretSubmit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('superAdminSecretError')), findsOneWidget);
      expect(find.text('رمز المالك غير صحيح'), findsOneWidget);
      expect(prefs.getBool(SuperAdminScreen.ownerStatsRevealedPrefsKey), isNot(true));

      // إدخال الرمز الصحيح يُظهر إحصائيات المنصة + أرقام التطبيق معاً ويحفظ الفتح بشكل دائم
      await tester.enterText(
        find.byKey(const ValueKey('superAdminSecretInput')),
        testOwnerSecret,
      );
      await tester.tap(find.byKey(const ValueKey('superAdminSecretSubmit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('installStatsCard')), findsOneWidget);
      expect(find.text('420'), findsOneWidget);
      expect(find.text('90210'), findsOneWidget);
      expect(prefs.getBool(SuperAdminScreen.ownerStatsRevealedPrefsKey), isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('QR Scanner Glass Dialogs (360x740 @ 1.15x)', () {
    testWidgets('CodeScannerDialog & UniversalQrScannerDialog render cleanly in Dark and Light', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final dark in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.15),
                ),
                child: child!,
              ),
            ),
            home: Scaffold(
              body: CodeScannerDialog(onSessionUnlocked: (_) {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('codeScannerGlassDialog')), findsOneWidget);
        expect(find.text('إدخال الكود يدوياً'), findsOneWidget);
        expect(find.text('مسح الباركود بالكاميرا'), findsOneWidget);
        await tester.tap(find.text('مسح الباركود بالكاميرا'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.15),
                ),
                child: child!,
              ),
            ),
            home: Scaffold(
              body: UniversalQrScannerDialog(
                title: 'مسح باركود الجائزة',
                onCodeScanned: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('universalQrScannerGlassDialog')), findsOneWidget);
        expect(find.text('مسح باركود الجائزة'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
