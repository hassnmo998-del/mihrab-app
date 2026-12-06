import '../core/utils/wall_clock.dart';
import 'student.dart';

/// مبادرة مسجدية ذات سجل حضور مستقل (مثل مبادرة صلاة الفجر وغيرها).
///
/// إعدادات نقاطها محفوظة على السحابة ضمن سجل المبادرة نفسه فتتوحّد تلقائياً عند كل
/// الأجهزة والمشايخ المفوّضين برصدها.
class Initiative {
  final String id;
  final String mosqueId;
  String name;
  String? description;

  /// مفتوحة ومستمرة أم محددة بفترة تاريخية ([startDate] إلى [endDate]).
  bool isOpenEnded;
  DateTime? startDate;
  DateTime? endDate;

  /// أيام الأسبوع التي تنعقد فيها (DateTime weekdays: 1=الاثنين .. 7=الأحد).
  /// الافتراضي كل الأيام السبعة.
  List<int> daysOfWeek;

  /// `'prayer_linked'` (مربوطة بصلاة بالتوقيت الفعلي من التطبيق) أو `'custom'` (من ساعة إلى ساعة).
  String timingType;

  /// `'fajr'`, `'dhuhr'`, `'asr'`, `'maghrib'`, `'isha'`.
  String? prayerName;

  /// `'at'` (عند الصلاة), `'before'` (قبل الصلاة), `'between_adhan_iqama'` (بين الأذان والإقامة), `'after'` (بعد الصلاة).
  String prayerRelation;

  /// وقت مخصص بصيغة `"HH:mm"` (مثلاً `"05:00"` و`"06:00"`).
  String? customStartTime;
  String? customEndTime;

  /// المشايخ المخوّلون برصد هذه المبادرة؛ فارغة = جميع مشايخ المسجد.
  List<String> sheikhIds;

  /// الحلقات المشمولة؛ إذا كانت فارغة ومعها [studentIds] فارغة = جميع طلاب المسجد.
  List<String> halaqaIds;

  /// طلاب محددون مشمولون بالمبادرة.
  List<String> studentIds;

  /// إعدادات نقاط حضور المبادرة (متزامنة سحابياً).
  bool enableAttendancePoints;
  int presentPoints;
  int latePoints;
  int absentPoints;

  /// `true` = نشطة للرصد، `false` = منتهية/مؤرشفة مع بقاء سجلها التاريخي وترتيبها.
  bool isActive;
  final DateTime createdAt;

  static const List<int> allWeekdays = [6, 7, 1, 2, 3, 4, 5];

  Initiative({
    required this.id,
    required this.mosqueId,
    required this.name,
    this.description,
    this.isOpenEnded = true,
    this.startDate,
    this.endDate,
    this.daysOfWeek = allWeekdays,
    this.timingType = 'prayer_linked',
    this.prayerName = 'fajr',
    this.prayerRelation = 'at',
    this.customStartTime,
    this.customEndTime,
    this.sheikhIds = const [],
    this.halaqaIds = const [],
    this.studentIds = const [],
    this.enableAttendancePoints = false,
    this.presentPoints = 5,
    this.latePoints = 2,
    this.absentPoints = 0,
    this.isActive = true,
    required this.createdAt,
  });

  bool get isPrayerLinked => timingType == 'prayer_linked' && (prayerName?.isNotEmpty ?? false);

  bool get includesAllStudents => studentIds.isEmpty && halaqaIds.isEmpty;

  bool get authorizesAllSheikhs => sheikhIds.isEmpty;

  bool isSheikhAuthorized(String sheikhId) {
    if (sheikhIds.isEmpty) return true;
    return sheikhIds.contains(sheikhId);
  }

  bool isStudentIncluded(Student student) {
    if (student.mosqueId != mosqueId) return false;
    if (includesAllStudents) return true;
    if (studentIds.contains(student.id)) return true;
    if (halaqaIds.contains(student.halaqaId)) return true;
    return false;
  }

  bool isWithinPeriod(DateTime dt) {
    final day = DateTime(dt.year, dt.month, dt.day);
    if (isOpenEnded) {
      if (startDate == null) return true;
      final s = DateTime(startDate!.year, startDate!.month, startDate!.day);
      return !day.isBefore(s);
    }
    if (startDate != null) {
      final s = DateTime(startDate!.year, startDate!.month, startDate!.day);
      if (day.isBefore(s)) return false;
    }
    if (endDate != null) {
      final e = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (day.isAfter(e)) return false;
    }
    return true;
  }

  bool isScheduledOn(DateTime dt) {
    if (!isWithinPeriod(dt)) return false;
    if (daysOfWeek.isEmpty) return true;
    return daysOfWeek.contains(dt.weekday);
  }

  bool isScheduledToday([DateTime? now]) => isScheduledOn(now ?? DateTime.now());

  /// نقاط الحالة المختارة وفق إعدادات المبادرة (دائماً >= 0).
  int pointsForStatus(String status) {
    if (!enableAttendancePoints) return 0;
    final raw = switch (status) {
      'present' => presentPoints,
      'late' => latePoints,
      'absent' => absentPoints,
      _ => 0,
    };
    return raw < 0 ? 0 : raw;
  }

  static String dayName(int weekday) {
    switch (weekday) {
      case 6:
        return 'السبت';
      case 7:
        return 'الأحد';
      case 1:
        return 'الإثنين';
      case 2:
        return 'الثلاثاء';
      case 3:
        return 'الأربعاء';
      case 4:
        return 'الخميس';
      case 5:
        return 'الجمعة';
      default:
        return '';
    }
  }

  String get formattedDays {
    if (daysOfWeek.isEmpty || daysOfWeek.toSet().length >= 7) return 'يومياً';
    const order = [6, 7, 1, 2, 3, 4, 5];
    final ordered = order.where(daysOfWeek.contains).map(dayName).toList();
    return ordered.join(' - ');
  }

  Initiative copyWith({
    String? id,
    String? mosqueId,
    String? name,
    String? description,
    bool? isOpenEnded,
    DateTime? startDate,
    DateTime? endDate,
    bool clearStartDate = false,
    bool clearEndDate = false,
    List<int>? daysOfWeek,
    String? timingType,
    String? prayerName,
    String? prayerRelation,
    String? customStartTime,
    String? customEndTime,
    List<String>? sheikhIds,
    List<String>? halaqaIds,
    List<String>? studentIds,
    bool? enableAttendancePoints,
    int? presentPoints,
    int? latePoints,
    int? absentPoints,
    bool? isActive,
    DateTime? createdAt,
  }) =>
      Initiative(
        id: id ?? this.id,
        mosqueId: mosqueId ?? this.mosqueId,
        name: name ?? this.name,
        description: description ?? this.description,
        isOpenEnded: isOpenEnded ?? this.isOpenEnded,
        startDate: clearStartDate ? null : (startDate ?? this.startDate),
        endDate: clearEndDate ? null : (endDate ?? this.endDate),
        daysOfWeek: daysOfWeek ?? this.daysOfWeek,
        timingType: timingType ?? this.timingType,
        prayerName: prayerName ?? this.prayerName,
        prayerRelation: prayerRelation ?? this.prayerRelation,
        customStartTime: customStartTime ?? this.customStartTime,
        customEndTime: customEndTime ?? this.customEndTime,
        sheikhIds: sheikhIds ?? this.sheikhIds,
        halaqaIds: halaqaIds ?? this.halaqaIds,
        studentIds: studentIds ?? this.studentIds,
        enableAttendancePoints: enableAttendancePoints ?? this.enableAttendancePoints,
        presentPoints: presentPoints ?? this.presentPoints,
        latePoints: latePoints ?? this.latePoints,
        absentPoints: absentPoints ?? this.absentPoints,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
      );

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
  }

  static List<int> _parseDays(dynamic raw) {
    if (raw is! List) return allWeekdays;
    final parsed = raw.map((e) => int.tryParse(e.toString())).whereType<int>().toList();
    return parsed.isEmpty ? allWeekdays : parsed;
  }

  static int _parseNonNegativeInt(dynamic raw, int fallback) {
    final v = raw is int ? raw : int.tryParse(raw?.toString() ?? '');
    if (v == null) return fallback;
    return v < 0 ? 0 : v;
  }

  factory Initiative.fromJson(Map<String, dynamic> json) {
    return Initiative(
      id: json['id']?.toString() ?? '',
      mosqueId: json['mosque_id']?.toString() ?? json['mosqueId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      isOpenEnded: json['is_open_ended'] ?? json['isOpenEnded'] ?? true,
      startDate: tryParseWallClock(json['start_date'] ?? json['startDate']),
      endDate: tryParseWallClock(json['end_date'] ?? json['endDate']),
      daysOfWeek: _parseDays(json['days_of_week'] ?? json['daysOfWeek']),
      timingType: json['timing_type']?.toString() ?? json['timingType']?.toString() ?? 'prayer_linked',
      prayerName: json['prayer_name']?.toString() ?? json['prayerName']?.toString(),
      prayerRelation: json['prayer_relation']?.toString() ?? json['prayerRelation']?.toString() ?? 'at',
      customStartTime: json['custom_start_time']?.toString() ?? json['customStartTime']?.toString(),
      customEndTime: json['custom_end_time']?.toString() ?? json['customEndTime']?.toString(),
      sheikhIds: _parseStringList(json['sheikh_ids'] ?? json['sheikhIds']),
      halaqaIds: _parseStringList(json['halaqa_ids'] ?? json['halaqaIds']),
      studentIds: _parseStringList(json['student_ids'] ?? json['studentIds']),
      enableAttendancePoints:
          json['enable_attendance_points'] ?? json['enableAttendancePoints'] ?? false,
      presentPoints: _parseNonNegativeInt(json['present_points'] ?? json['presentPoints'], 5),
      latePoints: _parseNonNegativeInt(json['late_points'] ?? json['latePoints'], 2),
      absentPoints: _parseNonNegativeInt(json['absent_points'] ?? json['absentPoints'], 0),
      isActive: json['is_active'] ?? json['isActive'] ?? true,
      createdAt: parseWallClock(json['created_at'] ?? json['createdAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mosque_id': mosqueId,
        'name': name,
        'description': description,
        'is_open_ended': isOpenEnded,
        'start_date': startDate?.toIso8601String(),
        'end_date': endDate?.toIso8601String(),
        'days_of_week': daysOfWeek,
        'timing_type': timingType,
        'prayer_name': prayerName,
        'prayer_relation': prayerRelation,
        'custom_start_time': customStartTime,
        'custom_end_time': customEndTime,
        'sheikh_ids': sheikhIds,
        'halaqa_ids': halaqaIds,
        'student_ids': studentIds,
        'enable_attendance_points': enableAttendancePoints,
        'present_points': presentPoints,
        'late_points': latePoints,
        'absent_points': absentPoints,
        'is_active': isActive,
        'created_at': createdAt.toIso8601String(),
      };
}
