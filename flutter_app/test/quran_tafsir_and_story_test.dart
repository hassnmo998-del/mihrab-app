import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/screens/admin/widgets/admin_glass_sheets.dart';
import 'package:flutter_app/screens/discover/widgets/quran_ayah_tafsir_sheet.dart';
import 'package:flutter_app/screens/discover/widgets/quran_surah_story_view.dart';
import 'package:flutter_app/services/surah_story_service.dart';
import 'package:flutter_app/services/tafsir_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await TafsirService.ensureLoaded();
    await SurahStoryService.ensureLoaded();
  });

  group('TafsirService & SurahStoryService Offline Data Tests', () {
    test('TafsirService loads and provides Tafsir Al-Muyassar', () async {
      expect(TafsirService.isLoaded, isTrue);

      final fatiha1 = TafsirService.getAyahTafsir(1, 1);
      expect(fatiha1, isNotEmpty);
      expect(fatiha1, contains('الله'));

      final kursi = TafsirService.getAyahTafsir(2, 255);
      expect(kursi, isNotEmpty);
      expect(kursi, contains('الحي'));

      final nas6 = TafsirService.getAyahTafsir(114, 6);
      expect(nas6, isNotEmpty);
    });

    test('SurahStoryService loads and provides rich stories for all 114 Surahs', () async {
      expect(SurahStoryService.isLoaded, isTrue);

      final story1 = SurahStoryService.getStory(1);
      expect(story1, isNotNull);
      expect(story1!.name, contains('فَاتِحَة'));
      expect(story1.story, isNotEmpty);

      final story18 = SurahStoryService.getStory(18);
      expect(story18, isNotNull);
      expect(story18!.number, 18);
      expect(story18.story, contains('أصحاب الكهف'));

      final story114 = SurahStoryService.getStory(114);
      expect(story114, isNotNull);
      expect(story114!.number, 114);
      expect(story114.story, isNotEmpty);
    });
  });

  group('QuranSurahStoryView Widget Tests', () {
    testWidgets('Renders gradient top header and cardless story on 360px 115%', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.15),
              ),
              child: child!,
            ),
          ),
          home: const QuranSurahStoryView(
            initialSurahNumber: 1,
            isDark: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // الهيدر بالتدرّج المعتاد وبلا AppBar ثقيل
      expect(find.byKey(const ValueKey('surahStoryGradientHeader')), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.textContaining('فَاتِحَة'), findsWidgets);
      expect(find.textContaining('مكية'), findsWidgets);

      // زر الرجوع يعمل دون أي أخطاء
      await tester.tap(find.byTooltip('رجوع للمصحف'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('QuranAyahTafsirSheet Widget Tests', () {
    testWidgets('Displays floating glass Tafsir sheet, commentator picker, and copy button on 360px 115%',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.15),
              ),
              child: child!,
            ),
          ),
          home: const Scaffold(
            body: QuranAyahTafsirSheet(
              surahNumber: 1,
              surahName: 'الفاتحة',
              initialAyahNumber: 1,
              totalAyahs: 7,
              isDark: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('quranTafsirGlassSheet')), findsOneWidget);
      expect(find.text('سورة الفاتحة'), findsOneWidget);
      expect(find.text('الآية 1 من 7'), findsOneWidget);
      expect(find.text('التفسير الميسر'), findsOneWidget);
      expect(find.text('نسخ'), findsOneWidget);
      expect(find.byTooltip('سماع الآية'), findsNothing);

      // فتح منتقي كتب التفسير الزجاجي
      await tester.tap(find.byKey(const ValueKey('tafsirEditionSelector')));
      await tester.pumpAndSettle();
      expect(find.byType(MihrabGlassSheetContainer), findsOneWidget);
      expect(find.text('اختيار كتاب التفسير'), findsOneWidget);
      expect(find.text('تفسير ابن كثير'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
