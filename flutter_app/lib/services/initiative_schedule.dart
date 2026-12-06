import '../core/utils/arabic_time.dart';
import '../models/initiative.dart';
import 'adhan_service.dart';

typedef PrayerScheduleProvider = List<Map<String, dynamic>> Function(DateTime date);

/// تنسيق وحساب توقيت المبادرة بالربط المباشر مع مواقيت الصلاة الفعلية في التطبيق
/// ([AdhanService.calculateTodaySchedule])، مع دعم الوقت المخصص (من–إلى).
///
/// ملاحظة مهمّة: التوقيت هنا للعرض والتنسيق ومعرفة النافذة الزمنية فقط (مثل بين
/// الصلاتين)، ولا يُقفل رصد الحضور أبداً في أي وقت من اليوم أو لأي تاريخ.
class InitiativeSchedule {
  InitiativeSchedule._();

  /// قابل للاستبدال في الاختبارات لتثبيت مواقيت محددة.
  static PrayerScheduleProvider scheduleProvider =
      (DateTime date) => AdhanService.instance.calculateTodaySchedule(forDate: date);

  static const Map<String, String> prayerLabels = {
    'fajr': 'الفجر',
    'dhuhr': 'الظهر',
    'asr': 'العصر',
    'maghrib': 'المغرب',
    'isha': 'العشاء',
  };

  static const Map<String, String> nextPrayerKey = {
    'fajr': 'dhuhr',
    'dhuhr': 'asr',
    'asr': 'maghrib',
    'maghrib': 'isha',
    'isha': 'fajr',
  };

  static const Map<String, String> relationLabels = {
    'at': 'عند صلاة',
    'before': 'قبل صلاة',
    'between_adhan_iqama': 'بين أذان وإقامة',
    'after': 'بعد صلاة',
  };

  static String prayerArabicName(String? key) => prayerLabels[key] ?? 'الفجر';

  static String relationArabicLabel(String relation) => relationLabels[relation] ?? 'عند صلاة';

  /// يبحث عن توقيت الصلاة الفعلي لليوم [date] من جدول التطبيق.
  static DateTime? prayerTimeOn(String? prayerKey, DateTime date) {
    final targetName = prayerLabels[prayerKey];
    if (targetName == null) return null;
    try {
      final list = scheduleProvider(date);
      for (final item in list) {
        if (item['name'] == targetName && item['time'] is DateTime) {
          return item['time'] as DateTime;
        }
      }
    } catch (_) {}
    return null;
  }

  /// نافذة الصلاة الممتدة حتى الصلاة التي تليها (بين الصلاتين) لليوم [date].
  static ({DateTime start, DateTime end, String nextName})? prayerWindowOn(
    String? prayerKey,
    DateTime date,
  ) {
    final start = prayerTimeOn(prayerKey, date);
    if (start == null) return null;
    final nextKey = nextPrayerKey[prayerKey];
    if (nextKey == null) return null;
    final nextDay = nextKey == 'fajr'
        ? DateTime(date.year, date.month, date.day + 1)
        : date;
    final end = prayerTimeOn(nextKey, nextDay);
    if (end == null) return null;
    return (start: start, end: end, nextName: prayerArabicName(nextKey));
  }

  /// صيغة نصية عربية واضحة لوقت المبادرة في تاريخ [forDate] (افتراضياً اليوم).
  static String formatTiming(Initiative initiative, {DateTime? forDate}) {
    final date = forDate ?? DateTime.now();
    if (initiative.isPrayerLinked) {
      final pName = prayerArabicName(initiative.prayerName);
      final rel = relationArabicLabel(initiative.prayerRelation);
      final window = prayerWindowOn(initiative.prayerName, date);
      if (window != null) {
        final startClock = ArabicTime.clock(window.start);
        final endClock = ArabicTime.clock(window.end);
        return '$rel $pName ($startClock — حتى ${window.nextName} $endClock)';
      }
      final t = prayerTimeOn(initiative.prayerName, date);
      if (t != null) {
        return '$rel $pName (${ArabicTime.clock(t)})';
      }
      return '$rel $pName';
    }

    final s = _formatHm(initiative.customStartTime);
    final e = _formatHm(initiative.customEndTime);
    if (s != null && e != null) return 'من $s إلى $e';
    if (s != null) return 'الساعة $s';
    return 'وقت مفتوح';
  }

  /// وصف مختصر لبطاقات القوائم.
  static String shortTiming(Initiative initiative, {DateTime? forDate}) {
    final date = forDate ?? DateTime.now();
    if (initiative.isPrayerLinked) {
      final pName = prayerArabicName(initiative.prayerName);
      final t = prayerTimeOn(initiative.prayerName, date);
      return t != null ? 'صلاة $pName • ${ArabicTime.clock(t)}' : 'صلاة $pName';
    }
    final s = _formatHm(initiative.customStartTime);
    final e = _formatHm(initiative.customEndTime);
    if (s != null && e != null) return '$s - $e';
    if (s != null) return s;
    return 'وقت مفتوح';
  }

  /// نص المدة (مفتوحة أو من تاريخ إلى تاريخ).
  static String formatPeriod(Initiative initiative) {
    if (initiative.isOpenEnded) {
      if (initiative.startDate != null) {
        return 'مفتوحة (بدأت ${ArabicTime.date(initiative.startDate!)})';
      }
      return 'مفتوحة ومستمرة';
    }
    final s = initiative.startDate != null ? ArabicTime.date(initiative.startDate!) : '—';
    final e = initiative.endDate != null ? ArabicTime.date(initiative.endDate!) : '—';
    return 'من $s إلى $e';
  }

  /// هل اللحظة [now] تقع حالياً ضمن نافذة المبادرة (بين الصلاتين أو ضمن الساعة المخصصة)؟
  static bool isWithinActiveWindow(Initiative initiative, DateTime now) {
    if (!initiative.isScheduledOn(now)) return false;
    if (initiative.isPrayerLinked) {
      final window = prayerWindowOn(initiative.prayerName, now);
      if (window == null) return false;
      final early = window.start.subtract(const Duration(minutes: 30));
      return !now.isBefore(early) && !now.isAfter(window.end);
    }
    final start = _parseHmOn(initiative.customStartTime, now);
    final end = _parseHmOn(initiative.customEndTime, now);
    if (start == null) return true;
    final effectiveEnd = end ?? start.add(const Duration(hours: 2));
    return !now.isBefore(start) && !now.isAfter(effectiveEnd);
  }

  static DateTime? _parseHmOn(String? hm, DateTime day) {
    if (hm == null || !hm.contains(':')) return null;
    final parts = hm.split(':');
    final h = int.tryParse(parts[0].trim());
    final m = parts.length > 1 ? int.tryParse(parts[1].trim()) : 0;
    if (h == null || m == null) return null;
    return DateTime(day.year, day.month, day.day, h.clamp(0, 23), m.clamp(0, 59));
  }

  static String? _formatHm(String? hm) {
    final dt = _parseHmOn(hm, DateTime(2026, 1, 1));
    if (dt == null) return null;
    return ArabicTime.clock(dt);
  }
}
