import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/utils/hijri_date_helper.dart';

/// فترات اليوم لاختيار الأذكار والأدعية المأثورة المناسبة لكل وقت.
enum IslamicDayPeriod {
  fajrMorning,
  duha,
  dhuhr,
  asr,
  maghribEvening,
  night,
}

extension IslamicDayPeriodX on IslamicDayPeriod {
  String get arabicTitle => switch (this) {
        IslamicDayPeriod.fajrMorning => 'ذِكر الصباح',
        IslamicDayPeriod.duha => 'ذِكر الضحى',
        IslamicDayPeriod.dhuhr => 'ذِكر الظهر',
        IslamicDayPeriod.asr => 'ذِكر العصر',
        IslamicDayPeriod.maghribEvening => 'ذِكر المساء',
        IslamicDayPeriod.night => 'ذِكر الليل',
      };
}

/// حدث إسلامي أو يوم نبوي فاضل مرتبط بالتاريخ الهجري أو الأسبوعي.
@immutable
class IslamicCalendarMoment {
  final String id;
  final String title;

  /// نص مختصر موثوق يُعرض في شاشة البداية عند أول فتح في هذا اليوم.
  final String body;

  /// نصيحة عملية أو سُنّة نبوية مرتبطة بهذا اليوم.
  final String guidance;

  /// المصدر الحديثي أو السيرة الموثوقة.
  final String source;

  /// `true` للمناسبات الكبرى التي تستحق الظهور أيضاً في سطر الهيدر الذهبي طوال النهار.
  final bool isMajorHeaderOccasion;

  const IslamicCalendarMoment({
    required this.id,
    required this.title,
    required this.body,
    required this.guidance,
    required this.source,
    required this.isMajorHeaderOccasion,
  });
}

/// ذكر أو دعاء مأثور قصير مرتبط بفترة من فترات النهار أو الليل.
@immutable
class DailyDhikrMoment {
  final String id;
  final IslamicDayPeriod period;
  final String promptLabel;
  final String text;
  final String source;

  const DailyDhikrMoment({
    required this.id,
    required this.period,
    this.promptLabel = 'قُل الآن',
    required this.text,
    required this.source,
  });
}

/// قاعدة موثّقة للأحداث الإسلامية والمناسبات والأذكار المأثورة بحسب الوقت.
/// جميع الأذكار والفضائل مأخوذة من الصحيحين والسنن الموثوقة دون أي روايات موضوعة.
class IslamicDailyMoments {
  IslamicDailyMoments._();

  /// يحدّد فترة اليوم بناءً على الساعة المحلية.
  static IslamicDayPeriod periodFor(DateTime dateTime) {
    final local = dateTime.toLocal();
    final mins = local.hour * 60 + local.minute;
    if (mins >= 4 * 60 && mins < 10 * 60) return IslamicDayPeriod.fajrMorning;
    if (mins >= 10 * 60 && mins < 12 * 60) return IslamicDayPeriod.duha;
    if (mins >= 12 * 60 && mins < 15 * 60) return IslamicDayPeriod.dhuhr;
    if (mins >= 15 * 60 && mins < 17 * 60) return IslamicDayPeriod.asr;
    if (mins >= 17 * 60 && mins < 20 * 60 + 30) return IslamicDayPeriod.maghribEvening;
    return IslamicDayPeriod.night;
  }

  /// يعيد الحدث الكبير الذي يظهر باللون الذهبي في سطر التواريخ بالهيدر العلوي طوال اليوم،
  /// أو `null` إن لم يكن اليوم مناسبة كبرى.
  static IslamicCalendarMoment? majorHeaderOccasionFor(DateTime dateTime) {
    final m = _hijriDateMoment(HijriDateHelper.convertToHijri(dateTime));
    if (m != null && m.isMajorHeaderOccasion) return m;
    return null;
  }

  /// يعيد الحدث المناسب لشاشة البداية (أول فتحة في اليوم):
  /// 1. حدث تاريخي/مناسبة هجرية محدّدة.
  /// 2. الأيام البيض (١٣ و١٤ و١٥ من الشهر الهجري خارج رمضان وأيام التشريق).
  /// 3. يوم الجمعة.
  /// 4. يوما الإثنين والخميس (عرض الأعمال).
  static IslamicCalendarMoment? startupEventFor(DateTime dateTime) {
    final local = dateTime.toLocal();
    final h = HijriDateHelper.convertToHijri(local);

    final byDate = _hijriDateMoment(h);
    if (byDate != null) return byDate;

    // الأيام البيض: ١٣ و١٤ و١٥ من كل شهر هجري (عدا رمضان لأن الكل صائم، و١٣ ذي الحجة لأنه تشريق)
    if (h.month != 9 &&
        !(h.month == 12 && h.day == 13) &&
        (h.day == 13 || h.day == 14 || h.day == 15)) {
      return IslamicCalendarMoment(
        id: 'white_day_${h.month}_${h.day}',
        title: 'الأيام البيض (${HijriDateHelper.toArabicDigits('${h.day}')} ${HijriDateHelper.hijriMonths[h.month - 1]})',
        body: 'أوصى النبي ﷺ بصيام ثلاثة أيام من كل شهر: الثالث عشر والرابع عشر والخامس عشر.',
        guidance: 'إن استطعت صيام هذا اليوم أو تذكير غيرك بفضله فاغتنم أجر صيام الدهر.',
        source: 'رواه الترمذي والنسائي وصححه الألباني',
        isMajorHeaderOccasion: false,
      );
    }

    if (local.weekday == DateTime.friday) {
      return const IslamicCalendarMoment(
        id: 'weekly_friday',
        title: 'يوم الجمعة المبارك',
        body: 'خير يوم طلعت عليه الشمس، وفيه ساعة لا يوافقها عبد مسلم يسأل الله شيئاً إلا أعطاه إياه.',
        guidance: 'بادر بالغُسل والتبكير وقراءة سورة الكهف، وأكثِر من الصلاة على النبي ﷺ والدعاء آخر العصر.',
        source: 'رواه البخاري ومسلم',
        isMajorHeaderOccasion: false,
      );
    }

    if (local.weekday == DateTime.monday) {
      return const IslamicCalendarMoment(
        id: 'weekly_monday',
        title: 'يوم الإثنين — تُعرض فيه الأعمال',
        body: 'كان النبي ﷺ يتحرّى صيام الإثنين والخميس ويقول: تُعرض الأعمال يوم الإثنين والخميس فأحبّ أن يُعرض عملي وأنا صائم.',
        guidance: 'ابدأ أسبوعك بقلبٍ سليم ونيّةٍ صالحة وعملٍ خفيّ يُرضي الله.',
        source: 'رواه الترمذي والنسائي',
        isMajorHeaderOccasion: false,
      );
    }

    if (local.weekday == DateTime.thursday) {
      return const IslamicCalendarMoment(
        id: 'weekly_thursday',
        title: 'يوم الخميس — تُعرض فيه الأعمال',
        body: 'يومٌ تُرفع فيه أعمال الأسبوع إلى الله تعالى، وكان النبي ﷺ يُحبّ صيامه وإكثار الخير فيه.',
        guidance: 'اختم أسبوعك باستغفارٍ صادق وصدقةٍ يسيرة وتصالحٍ مع القلوب.',
        source: 'رواه مسلم والترمذي',
        isMajorHeaderOccasion: false,
      );
    }

    return null;
  }

  static IslamicCalendarMoment? _hijriDateMoment(HijriData h) {
    final m = h.month;
    final d = h.day;

    // محرم (1)
    if (m == 1 && d == 1) {
      return const IslamicCalendarMoment(
        id: 'hijri_new_year',
        title: 'رأس السنة الهجرية',
        body: 'مطلع عام هجري جديد يذكّرنا بهجرة النبي ﷺ وبداية بناء الأمة على الإيمان والأخوّة.',
        guidance: 'جدّد نيتك لله، وابدأ عامك بوردٍ ثابت من القرآن والذكر.',
        source: 'السيرة النبوية',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 1 && d == 9) {
      return const IslamicCalendarMoment(
        id: 'tasua',
        title: 'يوم تاسوعاء',
        body: 'قال النبي ﷺ: «لئن بقيتُ إلى قابلٍ لأصومنّ التاسع» — مقروناً بيوم عاشوراء.',
        guidance: 'يُسنّ صيامه اليوم مع يوم عاشوراء غداً اقتداءً بهدي النبي ﷺ.',
        source: 'رواه مسلم',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 1 && d == 10) {
      return const IslamicCalendarMoment(
        id: 'ashura',
        title: 'يوم عاشوراء',
        body: 'يومٌ نجّى الله فيه موسى عليه السلام، وسُئل النبي ﷺ عن صيامه فقال: «أحتسب على الله أن يكفّر السنة التي قبله».',
        guidance: 'اغتنم صيامه وكثرة الشكر والاستغفار والدعاء.',
        source: 'رواه مسلم',
        isMajorHeaderOccasion: true,
      );
    }

    // ربيع الأول (3)
    if (m == 3 && d == 12) {
      return const IslamicCalendarMoment(
        id: 'mawlid',
        title: 'ذكرى المولد النبوي الشريف',
        body: 'في هذا الشهر أشرق نور النبوة وبُعث محمد ﷺ رحمةً للعالمين.',
        guidance: 'أكثِر اليوم من الصلاة والسلام على النبي ﷺ وتدبّر شيئاً من سيرته وأخلاقه.',
        source: 'السيرة النبوية',
        isMajorHeaderOccasion: true,
      );
    }

    // رجب (7)
    if (m == 7 && d == 1) {
      return const IslamicCalendarMoment(
        id: 'rajab_start',
        title: 'غرة شهر رجب الحرام',
        body: 'أحد الأشهر الحرم التي عظّمها الله؛ تتهيّأ فيه القلوب لقدوم رمضان.',
        guidance: 'احفظ لسانك عن الغيبة، وازرع في يومك طاعةً تثبت عليها.',
        source: 'سورة التوبة: ٣٦',
        isMajorHeaderOccasion: false,
      );
    }
    if (m == 7 && d == 27) {
      return const IslamicCalendarMoment(
        id: 'isra_miraj',
        title: 'ذكرى الإسراء والمعراج',
        body: 'معجزة عظيمة أكرَم الله بها نبيّه ﷺ وفُرضت فيها الصلوات الخمس قرةَ عينٍ للمؤمنين.',
        guidance: 'جدّد اليوم خشوعك في صلاتك وحافظ على أدائها في وقتها.',
        source: 'السيرة النبوية',
        isMajorHeaderOccasion: true,
      );
    }

    // شعبان (8)
    if (m == 8 && d == 1) {
      return const IslamicCalendarMoment(
        id: 'shaban_start',
        title: 'غرة شهر شعبان',
        body: 'كان النبي ﷺ يُكثر الصيام في شعبان وقال: «ذاك شهر تُرفع فيه الأعمال إلى رب العالمين».',
        guidance: 'هيّئ قلبك لرمضان بتعاهد القرآن والصيام وكثرة الاستغفار.',
        source: 'رواه النسائي وحسّنه الألباني',
        isMajorHeaderOccasion: false,
      );
    }
    if (m == 8 && d == 15) {
      return const IslamicCalendarMoment(
        id: 'mid_shaban',
        title: 'النصف من شعبان',
        body: 'جاء في فضل ليلتها أن الله يطّلع إلى جميع خلقه فيغفر لهم إلا لمشرك أو مشاحن.',
        guidance: 'طهّر قلبك من الشحناء والخصام، وبادر بالصفح وصلة الأرحام.',
        source: 'رواه ابن ماجه وصححه الألباني',
        isMajorHeaderOccasion: true,
      );
    }

    // رمضان (9)
    if (m == 9 && d == 1) {
      return const IslamicCalendarMoment(
        id: 'ramadan_start',
        title: 'غرة شهر رمضان المبارك',
        body: 'شهرٌ أُنزل فيه القرآن، تُفتح فيه أبواب الجنة وتُغلق أبواب النار، وكان النبي ﷺ يبشّر أصحابه بقدومه.',
        guidance: 'اعقد العزم على ختمةٍ متدبّرة، وقيامٍ خاشع، ولسانٍ رطبٍ بذكر الله.',
        source: 'رواه البخاري ومسلم',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 9 && d == 17) {
      return const IslamicCalendarMoment(
        id: 'badr',
        title: 'ذكرى غزوة بدر الكبرى',
        body: 'يوم الفرقان الذي نصر الله فيه المؤمنين بصدق اللجوء إليه وكثرة الدعاء.',
        guidance: 'الزم التوكل واليقين، ولا تغفل عن الدعاء للأمة بالخير والثبات.',
        source: 'السيرة النبوية',
        isMajorHeaderOccasion: false,
      );
    }
    if (m == 9 && d == 20) {
      return const IslamicCalendarMoment(
        id: 'fath_makkah',
        title: 'ذكرى فتح مكة',
        body: 'دخلها النبي ﷺ مطأطئاً رأسه تواضعاً لله، وعفا عن أهلها قائلاً: «اذهبوا فأنتم الطلقاء».',
        guidance: 'اجعل التواضع والعفو عند المقدرة خلقاً حاضراً في يومك.',
        source: 'السيرة النبوية',
        isMajorHeaderOccasion: false,
      );
    }
    if (m == 9 && d == 27) {
      return const IslamicCalendarMoment(
        id: 'ramadan_27',
        title: 'العشر الأواخر — ٢٧ رمضان',
        body: 'من أرجى ليالي ليلة القدر التي هي خير من ألف شهر؛ كان النبي ﷺ يحيي ليلها ويوقظ أهله.',
        guidance: 'أكثِر اليوم والليلة من: «اللهم إنك عفوٌّ تحبّ العفو فاعفُ عني».',
        source: 'رواه البخاري والترمذي',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 9 && d >= 21 && d <= 30) {
      final isOdd = d.isOdd;
      return IslamicCalendarMoment(
        id: 'ramadan_last10_$d',
        title: isOdd ? 'العشر الأواخر — ليلة وترية' : 'العشر الأواخر من رمضان',
        body: 'كان النبي ﷺ يجتهد في العشر الأواخر ما لا يجتهد في غيرها تحرّياً لليلة القدر.',
        guidance: 'أقبل على القيام وتلاوة القرآن والصدقة، وأكثِر من سؤال الله العفو.',
        source: 'رواه البخاري ومسلم',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 9 && (d == 10 || d == 15)) {
      return IslamicCalendarMoment(
        id: 'ramadan_mid_$d',
        title: d == 15 ? 'منتصف شهر رمضان' : 'أيام شهر رمضان المبارك',
        body: 'كان النبي ﷺ أجود الناس، وكان أجود ما يكون في رمضان حين يلقاه جبريل فيدارسه القرآن.',
        guidance: 'تفقّد محتاجاً اليوم بصدقة خفية أو كلمة طيبة وجبر خاطر.',
        source: 'رواه البخاري ومسلم',
        isMajorHeaderOccasion: false,
      );
    }

    // شوال (10)
    if (m == 10 && d == 1) {
      return const IslamicCalendarMoment(
        id: 'eid_fitr',
        title: 'عيد الفطر المبارك',
        body: 'يوم الفرح بتمام الصيام؛ كان النبي ﷺ لا يغدو لصلاة العيد حتى يأكل تمراتٍ وتراً، ويُكبّر ويهنّئ أصحابه.',
        guidance: 'تقبّل الله طاعتكم — أدخل السرور على أهلك وصِل رحمك.',
        source: 'رواه البخاري',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 10 && d >= 2 && d <= 7) {
      return IslamicCalendarMoment(
        id: 'shawwal_six_$d',
        title: 'فضل صيام الست من شوال',
        body: 'قال النبي ﷺ: «من صام رمضان ثم أتبعه ستاً من شوال كان كصيام الدهر».',
        guidance: 'بادر بصيامها متتابعةً أو متفرقةً خلال الشهر لتنال هذا الأجر العظيم.',
        source: 'رواه مسلم',
        isMajorHeaderOccasion: false,
      );
    }

    // ذو القعدة (11)
    if (m == 11 && d == 1) {
      return const IslamicCalendarMoment(
        id: 'dhul_qadah_start',
        title: 'غرة ذي القعدة (من الأشهر الحرم)',
        body: 'أول الأشهر الحرم المتتابعة التي عظّم الله حرمتها وأجور الطاعات فيها.',
        guidance: 'حافظ على أذكارك وصلواتك وابتعد عن كل أذى.',
        source: 'سورة التوبة: ٣٦',
        isMajorHeaderOccasion: false,
      );
    }

    // ذو الحجة (12)
    if (m == 12 && d >= 1 && d <= 8) {
      return IslamicCalendarMoment(
        id: 'dhul_hijjah_10_$d',
        title: 'عشر ذي الحجة المباركة',
        body: 'قال النبي ﷺ: «ما من أيامٍ العملُ الصالحُ فيها أحبُّ إلى الله من هذه الأيام العشر».',
        guidance: 'أكثِر فيها من التكبير والتهليل والتحميد والصيام والصدقة.',
        source: 'رواه البخاري',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 12 && d == 9) {
      return const IslamicCalendarMoment(
        id: 'arafah',
        title: 'يوم عرفة',
        body: 'قال النبي ﷺ: «صيام يوم عرفة أحتسب على الله أن يكفّر السنة التي قبله والسنة التي بعده»، وخير الدعاء دعاء يوم عرفة.',
        guidance: 'أكثِر اليوم من: «لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير».',
        source: 'رواه مسلم والترمذي',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 12 && d == 10) {
      return const IslamicCalendarMoment(
        id: 'eid_adha',
        title: 'عيد الأضحى المبارك',
        body: 'قال النبي ﷺ: «إن أعظم الأيام عند الله تبارك وتعالى يوم النحر».',
        guidance: 'تقبّل الله طاعتكم — احرص على صلاة العيد والتكبير وصلة الرحم وإطعام الفقراء.',
        source: 'رواه أبو داود وصححه الألباني',
        isMajorHeaderOccasion: true,
      );
    }
    if (m == 12 && d >= 11 && d <= 13) {
      return IslamicCalendarMoment(
        id: 'tashreeq_$d',
        title: 'أيام التشريق المباركة',
        body: 'قال النبي ﷺ: «أيام التشريق أيام أكل وشرب وذكرٍ لله عز وجل».',
        guidance: 'أكثِر من التكبير عقب الصلوات وشكر الله على نعمه.',
        source: 'رواه مسلم',
        isMajorHeaderOccasion: true,
      );
    }

    return null;
  }

  /// مكتبة الأذكار الموثّقة الموزّعة على فترات اليوم الست.
  static const List<DailyDhikrMoment> adhkar = [
    // ── الفجر والصباح ──
    DailyDhikrMoment(
      id: 'm_1',
      period: IslamicDayPeriod.fajrMorning,
      text: 'أَصبَحنا وأَصبَحَ المُلكُ للهِ، والحَمدُ للهِ، لا إلهَ إلَّا اللهُ وَحدَهُ لا شَريكَ لَهُ، لَهُ المُلكُ ولَهُ الحَمدُ وهوَ على كلِّ شيءٍ قدير.',
      source: 'رواه مسلم',
    ),
    DailyDhikrMoment(
      id: 'm_2',
      period: IslamicDayPeriod.fajrMorning,
      text: 'اللَّهُمَّ بِكَ أَصبَحنا، وبِكَ أَمسَينا، وبِكَ نَحيا، وبِكَ نَموتُ، وإليكَ النُّشور.',
      source: 'رواه الترمذي وأبو داود',
    ),
    DailyDhikrMoment(
      id: 'm_3',
      period: IslamicDayPeriod.fajrMorning,
      text: 'اللَّهُمَّ إنِّي أسألكَ عِلماً نافعاً، ورِزقاً طيِّباً، وعَملاً متقبَّلاً.',
      source: 'رواه ابن ماجه وصححه الألباني',
    ),
    DailyDhikrMoment(
      id: 'm_4',
      period: IslamicDayPeriod.fajrMorning,
      text: 'يا حَيُّ يا قَيُّومُ بِرَحمَتِكَ أستَغيث، أصلِح لي شَأني كُلَّهُ ولا تَكِلني إلى نَفسي طَرفَةَ عَين.',
      source: 'رواه النسائي وصححه الألباني',
    ),
    DailyDhikrMoment(
      id: 'm_5',
      period: IslamicDayPeriod.fajrMorning,
      text: 'رَضيتُ باللهِ رَبّاً، وبالإسلامِ ديناً، وبِمحمَّدٍ ﷺ نبيّاً ورسولاً.',
      source: 'رواه أبو داود وأحمد',
    ),
    DailyDhikrMoment(
      id: 'm_6',
      period: IslamicDayPeriod.fajrMorning,
      text: 'اللَّهُمَّ عافِني في بَدَني، اللَّهُمَّ عافِني في سَمعي، اللَّهُمَّ عافِني في بَصَري، لا إلهَ إلَّا أنت.',
      source: 'رواه أبو داود',
    ),

    // ── الضحى ──
    DailyDhikrMoment(
      id: 'du_1',
      period: IslamicDayPeriod.duha,
      text: 'لا حَولَ ولا قُوَّةَ إلَّا باللهِ — كَنزٌ مِن كُنوزِ الجَنَّة.',
      source: 'متفق عليه',
    ),
    DailyDhikrMoment(
      id: 'du_2',
      period: IslamicDayPeriod.duha,
      text: 'سُبحانَ اللهِ، والحَمدُ للهِ، ولا إلهَ إلَّا اللهُ، واللهُ أكبَر.',
      source: 'رواه مسلم',
    ),
    DailyDhikrMoment(
      id: 'du_3',
      period: IslamicDayPeriod.duha,
      text: 'أستَغفِرُ اللهَ العَظيمَ الَّذي لا إلهَ إلَّا هوَ الحَيَّ القَيُّومَ وأتوبُ إليه.',
      source: 'رواه أبو داود والترمذي',
    ),
    DailyDhikrMoment(
      id: 'du_4',
      period: IslamicDayPeriod.duha,
      text: 'اللَّهُمَّ أعِنِّي على ذِكرِكَ، وشُكرِكَ، وحُسنِ عِبادَتِك.',
      source: 'رواه أبو داود والنسائي',
    ),
    DailyDhikrMoment(
      id: 'du_5',
      period: IslamicDayPeriod.duha,
      text: 'سُبحانَ اللهِ وبِحَمدِهِ عَدَدَ خَلقِهِ، ورِضا نَفسِهِ، وزِنَةَ عَرشِهِ، ومِدادَ كَلِماتِه.',
      source: 'رواه مسلم',
    ),

    // ── الظهر ──
    DailyDhikrMoment(
      id: 'dh_1',
      period: IslamicDayPeriod.dhuhr,
      text: 'لا إلهَ إلَّا اللهُ وَحدَهُ لا شَريكَ لَهُ، لَهُ المُلكُ ولَهُ الحَمدُ وهوَ على كلِّ شيءٍ قدير.',
      source: 'متفق عليه',
    ),
    DailyDhikrMoment(
      id: 'dh_2',
      period: IslamicDayPeriod.dhuhr,
      text: 'اللَّهُمَّ إنِّي أعوذُ بِكَ مِنَ الهَمِّ والحَزَنِ، والعَجزِ والكَسَلِ، والجُبنِ والبُخل.',
      source: 'رواه البخاري',
    ),
    DailyDhikrMoment(
      id: 'dh_3',
      period: IslamicDayPeriod.dhuhr,
      text: 'اللَّهُمَّ صَلِّ على محمَّدٍ وعلى آلِ محمَّد، كما صلَّيتَ على إبراهيمَ وعلى آلِ إبراهيمَ إنَّكَ حميدٌ مجيد.',
      source: 'متفق عليه',
    ),
    DailyDhikrMoment(
      id: 'dh_4',
      period: IslamicDayPeriod.dhuhr,
      text: 'رَبِّ اغفِر لي وتُب عَلَيَّ إنَّكَ أنتَ التَّوَّابُ الرَّحيم.',
      source: 'رواه أبو داود والترمذي',
    ),
    DailyDhikrMoment(
      id: 'dh_5',
      period: IslamicDayPeriod.dhuhr,
      text: 'اللَّهُمَّ اكفِني بِحلالِكَ عن حرامِكَ، وأغنِني بِفضلِكَ عمَّن سِواك.',
      source: 'رواه الترمذي وحسّنه الألباني',
    ),

    // ── العصر ──
    DailyDhikrMoment(
      id: 'as_1',
      period: IslamicDayPeriod.asr,
      text: 'سُبحانَ اللهِ وبِحَمدِهِ، سُبحانَ اللهِ العَظيم.',
      source: 'متفق عليه',
    ),
    DailyDhikrMoment(
      id: 'as_2',
      period: IslamicDayPeriod.asr,
      text: 'يا مُقَلِّبَ القُلوبِ ثَبِّت قَلبي على دينِك.',
      source: 'رواه الترمذي وصححه الألباني',
    ),
    DailyDhikrMoment(
      id: 'as_3',
      period: IslamicDayPeriod.asr,
      text: 'اللَّهُمَّ إنِّي أسألُكَ الهُدى والتُّقى والعَفافَ والغِنى.',
      source: 'رواه مسلم',
    ),
    DailyDhikrMoment(
      id: 'as_4',
      period: IslamicDayPeriod.asr,
      text: 'لا إلهَ إلَّا أنتَ سُبحانَكَ إنِّي كُنتُ مِنَ الظَّالمين.',
      source: 'رواه الترمذي وصححه الألباني',
    ),
    DailyDhikrMoment(
      id: 'as_5',
      period: IslamicDayPeriod.asr,
      text: 'رَبَّنا آتِنا في الدُّنيا حَسَنةً وفي الآخِرَةِ حَسَنةً وقِنا عَذابَ النَّار.',
      source: 'متفق عليه',
    ),

    // ── الغروب والمساء ──
    DailyDhikrMoment(
      id: 'ev_1',
      period: IslamicDayPeriod.maghribEvening,
      text: 'أَمسَينا وأَمسى المُلكُ للهِ، والحَمدُ للهِ، لا إلهَ إلَّا اللهُ وَحدَهُ لا شَريكَ لَهُ، لَهُ المُلكُ ولَهُ الحَمدُ وهوَ على كلِّ شيءٍ قدير.',
      source: 'رواه مسلم',
    ),
    DailyDhikrMoment(
      id: 'ev_2',
      period: IslamicDayPeriod.maghribEvening,
      text: 'بِسمِ اللهِ الَّذي لا يَضُرُّ مَعَ اسمِهِ شيءٌ في الأرضِ ولا في السَّماءِ وهوَ السَّميعُ العَليم.',
      source: 'رواه أبو داود والترمذي',
    ),
    DailyDhikrMoment(
      id: 'ev_3',
      period: IslamicDayPeriod.maghribEvening,
      text: 'أعوذُ بِكَلِماتِ اللهِ التَّامَّاتِ مِن شَرِّ ما خَلَق.',
      source: 'رواه مسلم',
    ),
    DailyDhikrMoment(
      id: 'ev_4',
      period: IslamicDayPeriod.maghribEvening,
      text: 'اللَّهُمَّ إنِّي أسألُكَ العَفوَ والعافِيةَ في الدُّنيا والآخِرة.',
      source: 'رواه أبو داود وابن ماجه',
    ),
    DailyDhikrMoment(
      id: 'ev_5',
      period: IslamicDayPeriod.maghribEvening,
      text: 'اللَّهُمَّ أنتَ رَبِّي لا إلهَ إلَّا أنتَ، خَلَقتَني وأنا عَبدُكَ، أبوءُ لَكَ بِنِعمَتِكَ عَلَيَّ وأبوءُ بِذَنبي فاغفِر لي.',
      source: 'رواه البخاري',
    ),
    DailyDhikrMoment(
      id: 'ev_6',
      period: IslamicDayPeriod.maghribEvening,
      text: 'اللَّهُمَّ بِكَ أَمسَينا، وبِكَ أَصبَحنا، وبِكَ نَحيا، وبِكَ نَموتُ، وإليكَ المَصير.',
      source: 'رواه الترمذي وأبو داود',
    ),

    // ── الليل ──
    DailyDhikrMoment(
      id: 'ni_1',
      period: IslamicDayPeriod.night,
      text: 'بِاسمِكَ رَبِّي وَضَعتُ جَنبي، وبِكَ أرفَعُهُ، إن أمسَكتَ نَفسي فارحَمها، وإن أرسَلتَها فاحفَظها بِما تَحفَظُ بِهِ عِبادَكَ الصَّالحين.',
      source: 'متفق عليه',
    ),
    DailyDhikrMoment(
      id: 'ni_2',
      period: IslamicDayPeriod.night,
      text: 'اللَّهُمَّ قِني عَذابَكَ يَومَ تَبعَثُ عِبادَك.',
      source: 'رواه أبو داود والترمذي',
    ),
    DailyDhikrMoment(
      id: 'ni_3',
      period: IslamicDayPeriod.night,
      text: 'اللَّهُمَّ أسلَمتُ نَفسي إليكَ، وفَوَّضتُ أمري إليكَ، وألجَأتُ ظَهري إليكَ رَغبةً ورَهبةً إليك.',
      source: 'متفق عليه',
    ),
    DailyDhikrMoment(
      id: 'ni_4',
      period: IslamicDayPeriod.night,
      text: 'سُبحانَ اللهِ (٣٣)، والحَمدُ للهِ (٣٣)، واللهُ أكبَر (٣٤) — خيرٌ لك من خادم.',
      source: 'متفق عليه',
    ),
    DailyDhikrMoment(
      id: 'ni_5',
      period: IslamicDayPeriod.night,
      text: 'الحَمدُ للهِ الَّذي أطعَمَنا وسَقانا وكَفانا وآوانا، فَكَم ممَّن لا كافِيَ لَهُ ولا مُؤوِي.',
      source: 'رواه مسلم',
    ),
  ];

  /// يختار ذكراً عشوائياً موثوقاً يناسب فترة اليوم الحالية، مع تجنّب تكرار آخر ذكر ظهر مباشرة.
  static DailyDhikrMoment pickDhikrFor(
    DateTime dateTime, {
    String? lastShownId,
    Random? random,
  }) {
    final period = periodFor(dateTime);
    final pool = adhkar.where((d) => d.period == period).toList();
    if (pool.isEmpty) return adhkar.first;
    final candidates = pool.length > 1 && lastShownId != null
        ? pool.where((d) => d.id != lastShownId).toList()
        : pool;
    final rng = random ?? Random();
    return candidates[rng.nextInt(candidates.length)];
  }
}
