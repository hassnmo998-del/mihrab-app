import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/core/theme/app_theme.dart';
import 'package:flutter_app/data/library_books_data.dart';
import 'package:flutter_app/screens/discover/widgets/hadith_card.dart';
import 'package:flutter_app/screens/library/hadith_book_viewer_screen.dart';
import 'package:flutter_app/screens/library/library_screen.dart';
import 'package:flutter_app/services/hadith_service.dart';
import 'package:flutter_app/services/library_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await HadithService.ensureBukhariLoaded();
    await HadithService.ensureLoaded();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LibraryService().debugReset(
      catalogFetcher: ({required since, required offset, required limit}) async => const [],
    );
    await LibraryService().init();
  });

  group('المكتبة الشاملة وكتب الحديث — التصميم الجديد', () {
    testWidgets('شاشة المكتبة: تدرّج علوي بالعنوان وزرَي الفرز والبحث، وبلا حشو، مع صفحات وفصول تحت الكتب',
        (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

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
          home: const Scaffold(body: LibraryScreen(isDark: true, bottomPadding: 90)),
        ),
      );
      await tester.pumpAndSettle();

      // التدرّج العلوي يحمل العنوان فقط بلا وصف اللافتة القديم + زر الفرز + زر البحث
      expect(find.byKey(const ValueKey('libraryHeaderGradient')), findsOneWidget);
      expect(find.text('المكتبة الشاملة'), findsOneWidget);
      expect(find.textContaining('بنصوصها الكاملة'), findsNothing);
      expect(find.byKey(const ValueKey('libraryFilterButton')), findsOneWidget);
      expect(find.byKey(const ValueKey('librarySearchToggle')), findsOneWidget);

      // شريط البحث مخفي افتراضياً ويفتح بالنقر ثم يختفي بالنقر خارجه وهو فارغ
      expect(find.byKey(const ValueKey('librarySearchField')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('librarySearchToggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('librarySearchField')), findsOneWidget);

      // بحث فعلي عن كتاب (النص يظهر على الغلاف وتحته)
      await tester.enterText(find.byKey(const ValueKey('librarySearchField')), 'البخاري');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sahih_bukhari')), findsOneWidget);
      expect(find.text('صحيح البخاري'), findsWidgets);

      // مسح البحث ثم إغلاق الشريط بالنقر خارجه (فوق عنوان الشاشة)
      await tester.enterText(find.byKey(const ValueKey('librarySearchField')), '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('المكتبة الشاملة'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('librarySearchField')), findsNothing);

      // تحت الكتب على الرف: عدد الصفحات وعدد الفصول معاً بلا حشو
      expect(find.text('372 صفحة • 19 فصل'), findsOneWidget);
      expect(find.text('42 صفحة • 42 فصل'), findsOneWidget);
      expect(find.text('40 صفحة • 10 فصول'), findsOneWidget);

      // نافذة الفرز تفتح وتصفّي بحسب التصنيف
      await tester.tap(find.byKey(const ValueKey('libraryFilterButton')));
      await tester.pumpAndSettle();
      expect(find.text('فرز الكتب'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('libraryFilterOption_tafsir')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('libraryClearFilterButton')), findsOneWidget);
      expect(find.byKey(const ValueKey('tafsir_muyassar')), findsOneWidget);

      // إزالة الفرز تعيد الرفوف كلها
      await tester.tap(find.byKey(const ValueKey('libraryClearFilterButton')));
      await tester.pumpAndSettle();
      expect(find.text('الحديث النبوي والصحاح'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('داخل صحيح البخاري: بلا كروت، بلا زر معلومات أو تكبير خط، سكرول لا نهائي وتحديث حي للباب',
        (tester) async {
      final bukhariBook = kLocalLibraryBooks.firstWhere((b) => b.id == 'sahih_bukhari');

      final prevFont = AppTypography.currentFontFamily;
      addTearDown(() => AppTheme.buildTheme(isDark: false, fontFamily: prevFont));
      final cairoTheme = AppTheme.buildTheme(isDark: false, fontFamily: 'Cairo');

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: cairoTheme,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: HadithBookViewerScreen(book: bukhariBook),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // بلا زر معلومات في الهيدر، بلا كرت تعريفي، بلا تكبير/تصغير خط، بلا كروت HadithCard، بلا زر مشاركة، وبلا "عرض المزيد"
      expect(find.byIcon(Icons.info_outline_rounded), findsNothing);
      expect(find.byIcon(Icons.text_increase), findsNothing);
      expect(find.byIcon(Icons.text_decrease), findsNothing);
      expect(find.byIcon(Icons.share_rounded), findsNothing);
      expect(find.byType(HadithCard), findsNothing);
      expect(find.textContaining('عرض المزيد'), findsNothing);
      expect(find.textContaining('أصح كتاب بعد كتاب الله'), findsNothing);

      // زر المفضلة + زر الفرز بالباب الحالي + أيقونة البحث
      expect(find.byKey(const ValueKey('hadithFavoriteButton')), findsOneWidget);
      expect(find.byKey(const ValueKey('hadithChapterFilterButton')), findsOneWidget);
      expect(find.byKey(const ValueKey('hadithSearchToggle')), findsOneWidget);

      // الباب الحالي الظاهر بجانب الفرز هو «كتاب بدء الوحي»
      final activeLabelBefore = tester.widget<Text>(find.byKey(const ValueKey('hadithActiveSectionLabel')));
      expect(activeLabelBefore.data, 'كتاب بدء الوحي');

      // فاصل الحديث الأول يحمل رقم الحديث وزر النسخ فقط، والمتن يتبع خط الثيم (Cairo)
      expect(find.byKey(const ValueKey('hadithDividerTop_1')), findsOneWidget);
      expect(find.text('حديث 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('hadithCopy_1')), findsOneWidget);
      expect(find.textContaining('فوائد تربوية'), findsNothing);
      final firstMatnText = tester.widget<Text>(find.textContaining('الاعمال بالنيات').first);
      expect(firstMatnText.style?.fontFamily, 'Cairo');

      // اختيار باب لاحق من نافذة الفرز ينقلنا إليه مع بقاء التمرير اللانهائي وتبدّل الاسم الظاهر
      await tester.tap(find.byKey(const ValueKey('hadithChapterFilterButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('hadithSectionOption_1'))); // كتاب الإيمان
      await tester.pumpAndSettle();

      final activeLabelAfterJump = tester.widget<Text>(find.byKey(const ValueKey('hadithActiveSectionLabel')));
      expect(activeLabelAfterJump.data, 'كتاب الإيمان');

      // البحث القابل للفتح يعثر برقم الحديث
      await tester.tap(find.byKey(const ValueKey('hadithSearchToggle')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('hadithSearchField')), '1');
      await tester.pumpAndSettle();
      expect(find.text('حديث 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('داخل رياض الصالحين والأربعين النووية: نفس القراءة الصافية بلا كروت مع إبقاء الفوائد التربوية فقط',
        (tester) async {
      final riyadBook = kLocalLibraryBooks.firstWhere((b) => b.id == 'riyad_salihin');
      final nawawiBook = kLocalLibraryBooks.firstWhere((b) => b.id == 'arbaeen_nawawi');

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 1) رياض الصالحين
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(isDark: true),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: HadithBookViewerScreen(book: riyadBook),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.info_outline_rounded), findsNothing);
      expect(find.byIcon(Icons.share_rounded), findsNothing);
      expect(find.byType(HadithCard), findsNothing);
      expect(find.text('حديث 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('hadithCopy_1')), findsOneWidget);
      expect(find.textContaining('فوائد تربوية:', findRichText: true), findsWidgets);
      expect(tester.takeException(), isNull);

      // 2) الأربعون النووية
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('nawawi_app'),
          theme: AppTheme.buildTheme(isDark: false),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: HadithBookViewerScreen(book: nawawiBook),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.info_outline_rounded), findsNothing);
      expect(find.byIcon(Icons.share_rounded), findsNothing);
      expect(find.byType(HadithCard), findsNothing);
      expect(find.text('حديث 1'), findsOneWidget);
      expect(find.textContaining('فوائد تربوية:', findRichText: true), findsWidgets);
      final nawawiActive = tester.widget<Text>(find.byKey(const ValueKey('hadithActiveSectionLabel')));
      expect(nawawiActive.data, contains('الأعمال بالنيات'));
      expect(tester.takeException(), isNull);
    });
  });
}
