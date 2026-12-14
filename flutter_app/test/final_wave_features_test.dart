import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/di/injection.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/data/islamic_daily_moments_data.dart';
import 'package:flutter_app/main.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/presentation/blocs/blocs.dart';
import 'package:flutter_app/screens/competition/tabs/competition_leaderboard_tab.dart';
import 'package:flutter_app/screens/help/help_center_screen.dart';
import 'package:flutter_app/screens/install_stats/news_ticker_admin_section.dart';
import 'package:flutter_app/screens/settings_screen.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/services/developer_chat_service.dart';
import 'package:flutter_app/services/help_state.dart';
import 'package:flutter_app/services/news_ticker_service.dart';
import 'package:flutter_app/widgets/app_header_date_widget.dart';
import 'package:flutter_app/widgets/news_ticker_bar.dart';
import 'package:flutter_app/widgets/startup_moments_overlay.dart';

void main() {
  late DataService data;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      ThemeCubit.v2DefaultThemeAppliedKey: true,
    });
    await initInjection();
    data = sl<DataService>();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      ThemeCubit.v2DefaultThemeAppliedKey: true,
    });
    HelpState.instance.resetForTest(loaded: true, opened: true, coachSeen: true);
    NewsTickerService.instance.resetForTest();
    NewsTickerService.clock = DateTime.now;
    StartupMomentsOverlay.dismissForTest();
    DeveloperChatService.rpc = (fn, body) async => throw Exception('offline');
    for (final role in ['mosque_admin', 'sheikh', 'cashier', 'student']) {
      data.disconnectRole(role);
    }
  });

  Widget wrapRtl(Widget child, {bool dark = true}) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>(create: (_) => ThemeCubit(dataService: data)),
        BlocProvider<SessionBloc>(create: (_) => sl<SessionBloc>()),
        BlocProvider<RecitationBloc>(create: (_) => sl<RecitationBloc>()),
        BlocProvider<TripsBloc>(create: (_) => sl<TripsBloc>()),
        BlocProvider<CoursesBloc>(create: (_) => sl<CoursesBloc>()),
        BlocProvider<AttendanceBloc>(create: (_) => sl<AttendanceBloc>()),
        BlocProvider<RewardsBloc>(create: (_) => sl<RewardsBloc>()),
        BlocProvider<CompetitionsBloc>(create: (_) => sl<CompetitionsBloc>()),
      ],
      child: ChangeNotifierProvider<DataService>.value(
        value: data,
        child: MaterialApp(
          theme: AppTheme.buildTheme(isDark: false, paletteId: 'terracotta'),
          darkTheme: AppTheme.buildTheme(isDark: true, paletteId: 'terracotta'),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: Directionality(textDirection: TextDirection.rtl, child: child),
        ),
      ),
    );
  }

  group('1. الشريط الإخباري عن بُعد (NewsTicker)', () {
    test('يحترم الجدول الزمني وحدّ مرات الظهور ويعيد العدّ عند تغيّر المراجعة', () async {
      final now = DateTime(2026, 12, 13, 14, 0);
      NewsTickerService.clock = () => now;
      NewsTickerService.rpc = (fn, body) async {
        expect(fn, 'news_ticker_active');
        return {
          'active': true,
          'revision': 4,
          'enabled': true,
          'text': 'إعلان هام للمساجد',
          'starts_at': now.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
          'ends_at': now.add(const Duration(hours: 2)).toUtc().toIso8601String(),
          'max_impressions': 2,
          'text_color': 'gold',
        };
      };

      // الظهور الأول (1/2)
      await NewsTickerService.instance.refresh();
      expect(NewsTickerService.instance.isVisible, isTrue);
      expect(NewsTickerService.instance.activeConfig?.text, 'إعلان هام للمساجد');

      // جلسة ثانية (2/2)
      NewsTickerService.instance.resetForTest();
      await NewsTickerService.instance.refresh();
      expect(NewsTickerService.instance.isVisible, isTrue);

      // جلسة ثالثة (تجاوز الحد 2 -> لا يظهر)
      NewsTickerService.instance.resetForTest();
      await NewsTickerService.instance.refresh();
      expect(NewsTickerService.instance.isVisible, isFalse);

      // مراجعة جديدة #5 -> يظهر من جديد
      NewsTickerService.rpc = (fn, body) async => {
            'active': true,
            'revision': 5,
            'enabled': true,
            'text': 'إعلان جديد تماماً',
            'max_impressions': 1,
            'text_color': 'emerald',
          };
      await NewsTickerService.instance.refresh();
      expect(NewsTickerService.instance.isVisible, isTrue);
      expect(NewsTickerService.instance.activeConfig?.revision, 5);

      // انتهاء الوقت يُخفيه فوراً
      NewsTickerService.clock = () => now.add(const Duration(hours: 5));
      NewsTickerService.instance.resetForTest(
        config: NewsTickerConfig(
          revision: 5,
          enabled: true,
          text: 'منتهي',
          endsAt: now.add(const Duration(hours: 2)),
        ),
      );
      expect(NewsTickerService.instance.isVisible, isFalse);
    });

    testWidgets('شريط الأخبار يعرض النص ولونه ويختفي عند الضغط على إغلاق', (tester) async {
      NewsTickerService.instance.resetForTest(
        config: const NewsTickerConfig(
          revision: 1,
          enabled: true,
          text: 'موعد المسابقة الكبرى غداً بعد العصر',
          textColor: 'gold',
        ),
      );
      await tester.pumpWidget(wrapRtl(const Scaffold(body: NewsTickerBar())));
      await tester.pump();

      expect(find.byKey(const ValueKey('newsTickerBar')), findsOneWidget);
      expect(find.text('موعد المسابقة الكبرى غداً بعد العصر'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('newsTickerDismiss')));
      await tester.pump();
      expect(find.byKey(const ValueKey('newsTickerBar')), findsNothing);
    });

    testWidgets('لوحة تحكّم المطوّر بالشريط الإخباري تحفظ النص واللون ومرات الظهور', (tester) async {
      NewsTickerConfig? savedCapture;
      await tester.pumpWidget(
        wrapRtl(
          Scaffold(
            body: SingleChildScrollView(
              child: NewsTickerAdminSection(
                secret: 'test-owner-secret',
                loadConfig: (_) async => NewsTickerConfig.empty(),
                saveConfig: ({
                  required String secret,
                  required bool enabled,
                  required String text,
                  DateTime? startsAt,
                  DateTime? endsAt,
                  int maxImpressions = 0,
                  String textColor = 'theme',
                  bool resetImpressions = false,
                }) async {
                  savedCapture = NewsTickerConfig(
                    revision: 2,
                    enabled: enabled,
                    text: text,
                    startsAt: startsAt,
                    endsAt: endsAt,
                    maxImpressions: maxImpressions,
                    textColor: textColor,
                  );
                  return savedCapture!;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('newsTickerEnabledSwitch')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('newsTickerTextField')),
        'تذكير بصيام يوم عرفة غداً',
      );
      await tester.tap(find.byKey(const ValueKey('newsTickerColor_gold')));
      await tester.enterText(
        find.byKey(const ValueKey('newsTickerImpressionsField')),
        '3',
      );
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('newsTickerSaveButton'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(savedCapture, isNotNull);
      expect(savedCapture!.enabled, isTrue);
      expect(savedCapture!.text, 'تذكير بصيام يوم عرفة غداً');
      expect(savedCapture!.textColor, 'gold');
      expect(savedCapture!.maxImpressions, 3);
      expect(find.byKey(const ValueKey('newsTickerAdminSuccess')), findsOneWidget);
    });
  });

  group('2. شاشة تعلّم التطبيق بنظام القبة الزجاجي وتبويب التواصل الجديد', () {
    testWidgets('تتنقل بالقبة بين دليل الاستخدام وتواصل مع المطوّر وتعرض شارة الرد', (tester) async {
      HelpState.instance.resetForTest(
        loaded: true,
        opened: true,
        coachSeen: true,
        unreadReplyCount: 3,
      );
      await tester.pumpWidget(wrapRtl(const HelpCenterScreen()));
      await tester.pump();

      expect(find.byKey(const ValueKey('helpDomeTabs')), findsOneWidget);
      expect(find.byKey(const ValueKey('helpDomeTab_guide')), findsOneWidget);
      expect(find.byKey(const ValueKey('helpDomeTab_contact')), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('helpDomeTab_contact')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('devChatIntroCard')), findsOneWidget);
      expect(find.text('تواصل مباشر مع مطوّر محراب'), findsOneWidget);
    });
  });

  group('3. شاشات البداية والترحيب وسطر المناسبات الذهبي', () {
    test('يفرّق بين المناسبات الكبرى للهيدر والأحداث اليومية لشاشة البداية وفترات اليوم', () {
      // 1 رمضان 1448 هـ = 8 شباط 2027 م (حسب جدول أم القرى في HijriDateHelper)
      final ramadan1 = DateTime(2027, 2, 8, 9, 0);
      final major = IslamicDailyMoments.majorHeaderOccasionFor(ramadan1);
      expect(major, isNotNull);
      expect(major!.title, contains('رمضان'));

      // 12 ربيع الأول 1448 هـ = 25 آب 2026 م (14 آب = 1 ربيع الأول -> +11 = 25 آب)
      final mawlid = DateTime(2026, 8, 25, 11, 0);
      expect(IslamicDailyMoments.majorHeaderOccasionFor(mawlid)?.title, contains('المولد'));

      // يوم جمعة عادي خارج المناسبات الكبرى: يظهر في شاشة البداية ولا يظهر في سطر الهيدر
      final plainFriday = DateTime(2026, 12, 11, 10, 0); // 2 رجب 1448 هـ (الجمعة)
      expect(IslamicDailyMoments.majorHeaderOccasionFor(plainFriday), isNull);
      expect(IslamicDailyMoments.startupEventFor(plainFriday)?.title, contains('الجمعة'));

      // فترات اليوم الست
      expect(IslamicDailyMoments.periodFor(DateTime(2026, 12, 13, 6, 30)), IslamicDayPeriod.fajrMorning);
      expect(IslamicDailyMoments.periodFor(DateTime(2026, 12, 13, 10, 30)), IslamicDayPeriod.duha);
      expect(IslamicDailyMoments.periodFor(DateTime(2026, 12, 13, 13, 0)), IslamicDayPeriod.dhuhr);
      expect(IslamicDailyMoments.periodFor(DateTime(2026, 12, 13, 15, 30)), IslamicDayPeriod.asr);
      expect(IslamicDailyMoments.periodFor(DateTime(2026, 12, 13, 18, 0)), IslamicDayPeriod.maghribEvening);
      expect(IslamicDailyMoments.periodFor(DateTime(2026, 12, 13, 22, 0)), IslamicDayPeriod.night);
    });

    testWidgets('AppHeaderDateWidget يتناوب بين الهجري والميلادي والمناسبة الذهبية الكبرى', (tester) async {
      // 1 رمضان 1448 هـ
      final ramadan1 = DateTime(2027, 2, 8, 10, 0);
      await tester.pumpWidget(
        wrapRtl(Scaffold(body: AppHeaderDateWidget(nowOverride: ramadan1))),
      );
      await tester.pump();

      expect(find.text('هـ'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('headerDateTap')));
      await tester.pumpAndSettle();
      expect(find.text('م'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('headerDateTap')));
      await tester.pumpAndSettle();
      expect(find.text('✦'), findsOneWidget);
      expect(find.textContaining('رمضان'), findsOneWidget);
    });

    testWidgets('شاشة الترحيب بالإصدار الجديد (ترحيب ثم مشاركة) تليها شاشة الحدث ثم الذكر بالفتحة الثانية', (tester) async {
      SharedPreferences.setMockInitialValues({});
      late BuildContext ctx;
      await tester.pumpWidget(
        wrapRtl(
          Scaffold(
            body: Builder(builder: (c) {
              ctx = c;
              return const SizedBox.expand();
            }),
          ),
        ),
      );

      // 1. أول فتحة على الإصدار الجديد: ترحيب ثم مشاركة
      final eidDay = DateTime(2027, 3, 9, 8, 0); // 1 شوال 1448 هـ (عيد الفطر)
      await StartupMomentsOverlay.showOnLaunch(ctx, now: eidDay);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('v2WelcomeOverlay')), findsOneWidget);
      expect(find.byKey(const ValueKey('v2WelcomeStep0')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('v2WelcomeNextBtn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v2WelcomeStep1')), findsOneWidget);
      expect(find.byKey(const ValueKey('v2WelcomeShareBtn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('v2WelcomeContinueBtn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('v2WelcomeOverlay')), findsNothing);

      // 2. الفتحة الأولى في يوم العيد بعد الترحيب: تعرض حدث عيد الفطر + زر المتابعة بعد 3 ثوانٍ
      await StartupMomentsOverlay.showOnLaunch(ctx, now: eidDay);
      await tester.pump();
      expect(find.byKey(const ValueKey('dailyMomentOverlay')), findsOneWidget);
      expect(find.textContaining('عيد الفطر'), findsOneWidget);
      expect(find.byKey(const ValueKey('dailyMomentContinueBtn')), findsNothing);

      await tester.pump(const Duration(seconds: 3, milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dailyMomentContinueBtn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('dailyMomentContinueBtn')));
      await tester.pumpAndSettle();

      // 3. الفتحة الثانية في نفس اليوم: لا تُعيد الحدث بل تعرض ذكر فترة اليوم (قُل الآن)
      await StartupMomentsOverlay.showOnLaunch(ctx, now: eidDay.add(const Duration(hours: 6)));
      await tester.pump();
      expect(find.byKey(const ValueKey('dailyMomentOverlay')), findsOneWidget);
      expect(find.text('قُل الآن'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3, milliseconds: 100));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dailyMomentContinueBtn')));
      await tester.pumpAndSettle();
    });
  });

  group('4. الشارات الحمراء وإعادة ترتيب الإعدادات ونقل زر الوضع الليلي وتوحيد الثيم', () {
    testWidgets('الشارات الحمراء بالعدد تظهر فوق منصة محراب والإعدادات، وزر الوضع الليلي نُقل للإعدادات', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      HelpState.instance.resetForTest(
        loaded: true,
        opened: true,
        coachSeen: true,
        unreadReplyCount: 2,
        devInboxUnreadCount: 5,
      );

      await tester.pumpWidget(wrapRtl(const MainShell()));
      await tester.pump();

      // شارة بريد المطوّر فوق عنوان منصة محراب
      expect(find.byKey(const ValueKey('devInboxTitleBadge')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('devInboxTitleBadge')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );

      // شارة ردّ المطوّر فوق زر الإعدادات
      expect(find.byKey(const ValueKey('settingsUnreadReplyBadge')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('settingsUnreadReplyBadge')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );

      // لا يوجد زر تبديل الوضع الفاتح/الداكن في الهيدر الخارجي
      expect(find.byIcon(Icons.light_mode), findsNothing);
      expect(find.byIcon(Icons.dark_mode), findsNothing);
    });

    testWidgets('شاشة الإعدادات تحتوي زر الوضع الليلي بجانب العنوان، وترتيب الأقسام صحيح والحساب في الأسفل', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      HelpState.instance.resetForTest(
        loaded: true,
        opened: true,
        coachSeen: true,
        unreadReplyCount: 2,
      );

      await tester.pumpWidget(wrapRtl(const SettingsScreen()));
      await tester.pumpAndSettle();

      // زر تبديل الوضع بجانب كلمة الإعدادات
      expect(find.byKey(const ValueKey('settingsThemeToggleButton')), findsOneWidget);
      // شارة الردود داخل سطر تواصل مع المطوّر
      expect(find.byKey(const ValueKey('settingsContactUnreadBadge')), findsOneWidget);

      // التحقّق من الترتيب العمودي: المساعدة -> الثيم والخط -> التحديثات -> الحساب في الأسفل
      final helpY = tester.getTopLeft(find.byKey(const ValueKey('settingsHelpSection'))).dy;
      final appearanceY = tester.getTopLeft(find.text('معاينة حيّة مباشرة')).dy;
      final versionY = tester.getTopLeft(find.byKey(const ValueKey('versionBadge'))).dy;
      final accountY = tester.getTopLeft(find.byKey(const ValueKey('settingsAccountSection'))).dy;

      expect(helpY, lessThan(appearanceY));
      expect(appearanceY, lessThan(versionY));
      expect(versionY, lessThan(accountY));
    });

    test('ترحيل الثيم لمرة واحدة يضبط الجميع (بمن فيهم القسم النسائي) على الداكن + التيراكوتا، ثم يحترم اختياراتهم', () async {
      final women = data.addMosque(
        name: 'جامع نسائي تجريبي',
        address: '',
        city: 'دمشق',
        gender: 'female',
        phone: '',
      );
      data.setRoleSession(
        ActiveSession(role: 'student', code: 'W-V2', mosqueId: women.id, gender: 'female'),
      );

      // مستخدمة قديمة على النهاري والزهري قبل التحديث
      SharedPreferences.setMockInitialValues({
        'is_dark_mode': false,
        'palette_id': 'ruby',
      });
      final cubit1 = ThemeCubit(dataService: data);
      for (var i = 0; i < 4; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await cubit1.womenPaletteSettled;
      }

      expect(cubit1.state.isDark, isTrue);
      expect(cubit1.state.paletteId, 'terracotta');
      expect(data.isDarkMode, isTrue);

      // بعد التحديث تغيّر المستخدمة إلى الفاتح والزمردي بحرية تامة
      cubit1.setTheme(false);
      await cubit1.setPalette('emerald');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await cubit1.close();

      // إعادة تشغيل لاحقة: تحفظ اختيارها ولا يُعاد الترحيل ثانية
      final cubit2 = ThemeCubit(dataService: data);
      for (var i = 0; i < 4; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await cubit2.womenPaletteSettled;
      }
      expect(cubit2.state.isDark, isFalse);
      expect(cubit2.state.paletteId, 'emerald');
      await cubit2.close();
    });
  });

  group('5. وهج المركز الأول في شاشة الأبطال', () {
    testWidgets('يعرض هالة اللهب بنفس اللون خلف المركز الأول بلا أخطاء', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final m = data.addMosque(
        name: 'جامع الوهج',
        address: '',
        city: 'دمشق',
        gender: 'male',
        phone: '',
      );
      final sh = data.addSheikh(m.id, 'الشيخ حسان', '0933000001');
      final h = data.addHalaqa(name: 'حلقة النور', mosqueId: m.id, sheikhId: sh.id);
      data.addStudent(
        fullName: 'أحمد الأول',
        gender: 'male',
        phone: '',
        halaqaId: h.id,
        mosqueId: m.id,
        welcomePoints: 120,
      );
      data.addStudent(
        fullName: 'عمر الثاني',
        gender: 'male',
        phone: '',
        halaqaId: h.id,
        mosqueId: m.id,
        welcomePoints: 80,
      );

      await tester.pumpWidget(
        wrapRtl(
          const Scaffold(
            body: CompetitionLeaderboardTab(gender: 'male'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('championsPodium')), findsOneWidget);
      expect(find.byKey(const ValueKey('championRank1FlameAura')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
