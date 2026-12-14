import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/data/zad_seed.dart';
import 'package:flutter_app/screens/discover/widgets/islamic_zad_hub_view.dart';
import 'package:flutter_app/services/allah_names_full_data.dart';
import 'package:flutter_app/services/zad_content_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Unified Islamic Zad Hub Tests', () {
    test('All 99 Names of Allah are present and complete', () {
      expect(AllahNamesFullData.names.length, 99);
      for (int i = 0; i < 99; i++) {
        final item = AllahNamesFullData.names[i];
        expect(item.number, i + 1);
        expect(item.name.isNotEmpty, isTrue);
        expect(item.meaning.isNotEmpty, isTrue);
        expect(item.reflection.isNotEmpty, isTrue);
        expect(item.dua.isNotEmpty, isTrue);
      }
    });

    testWidgets('الشاشة الموحدة تعرض قبة واحدة طويلة وكل الأقسام بلا إيموجي ولا بحث ولا تكبير', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: IslamicZadHubView(isDark: false),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // العنوان فقط على التدرج + قبة واحدة طويلة
      expect(find.byKey(const ValueKey('zadHeaderGradient')), findsOneWidget);
      expect(find.text('الأذكار والرقية'), findsOneWidget);
      expect(find.byKey(const ValueKey('zadSingleWideDome')), findsOneWidget);

      // بلا بحث ولا تكبير خط ولا أزرار نسخ ومشاركة
      expect(find.byType(TextField), findsNothing);
      expect(find.byIcon(Icons.copy_rounded), findsNothing);
      expect(find.byIcon(Icons.share_outlined), findsNothing);
      expect(find.textContaining('🌿'), findsNothing);
      expect(find.textContaining('☀️'), findsNothing);
      expect(find.textContaining('🛡️'), findsNothing);

      // جميع الأقسام موجودة بلا أي نقص ولكل قسم أيقونة ملوّنة داخل مربع قبل العنوان
      final content = ZadContentService.instance.content;
      for (final cat in content.athkar) {
        expect(find.byKey(ValueKey('zadSection_athkar_${cat.id}')), findsOneWidget);
        expect(find.byKey(ValueKey('zadSectionIcon_athkar_${cat.id}')), findsOneWidget);
      }
      for (final cat in content.duaCategories) {
        expect(find.byKey(ValueKey('zadSection_duaCategory_${cat.id}')), findsOneWidget);
        expect(find.byKey(ValueKey('zadSectionIcon_duaCategory_${cat.id}')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('zadSection_allahNames_allah_names')), findsOneWidget);
      expect(find.byKey(const ValueKey('zadSectionIcon_allahNames_allah_names')), findsOneWidget);
      expect(find.byKey(const ValueKey('zadSection_rewards_rewards')), findsOneWidget);
      expect(find.byKey(const ValueKey('zadSectionIcon_rewards_rewards')), findsOneWidget);
      expect(find.byKey(const ValueKey('zadSection_pearls_pearls')), findsOneWidget);
      expect(find.byKey(const ValueKey('zadSectionIcon_pearls_pearls')), findsOneWidget);

      // التحقق من أن مربع الأيقونة يسبق العنوان (على يمينه في RTL) وبأبعاد مربعة 38×38
      final morningIconRect = tester.getRect(find.byKey(const ValueKey('zadSectionIcon_athkar_morning')));
      final morningTitleRect = tester.getRect(find.text('أذكار الصباح'));
      expect(morningIconRect.width, closeTo(38, 0.5));
      expect(morningIconRect.height, closeTo(38, 0.5));
      expect(morningIconRect.left, greaterThanOrEqualTo(morningTitleRect.right));
      expect(tester.takeException(), isNull);
    });

    testWidgets('الدخول إلى أذكار الصباح يعرض العدّادة التفاعلية ثم الرجوع يعيد للقائمة الموحدة', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
              child: child!,
            ),
          ),
          home: const Scaffold(body: IslamicZadHubView(isDark: true)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('zadSection_athkar_morning')));
      await tester.pumpAndSettle();

      expect(find.text('أذكار الصباح'), findsOneWidget);
      expect(find.byKey(const ValueKey('zadDhikr_morning_0')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      // النقر على أول ذكر يزيد العدّاد
      final firstCount = ZadContentService.instance.content.athkar.first.items.first.count;
      expect(find.text('0 / $firstCount'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('zadDhikr_morning_0')));
      await tester.pumpAndSettle();
      expect(find.text('1 / $firstCount'), findsWidgets);

      // الرجوع للقائمة الموحدة
      await tester.tap(find.byKey(const ValueKey('zadBackToIndexButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('zadSingleWideDome')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('الدخول إلى أسماء الله الحسنى يعرض الاسم والشرح والدعاء بلا حشو أو نسخ/مشاركة', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: IslamicZadHubView(isDark: false)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final allahCard = find.byKey(const ValueKey('zadSection_allahNames_allah_names'));
      await tester.ensureVisible(allahCard);
      await tester.tap(allahCard);
      await tester.pumpAndSettle();

      expect(find.text('أسماء الله الحسنى'), findsOneWidget);
      expect(find.text('الله'), findsOneWidget);
      expect(find.textContaining('المألوه المعبود بحق'), findsOneWidget);
      expect(find.textContaining('اللهم إني أسألك بأنك أنت الله'), findsOneWidget);
      // بلا الحشو القديم
      expect(find.textContaining('معنى ودعاء وأثر وجداني'), findsNothing);
      expect(find.textContaining('اسم من أسماء الله الحسنى'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byIcon(Icons.copy_rounded), findsNothing);
      expect(find.byIcon(Icons.share_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('الدخول إلى تفريج الكرب والهم يعرض الأدعية صافية بلا مصدر أو أزرار إضافية', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: IslamicZadHubView(isDark: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final kurbCard = find.byKey(const ValueKey('zadSection_duaCategory_kurb'));
      await tester.ensureVisible(kurbCard);
      await tester.tap(kurbCard);
      await tester.pumpAndSettle();

      expect(find.text('تفريج الكرب والهم'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byIcon(Icons.copy_rounded), findsNothing);
      expect(find.byIcon(Icons.share_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('التدرّج العلوي في «الأذكار والرقية» يتبع ثيم التطبيق المختار، لا أخضر ثابتاً', (tester) async {
      Future<(Color top, Color expectedTop)> headerTopColor(String paletteId) async {
        final theme = AppTheme.buildTheme(isDark: false, paletteId: paletteId);
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('app_$paletteId'),
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: IslamicZadHubView(key: ValueKey(paletteId), isDark: false),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final header = tester.widget<Container>(find.byKey(const ValueKey('zadHeaderGradient')));
        final grad = (header.decoration as BoxDecoration).gradient! as LinearGradient;
        final expected = Color.alphaBlend(
          theme.colorScheme.primary.withValues(alpha: 0.16),
          theme.scaffoldBackgroundColor,
        );
        return (grad.colors.first, expected);
      }

      final seen = <Color>{};
      for (final palette in AppColors.palettes) {
        final (top, expected) = await headerTopColor(palette.id);
        expect(top.r, closeTo(expected.r, 0.01), reason: palette.id);
        expect(top.g, closeTo(expected.g, 0.01), reason: palette.id);
        expect(top.b, closeTo(expected.b, 0.01), reason: palette.id);
        seen.add(top);
      }
      expect(seen.length, greaterThan(1));
      AppTheme.buildTheme(isDark: false);
    });

    testWidgets('الأقسام الجديدة المنشورة عبر ZadContentService تظهر تلقائياً بلا إيموجي وتُفتح فوراً', (tester) async {
      SharedPreferences.setMockInitialValues({
        'zad_content_checked_at': DateTime.now().millisecondsSinceEpoch,
      });
      final dir = Directory.systemTemp.createTempSync('mihrab_zad_hub_dyn');
      final service = ZadContentService.instance;
      addTearDown(() {
        service.debugReset();
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
      });

      final pack = jsonDecode(kZadSeedJson) as Map<String, dynamic>;
      pack['rev'] = kZadSeedRev + 1;
      (pack['athkar'] as List).add({
        'id': 'travel',
        'title': 'أذكار السفر ✈️',
        'items': [
          {'text': 'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا', 'virtue': 'دعاء الركوب', 'count': 1},
        ],
      });
      (pack['duaCategories'] as List).add({'id': 'istikhara', 'title': 'الاستخارة 🧭'});
      (pack['duas'] as List).add({
        'id': 'dua_istikhara',
        'category': 'istikhara',
        'title': 'دعاء الاستخارة',
        'text': 'اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ بِعِلْمِكَ',
        'source': 'صحيح البخاري',
      });

      service.debugReset(
        fetcher: (rev) async => rev < (pack['rev'] as int) ? {'rev': pack['rev'], 'payload': pack} : null,
        dir: dir.path,
      );
      await tester.runAsync(service.init);

      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: IslamicZadHubView(isDark: false)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('zadSection_athkar_travel')), findsNothing);

      final updated = await tester.runAsync(service.sync);
      expect(updated, isTrue);
      await tester.pumpAndSettle();

      final travelCard = find.byKey(const ValueKey('zadSection_athkar_travel'));
      final istikharaCard = find.byKey(const ValueKey('zadSection_duaCategory_istikhara'));
      expect(travelCard, findsOneWidget);
      expect(istikharaCard, findsOneWidget);
      expect(find.text('أذكار السفر'), findsOneWidget);
      expect(find.text('الاستخارة'), findsOneWidget);
      expect(find.textContaining('✈️'), findsNothing);
      expect(find.textContaining('🧭'), findsNothing);

      await tester.ensureVisible(istikharaCard);
      await tester.tap(istikharaCard);
      await tester.pumpAndSettle();

      expect(find.text('اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ بِعِلْمِكَ'), findsOneWidget);
      expect(find.textContaining('صحيح البخاري'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('نصوص الأذكار والأسماء والأدعية تتبع خط الثيم المختار (مثل Cairo) ولا تثبت على خط واحد', (tester) async {
      final previousFont = AppTypography.currentFontFamily;
      addTearDown(() {
        AppTheme.buildTheme(isDark: false, fontFamily: previousFont);
      });

      final cairoTheme = AppTheme.buildTheme(isDark: false, fontFamily: 'Cairo');
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: cairoTheme,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: IslamicZadHubView(isDark: false)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1) نص الذكر داخل أذكار الصباح يتبع خط Cairo
      await tester.tap(find.byKey(const ValueKey('zadSection_athkar_morning')));
      await tester.pumpAndSettle();
      final firstDhikrText = ZadContentService.instance.content.athkar.first.items.first.text;
      final dhikrWidget = tester.widget<Text>(find.text(firstDhikrText));
      expect(dhikrWidget.style?.fontFamily, 'Cairo');

      // الرجوع ثم فحص أسماء الله الحسنى (الاسم + الشرح + الدعاء)
      await tester.tap(find.byKey(const ValueKey('zadBackToIndexButton')));
      await tester.pumpAndSettle();
      final allahCard = find.byKey(const ValueKey('zadSection_allahNames_allah_names'));
      await tester.ensureVisible(allahCard);
      await tester.tap(allahCard);
      await tester.pumpAndSettle();
      final nameWidget = tester.widget<Text>(find.text('الله'));
      final duaWidget = tester.widget<Text>(find.textContaining('اللهم إني أسألك بأنك أنت الله'));
      expect(nameWidget.style?.fontFamily, 'Cairo');
      expect(duaWidget.style?.fontFamily, 'Cairo');
      expect(tester.takeException(), isNull);
    });

    test('ثيم كسوة الكعبة (أسود وذهبي) بين ثيمات التطبيق', () {
      final kaaba = AppColors.getPaletteById('kaaba');

      expect(kaaba.id, 'kaaba');
      expect(AppColors.palettes.map((p) => p.id).toSet().length, AppColors.palettes.length);
      // أسود في الوضع الفاتح، وذهبي على الأسود في الداكن
      expect(kaaba.primary.computeLuminance(), lessThan(0.02));
      expect(kaaba.darkBg.computeLuminance(), lessThan(0.01));
      expect(kaaba.darkPrimary.computeLuminance(), greaterThan(0.25));
      // النص الأبيض مقروء فوق أزرار الثيم في الوضعين
      double onWhite(Color c) => 1.05 / (c.computeLuminance() + 0.05);
      expect(onWhite(kaaba.primary), greaterThan(7));
      expect(onWhite(kaaba.darkPrimary), greaterThan(2.8));
    });
  });
}
