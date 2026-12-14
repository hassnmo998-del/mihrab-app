class HijriData {
  final int year;
  final int month;
  final int day;

  const HijriData({
    required this.year,
    required this.month,
    required this.day,
  });
}

/// Helper class for calculating and formatting Hijri (Umm al-Qura) and Gregorian dates in Arabic.
class HijriDateHelper {
  static const List<String> hijriMonths = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الثاني',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  // أسماء الأشهر كما تُقال في بلاد الشام (كانون الثاني… كانون الأول)
  static const List<String> gregorianMonths = [
    'كانون الثاني',
    'شباط',
    'آذار',
    'نيسان',
    'أيار',
    'حزيران',
    'تموز',
    'آب',
    'أيلول',
    'تشرين الأول',
    'تشرين الثاني',
    'كانون الأول',
  ];

  static const List<String> weekDays = [
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  /// جدول بدايات الأشهر الرسمية وفق تقويم أم القرى (1447–1449 هـ: يونيو 2025 – مايو 2028)
  /// لضمان مطابقة التاريخ الهجري تماماً دون تأخّر يوم كما في الخوارزمية المدنية القديمة.
  /// كل عنصر: (السنة الهجرية، الشهر الهجري، السنة الميلادية، الشهر الميلادي، اليوم الميلادي).
  static const List<(int, int, int, int, int)> _ummAlQuraMonthStarts = [
    // 1447 هـ (2025–2026)
    (1447, 1, 2025, 6, 26),
    (1447, 2, 2025, 7, 26),
    (1447, 3, 2025, 8, 24),
    (1447, 4, 2025, 9, 23),
    (1447, 5, 2025, 10, 22),
    (1447, 6, 2025, 11, 21),
    (1447, 7, 2025, 12, 20),
    (1447, 8, 2026, 1, 19),
    (1447, 9, 2026, 2, 18),
    (1447, 10, 2026, 3, 20),
    (1447, 11, 2026, 4, 19),
    (1447, 12, 2026, 5, 18),
    // 1448 هـ (2026–2027)
    (1448, 1, 2026, 6, 16),
    (1448, 2, 2026, 7, 15),
    (1448, 3, 2026, 8, 14),
    (1448, 4, 2026, 9, 12),
    (1448, 5, 2026, 10, 12),
    (1448, 6, 2026, 11, 11),
    (1448, 7, 2026, 12, 10),
    (1448, 8, 2027, 1, 9),
    (1448, 9, 2027, 2, 8),
    (1448, 10, 2027, 3, 9),
    (1448, 11, 2027, 4, 8),
    (1448, 12, 2027, 5, 7),
    // 1449 هـ (2027–2028)
    (1449, 1, 2027, 6, 6),
    (1449, 2, 2027, 7, 5),
    (1449, 3, 2027, 8, 3),
    (1449, 4, 2027, 9, 2),
    (1449, 5, 2027, 10, 2),
    (1449, 6, 2027, 11, 1),
    (1449, 7, 2027, 11, 30),
    (1449, 8, 2027, 12, 30),
    (1449, 9, 2028, 1, 28),
    (1449, 10, 2028, 2, 27),
    (1449, 11, 2028, 3, 27),
    (1449, 12, 2028, 4, 26),
    // بداية 1450 هـ (حد نهاية 1449 هـ)
    (1450, 1, 2028, 5, 25),
  ];

  static int _gregorianToJdn(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) ~/ 5) +
        365 * y +
        (y ~/ 4) -
        (y ~/ 100) +
        (y ~/ 400) -
        32045;
  }

  /// Converts digits to Arabic Eastern digits (٠١٢٣٤٥٦٧٨٩)
  static String toArabicDigits(String input) {
    const english = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    for (int i = 0; i < english.length; i++) {
      input = input.replaceAll(english[i], arabic[i]);
    }
    return input;
  }

  /// Returns Arabic weekday name for the given date (normalized to local time)
  static String getWeekdayName(DateTime date) {
    final local = date.toLocal();
    final idx = local.weekday == 7 ? 0 : local.weekday;
    return weekDays[idx];
  }

  /// Converts a Gregorian [date] into accurate Hijri date (Umm al-Qura lookup for
  /// 1447–1449 AH, falling back to astronomical Hijri epoch JDN 1948439 outside range).
  static HijriData convertToHijri(DateTime date) {
    final local = date.toLocal();
    final jdn = _gregorianToJdn(local.year, local.month, local.day);

    final firstEntry = _ummAlQuraMonthStarts.first;
    final lastEntry = _ummAlQuraMonthStarts.last;
    final minJdn = _gregorianToJdn(firstEntry.$3, firstEntry.$4, firstEntry.$5);
    final maxJdn = _gregorianToJdn(lastEntry.$3, lastEntry.$4, lastEntry.$5);

    if (jdn >= minJdn && jdn < maxJdn) {
      for (int i = _ummAlQuraMonthStarts.length - 2; i >= 0; i--) {
        final entry = _ummAlQuraMonthStarts[i];
        final startJdn = _gregorianToJdn(entry.$3, entry.$4, entry.$5);
        if (jdn >= startJdn) {
          final hDay = (jdn - startJdn) + 1;
          return HijriData(year: entry.$1, month: entry.$2, day: hDay);
        }
      }
    }

    // Fallback: Astronomical Hijri epoch (Thursday, 15 July 622 CE -> JDN 1948439)
    int l = jdn - 1948439 + 10632;
    final int n = (l - 1) ~/ 10631;
    l = l - 10631 * n + 354;

    final int j = (((10985 - l) ~/ 5316)) * (((50 * l) ~/ 17719)) +
        (((l) ~/ 5670)) * (((43 * l) ~/ 15238));
    l = l -
        (((30 - j) ~/ 15)) * (((17719 * j) ~/ 50)) -
        (((j) ~/ 16)) * (((15238 * j) ~/ 43)) +
        29;

    int hMonth = (24 * l) ~/ 709;
    int hDay = l - ((709 * hMonth) ~/ 24);
    final int hYear = 30 * n + j - 30;

    if (hMonth < 1) hMonth = 1;
    if (hMonth > 12) hMonth = 12;
    if (hDay < 1) hDay = 1;

    return HijriData(year: hYear, month: hMonth, day: hDay);
  }

  /// Formats Hijri date in Arabic (e.g., "السبت، ٣ رجب ١٤٤٨ هـ")
  static String formatHijri(
    DateTime date, {
    bool useArabicDigits = true,
    bool includeSuffix = true,
  }) {
    final local = date.toLocal();
    final h = convertToHijri(local);
    final dayName = getWeekdayName(local);
    final monthName = hijriMonths[h.month - 1];
    final dayStr = useArabicDigits ? toArabicDigits('${h.day}') : '${h.day}';
    final yearStr = useArabicDigits ? toArabicDigits('${h.year}') : '${h.year}';
    final suffix = includeSuffix ? ' هـ' : '';
    return '$dayName، $dayStr $monthName $yearStr$suffix';
  }

  /// Formats Gregorian date in Arabic (e.g., "السبت، ١٢ كانون الأول ٢٠٢٦ م")
  static String formatGregorian(
    DateTime date, {
    bool useArabicDigits = true,
    bool includeSuffix = true,
  }) {
    final local = date.toLocal();
    final dayName = getWeekdayName(local);
    final monthName = gregorianMonths[local.month - 1];
    final dayStr =
        useArabicDigits ? toArabicDigits('${local.day}') : '${local.day}';
    final yearStr =
        useArabicDigits ? toArabicDigits('${local.year}') : '${local.year}';
    final suffix = includeSuffix ? ' م' : '';
    return '$dayName، $dayStr $monthName $yearStr$suffix';
  }
}
