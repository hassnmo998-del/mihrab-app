import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/services/adhan_data.dart';
import 'package:flutter_app/services/adhan_service.dart';
import 'package:flutter_app/screens/discover/dialogs/adhan_permissions_dialog.dart';
import 'package:flutter_app/screens/discover/widgets/adhan_audio_card.dart';
import 'package:flutter_app/screens/discover/widgets/prayer_times_qibla_view.dart';
import 'package:flutter_app/screens/discover/widgets/sky_day_strip.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AdhanData Catalog Tests', () {
    test('contains 20 curated authentic Adhan sounds', () {
      expect(AdhanData.allSounds.length, equals(20));
    });

    test('default sound is valid and from Haram Makkah', () {
      final def = AdhanData.defaultSound;
      expect(def.id, isNotEmpty);
      expect(def.audioUrl, startsWith('http'));
      expect(def.category, equals('الحرمان الشريفان'));
    });

    test('all categories are properly defined and populated', () {
      expect(AdhanData.categories.contains('الكل'), isTrue);
      expect(AdhanData.categories.contains('الحرمان الشريفان'), isTrue);
      expect(AdhanData.categories.contains('الشام وفلسطين'), isTrue);
      expect(AdhanData.categories.contains('مصر والأزهر'), isTrue);
      expect(AdhanData.categories.contains('الخليج العربي'), isTrue);
      expect(AdhanData.categories.contains('العالم الإسلامي'), isTrue);

      for (final cat in AdhanData.categories) {
        if (cat == 'الكل') continue;
        final count = AdhanData.allSounds.where((s) => s.category == cat).length;
        expect(count, greaterThan(0), reason: 'Category $cat should not be empty');
      }
    });

    test('getById returns matching sound or default fallback', () {
      final known = AdhanData.getById('iconic_alaqsa_blessed');
      expect(known.title, contains('الأقصى'));

      final unknown = AdhanData.getById('non_existent_id');
      expect(unknown.id, equals(AdhanData.defaultSound.id));
    });
  });

  group('AdhanService Logic & Iqama Countdown Tests', () {
    test('calculateTodaySchedule returns all 6 prayer entries', () {
      final schedule = AdhanService.instance.calculateTodaySchedule();
      expect(schedule.length, equals(6));

      final names = schedule.map((p) => p['name'] as String).toList();
      expect(names, containsAll(['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء']));
    });

    test('Iqama duration is configurable per prayer', () async {
      final service = AdhanService.instance;
      expect(service.getIqamaMinutes('المغرب'), equals(10));
      expect(service.getIqamaMinutes('الفجر'), equals(25));

      await service.setIqamaMinutes('المغرب', 15);
      expect(service.getIqamaMinutes('المغرب'), equals(15));
    });

    test('getCurrentPrayerState returns valid state and positive remaining duration', () {
      final state = AdhanService.instance.getCurrentPrayerState();
      expect(state.prayerName, isNotEmpty);
      expect(state.remaining.isNegative, isFalse);
      expect(state.nextPrayerName, isNotEmpty);
    });

    test('لحظة دخول الوقت يبدأ عدّاد الإقامة فوراً، لكل صلاة، ولا عدّاد سالب في أي لحظة من اليوم', () {
      final service = AdhanService.instance;
      final day = DateTime(2026, 10, 7);
      final schedule = service.calculateTodaySchedule(forDate: day);

      for (final p in schedule) {
        final name = p['name'] as String;
        final time = p['time'] as DateTime;
        final iqama = service.getIqamaMinutes(name);

        // قبلها بثانية: العدّ نحو أذانها، وثانية واحدة باقية
        final before = service.getCurrentPrayerState(at: time.subtract(const Duration(seconds: 1)));
        expect(before.phase, PrayerCountdownPhase.beforeAdhan, reason: name);
        expect(before.nextPrayerName, name, reason: name);
        expect(before.remaining, const Duration(seconds: 1), reason: name);

        // عند اللحظة نفسها
        final at = service.getCurrentPrayerState(at: time);
        expect(at.remaining.isNegative, isFalse, reason: name);
        if (name == 'الشروق' || iqama <= 0) {
          // لا إقامة: العدّ ينتقل إلى الصلاة التالية
          expect(at.phase, PrayerCountdownPhase.beforeAdhan, reason: name);
          expect(at.nextPrayerName, isNot(name), reason: name);
        } else {
          expect(at.phase, PrayerCountdownPhase.betweenAdhanAndIqama, reason: name);
          expect(at.prayerName, name, reason: name);
          expect(at.remaining, Duration(minutes: iqama), reason: name);
        }
      }

      // مسح اليوم كله كل عشر ثوانٍ: لا سالب أبداً
      for (var t = day; t.isBefore(day.add(const Duration(days: 1))); t = t.add(const Duration(seconds: 10))) {
        final state = service.getCurrentPrayerState(at: t);
        expect(state.remaining.isNegative, isFalse, reason: '$t');
      }
    });

    test('Volume clamping and setting operates properly', () async {
      final service = AdhanService.instance;
      await service.setVolume(0.8);
      expect(service.volume, equals(0.8));

      await service.setVolume(1.5);
      expect(service.volume, equals(1.0));

      await service.setVolume(-0.2);
      expect(service.volume, equals(0.0));
    });

    test('Master enable toggle persists properly', () async {
      final service = AdhanService.instance;
      await service.setAdhanEnabled(true);
      expect(service.isEnabledNotifier.value, isTrue);

      await service.setAdhanEnabled(false);
      expect(service.isEnabledNotifier.value, isFalse);
    });
    test('silenceAdhan stops playback and clears live firing prayer', () async {
      final service = AdhanService.instance;
      service.liveFiringPrayerNotifier.value = 'الظهر';
      service.isPlayingNotifier.value = true;
      expect(service.isLiveFiring, isTrue);

      await service.silenceAdhan();
      expect(service.isLiveFiring, isFalse);
      expect(service.isPlaying, isFalse);
    });
  });

  group('UI Widgets Rendering Tests', () {
    tearDown(() {
      AdhanService.instance.dispose();
    });

    testWidgets('AdhanAudioCard renders title, sound name, and dynamic sound pill',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AdhanAudioCard(isDark: false),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(AdhanAudioCard), findsOneWidget);
      // Selected sound label should be rendered in the picker pill
      expect(find.text(AdhanData.defaultSound.muezzinOrLocation), findsWidgets);
      expect(find.text('أوقات الإقامة'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

      // Change selected sound and verify the card updates dynamically
      final newSound = AdhanData.getById('iconic_alaqsa_blessed');
      await AdhanService.instance.setSelectedSound(newSound);
      await tester.pump();

      expect(find.text(newSound.muezzinOrLocation), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('على الهاتف الكرت مطوي مثل شريط القرآن: زر الترس يفتح الخيارات ويطويها',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: AdhanAudioCard(isDark: false)),
          ),
        ),
      );
      await tester.pump();

      // مطوي: التشغيل واسم المؤذن وزر الترس فقط
      final sound = AdhanService.instance.selectedSoundNotifier.value;
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(find.text(sound.muezzinOrLocation), findsOneWidget);
      expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
      expect(find.text('أوقات الإقامة'), findsNothing);
      final collapsed = tester.getSize(find.byType(AdhanAudioCard)).height;

      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();

      expect(find.text('أوقات الإقامة'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);
      expect(tester.getSize(find.byType(AdhanAudioCard)).height, greaterThan(collapsed));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();

      expect(find.text('أوقات الإقامة'), findsNothing);
      expect(tester.getSize(find.byType(AdhanAudioCard)).height, collapsed);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('PrayerTimesQiblaView renders AdhanAudioCard, Hero countdown, and silence banner',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PrayerTimesQiblaView(isDark: false),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(AdhanAudioCard), findsOneWidget);
      expect(find.byType(PrayerTimesQiblaView), findsOneWidget);
      expect(find.textContaining('الفجر'), findsWidgets);
      expect(find.textContaining('الظهر'), findsWidgets);
      expect(find.textContaining('العصر'), findsWidgets);
      expect(find.textContaining('المغرب'), findsWidgets);
      expect(find.textContaining('العشاء'), findsWidgets);

      // Verify live silence alert banner appears when prayer fires (polite, emoji-free)
      AdhanService.instance.liveFiringPrayerNotifier.value = 'العصر';
      await tester.pump();

      expect(find.byKey(const ValueKey('liveAdhanPoliteBanner')), findsOneWidget);
      expect(find.text('إسكات الأذان'), findsOneWidget);
      expect(find.textContaining('🔇'), findsNothing);
      expect(find.textContaining('🕌'), findsNothing);

      // Tap silence banner button
      await tester.tap(find.byKey(const ValueKey('silenceLiveAdhanButton')));
      await tester.pump();

      expect(AdhanService.instance.isLiveFiring, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      AdhanService.instance.dispose();
    });

    testWidgets(
      'التصميم الجديد لشاشة الأذان على أندرويد 360px: سماء + صلوات + مؤذن وموقع + بوصلة بلا كرت وبلا رغي',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        tester.view.physicalSize = const Size(360, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.reset();
          AdhanService.instance.dispose();
        });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(isDark: true),
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
              child: child!,
            ),
          ),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: PrayerTimesQiblaView(isDark: true, bottomPadding: 90),
            ),
          ),
        ),
      );
      await tester.pump();

      // الترتيب المطلوب: السماء والعدّاد أولاً -> الصلوات الستة -> المؤذن والموقع -> البوصلة بلا كرت
      final skyTop = tester.getTopLeft(find.byKey(const ValueKey('prayerSkyHeroSection'))).dy;
      final gridTop = tester.getTopLeft(find.byKey(const ValueKey('prayerScheduleGrid'))).dy;
      final audioTop = tester.getTopLeft(find.byType(AdhanAudioCard)).dy;
      final qiblaTop = tester.getTopLeft(find.byKey(const ValueKey('cardlessQiblaSection'))).dy;
      expect(skyTop, lessThan(gridTop));
      expect(gridTop, lessThan(audioTop));
      expect(audioTop, lessThan(qiblaTop));

      // لوحة السماء موجودة وجميع الصلوات الستة حاضرة
      expect(find.byType(SkyDayStrip), findsOneWidget);
      for (final p in ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء']) {
        expect(find.textContaining(p), findsWidgets);
      }

      // الموقع مضمّن داخل بطاقة المؤذن مع زري GPS والإعدادات وبلا حشو قديم
      expect(find.byKey(const ValueKey('integratedLocationRow')), findsOneWidget);
      expect(find.byKey(const ValueKey('prayerGpsButton')), findsOneWidget);
      expect(find.byKey(const ValueKey('prayerSettingsButton')), findsOneWidget);
      expect(find.textContaining('طريقة الحساب:'), findsNothing);
      expect(find.textContaining('تغيير المدينة والإعدادات ⚙️'), findsNothing);

      // البوصلة بلا جملة المستشعر وبلا إيموجي الكعبة وبنصوص واضحة ومفهومة
      expect(find.text('اتجاه القبلة'), findsOneWidget);
      expect(find.text('زاوية القبلة'), findsOneWidget);
      expect(find.text('مكة المكرمة'), findsOneWidget);
      expect(find.text('المسجد الأقصى'), findsOneWidget);
      expect(find.textContaining('مستشعر البوصلة الجغرافي'), findsNothing);
      expect(find.textContaining('🕋'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('نافذة صلاحيات الأذان بستايل هادئ متناسق مع الثيم وبلا إيموجي', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(isDark: false),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: AdhanPermissionsDialog(isDark: false)),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('صلاحيات تنبيه الأذان'), findsOneWidget);
      expect(find.textContaining('⚠️'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
