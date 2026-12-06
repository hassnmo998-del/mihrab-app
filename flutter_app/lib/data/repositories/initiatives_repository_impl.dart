import '../../domain/repositories/initiatives_repository.dart';
import '../../models/models.dart';
import '../../services/points_ledger.dart';
import '../datasources/local_storage_datasource.dart';
import '../datasources/offline_sync_queue_manager.dart';
import '../datasources/supabase_remote_datasource.dart';
import 'points_writer.dart';

/// تنفيذ [InitiativesRepository]: إدارة المبادرات، رصد حضورها المستقل،
/// ربط نقاطها بسجل النقاط العام بأمان، وحساب إحصائياتها وترتيبها بالحضور.
class InitiativesRepositoryImpl implements InitiativesRepository {
  final LocalStorageDataSource _localDataSource;
  final OfflineSyncQueueManager _syncQueueManager;
  final SupabaseRemoteDataSource? _remoteDataSource;

  PointsWriter get _points =>
      PointsWriter(_localDataSource, _syncQueueManager, _remoteDataSource);

  InitiativesRepositoryImpl(
    this._localDataSource,
    this._syncQueueManager, {
    SupabaseRemoteDataSource? remoteDataSource,
  }) : _remoteDataSource = remoteDataSource;

  static String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? _parseDateStr(String s) {
    final parts = s.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  @override
  List<Initiative> getInitiatives({
    String? mosqueId,
    String? sheikhId,
    bool activeOnly = false,
  }) {
    var list = _localDataSource.initiatives.toList();
    if (mosqueId != null && mosqueId.isNotEmpty && mosqueId != 'all') {
      list = list.where((i) => i.mosqueId == mosqueId).toList();
    }
    if (sheikhId != null && sheikhId.isNotEmpty) {
      list = list.where((i) => i.isSheikhAuthorized(sheikhId)).toList();
    }
    if (activeOnly) {
      list = list.where((i) => i.isActive).toList();
    }
    list.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return List.unmodifiable(list);
  }

  @override
  List<Initiative> getInitiativesForStudent(
    Student student, {
    bool activeOnly = false,
  }) {
    final all = getInitiatives(mosqueId: student.mosqueId, activeOnly: activeOnly);
    return List.unmodifiable(
      all.where((i) => i.isStudentIncluded(student)).toList(),
    );
  }

  @override
  Initiative? getInitiativeById(String id) {
    return _localDataSource.initiatives.where((i) => i.id == id).firstOrNull;
  }

  @override
  List<Student> getStudentsForInitiative(Initiative initiative) {
    final list = _localDataSource.students
        .where((s) => initiative.isStudentIncluded(s))
        .toList();
    list.sort((a, b) => a.fullName.compareTo(b.fullName));
    return List.unmodifiable(list);
  }

  @override
  Initiative addInitiative({
    required String mosqueId,
    required String name,
    String? description,
    bool isOpenEnded = true,
    DateTime? startDate,
    DateTime? endDate,
    List<int> daysOfWeek = Initiative.allWeekdays,
    String timingType = 'prayer_linked',
    String? prayerName = 'fajr',
    String prayerRelation = 'at',
    String? customStartTime,
    String? customEndTime,
    List<String> sheikhIds = const [],
    List<String> halaqaIds = const [],
    List<String> studentIds = const [],
    bool enableAttendancePoints = false,
    int presentPoints = 5,
    int latePoints = 2,
    int absentPoints = 0,
  }) {
    final now = DateTime.now();
    final initiative = Initiative(
      id: LocalStorageDataSource.genId('init'),
      mosqueId: mosqueId,
      name: name.trim(),
      description: description?.trim().isEmpty == true ? null : description?.trim(),
      isOpenEnded: isOpenEnded,
      startDate: startDate ?? DateTime(now.year, now.month, now.day),
      endDate: isOpenEnded ? null : endDate,
      daysOfWeek: daysOfWeek.isEmpty ? Initiative.allWeekdays : List<int>.from(daysOfWeek),
      timingType: timingType,
      prayerName: timingType == 'prayer_linked' ? (prayerName ?? 'fajr') : null,
      prayerRelation: prayerRelation,
      customStartTime: timingType == 'custom' ? customStartTime : null,
      customEndTime: timingType == 'custom' ? customEndTime : null,
      sheikhIds: List<String>.from(sheikhIds),
      halaqaIds: List<String>.from(halaqaIds),
      studentIds: List<String>.from(studentIds),
      enableAttendancePoints: enableAttendancePoints,
      presentPoints: presentPoints < 0 ? 0 : presentPoints,
      latePoints: latePoints < 0 ? 0 : latePoints,
      absentPoints: absentPoints < 0 ? 0 : absentPoints,
      isActive: true,
      createdAt: now,
    );

    _localDataSource.initiatives.insert(0, initiative);
    _localDataSource.saveToStorage();
    _syncQueueManager.queueSync(
      table: 'initiatives',
      action: 'upsert',
      data: initiative.toJson(),
      remoteDataSource: _remoteDataSource,
    );
    return initiative;
  }

  @override
  void updateInitiative(Initiative initiative) {
    final idx = _localDataSource.initiatives.indexWhere((i) => i.id == initiative.id);
    if (idx == -1) return;
    _localDataSource.initiatives[idx] = initiative;
    _localDataSource.saveToStorage();
    _syncQueueManager.queueSync(
      table: 'initiatives',
      action: 'upsert',
      data: initiative.toJson(),
      remoteDataSource: _remoteDataSource,
    );
  }

  @override
  void toggleInitiativeActive(String initiativeId, bool isActive) {
    final idx = _localDataSource.initiatives.indexWhere((i) => i.id == initiativeId);
    if (idx == -1) return;
    final updated = _localDataSource.initiatives[idx].copyWith(isActive: isActive);
    _localDataSource.initiatives[idx] = updated;
    _localDataSource.saveToStorage();
    _syncQueueManager.queueSync(
      table: 'initiatives',
      action: 'upsert',
      data: updated.toJson(),
      remoteDataSource: _remoteDataSource,
    );
  }

  @override
  void deleteInitiative(String initiativeId) {
    _localDataSource.recordDeletedId(initiativeId);
    final childIds = _localDataSource.initiativeAttendanceRecords
        .where((r) => r.initiativeId == initiativeId)
        .map((r) => r.id)
        .toList();
    for (final cid in childIds) {
      _localDataSource.recordDeletedId(cid);
    }
    _localDataSource.initiatives.removeWhere((i) => i.id == initiativeId);
    _localDataSource.initiativeAttendanceRecords
        .removeWhere((r) => r.initiativeId == initiativeId);
    _localDataSource.saveToStorage();
    _syncQueueManager.queueSync(
      table: 'initiatives',
      action: 'delete',
      data: {},
      id: initiativeId,
      remoteDataSource: _remoteDataSource,
    );
  }

  @override
  List<InitiativeAttendanceRecord> getInitiativeAttendanceForDate(
    String initiativeId,
    String sessionDate,
  ) {
    return _localDataSource.initiativeAttendanceRecords
        .where((r) =>
            r.initiativeId == initiativeId &&
            r.sessionDate == sessionDate &&
            r.status != 'unrecorded')
        .toList();
  }

  @override
  void recordInitiativeAttendance({
    required String initiativeId,
    required String studentId,
    required String sessionDate,
    required String status,
    String? recordedBy,
    String? notes,
  }) {
    final initiative = getInitiativeById(initiativeId);
    final student = _localDataSource.students.where((s) => s.id == studentId).firstOrNull;
    if (initiative == null || student == null) return;

    final points = status == 'unrecorded' ? 0 : initiative.pointsForStatus(status);
    final recordId =
        PointsLedger.initiativeAttendanceRecordId(initiativeId, studentId, sessionDate);

    final sameDay = _localDataSource.initiativeAttendanceRecords
        .where((r) =>
            r.initiativeId == initiativeId &&
            r.studentId == studentId &&
            r.sessionDate == sessionDate)
        .toList();
    final previousCreatedAt = sameDay.isNotEmpty ? sameDay.first.createdAt : DateTime.now();
    for (final old in sameDay) {
      _localDataSource.initiativeAttendanceRecords.remove(old);
      if (old.id != recordId) {
        _syncQueueManager.queueSync(
          table: 'initiative_attendance',
          action: 'delete',
          data: {},
          id: old.id,
          remoteDataSource: _remoteDataSource,
        );
      }
    }

    final record = InitiativeAttendanceRecord(
      id: recordId,
      mosqueId: initiative.mosqueId,
      initiativeId: initiativeId,
      studentId: studentId,
      halaqaId: student.halaqaId,
      sessionDate: sessionDate,
      status: status,
      pointsEarned: points,
      notes: notes,
      recordedBy: recordedBy,
      createdAt: previousCreatedAt,
    );
    _localDataSource.initiativeAttendanceRecords.insert(0, record);

    // نقاط حضور المبادرة: حركة ثابتة تُعدّل أو تُصفّر ولا تُحذف، وتدخل الترتيب العام والرصيد
    final logId =
        PointsLedger.initiativeAttendanceLogId(initiativeId, studentId, sessionDate);
    final hasEntry = _localDataSource.pointsLogs.any((l) => l.id == logId);
    if (points != 0 || hasEntry) {
      _points.apply(
        studentId: studentId,
        points: points,
        reason: PointsLedger.initiativeAttendanceReason(initiative.name, sessionDate, status),
        category: PointsLedger.initiativeAttendanceCategory,
        logId: logId,
      );
    }

    _localDataSource.saveToStorage();
    _syncQueueManager.queueSync(
      table: 'initiative_attendance',
      action: 'upsert',
      data: record.toJson(),
      remoteDataSource: _remoteDataSource,
    );
  }

  @override
  void clearInitiativeAttendance({
    required String initiativeId,
    required String studentId,
    required String sessionDate,
    String? recordedBy,
  }) {
    // نكتب حالة 'unrecorded' على نفس المعرّف الثابت بدل الحذف حتى لا يترك الحذف
    // شاهداً يمنع إعادة الرصد لاحقاً، وليتحدّث «لم يرصد» فورياً على بقية الأجهزة.
    recordInitiativeAttendance(
      initiativeId: initiativeId,
      studentId: studentId,
      sessionDate: sessionDate,
      status: 'unrecorded',
      recordedBy: recordedBy,
    );
  }

  /// يجمع الأيام المجدولة للمبادرة ضمن النطاق الفعّال حتى [upperBound] (بحد أقصى 90 يوماً
  /// للخلف للمبادرات المفتوحة بلا تاريخ بداية) لاكتشاف الأيام التي لم تُرصد صراحة.
  List<String> _scheduledDatesInRange(
    Initiative initiative, {
    DateTime? earliestRecorded,
    DateTime? rangeStart,
    DateTime? rangeEnd,
    required DateTime today,
  }) {
    final todayDay = DateTime(today.year, today.month, today.day);
    var effectiveEnd = todayDay;
    if (!initiative.isOpenEnded && initiative.endDate != null) {
      final initEnd = DateTime(
        initiative.endDate!.year,
        initiative.endDate!.month,
        initiative.endDate!.day,
      );
      if (initEnd.isBefore(effectiveEnd)) effectiveEnd = initEnd;
    }
    if (rangeEnd != null) {
      final re = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day);
      if (re.isBefore(effectiveEnd)) effectiveEnd = re;
    }

    DateTime effectiveStart;
    if (rangeStart != null) {
      effectiveStart = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
    } else if (initiative.startDate != null) {
      effectiveStart = DateTime(
        initiative.startDate!.year,
        initiative.startDate!.month,
        initiative.startDate!.day,
      );
    } else if (earliestRecorded != null) {
      effectiveStart = DateTime(
        earliestRecorded.year,
        earliestRecorded.month,
        earliestRecorded.day,
      );
    } else {
      effectiveStart = DateTime(
        initiative.createdAt.year,
        initiative.createdAt.month,
        initiative.createdAt.day,
      );
    }

    // للمبادرة المفتوحة بدون تحديد فترة، نعرض حتى آخر 90 يوماً على الأكثر (أو منذ أول رصد)
    if (rangeStart == null && initiative.isOpenEnded) {
      final floor = todayDay.subtract(const Duration(days: 90));
      if (effectiveStart.isBefore(floor)) {
        effectiveStart = (earliestRecorded != null && earliestRecorded.isAfter(floor))
            ? DateTime(earliestRecorded.year, earliestRecorded.month, earliestRecorded.day)
            : floor;
      }
    }

    if (effectiveStart.isAfter(effectiveEnd)) return const [];

    final dates = <String>[];
    for (var d = effectiveStart;
        !d.isAfter(effectiveEnd);
        d = DateTime(d.year, d.month, d.day + 1)) {
      if (initiative.isScheduledOn(d)) {
        dates.add(_formatDate(d));
      }
    }
    return dates;
  }

  @override
  Map<String, dynamic> getStudentInitiativeSummary(
    String studentId,
    String initiativeId, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final todayStr = _formatDate(current);
    final initiative = getInitiativeById(initiativeId);

    final allReal = _localDataSource.initiativeAttendanceRecords
        .where((r) =>
            r.studentId == studentId &&
            r.initiativeId == initiativeId &&
            r.status != 'unrecorded')
        .toList();
    allReal.sort((a, b) => b.sessionDate.compareTo(a.sessionDate));

    final byDate = <String, InitiativeAttendanceRecord>{
      for (final r in allReal) r.sessionDate: r,
    };

    int present = 0;
    int late = 0;
    int absent = 0;
    int excused = 0;
    for (final r in allReal) {
      if (r.status == 'present') {
        present++;
      } else if (r.status == 'late') {
        late++;
      } else if (r.status == 'absent') {
        absent++;
      } else if (r.status == 'excused') {
        excused++;
      }
    }

    DateTime? earliest;
    for (final r in allReal) {
      final parsed = _parseDateStr(r.sessionDate);
      if (parsed != null && (earliest == null || parsed.isBefore(earliest))) {
        earliest = parsed;
      }
    }

    final scheduledDates = initiative == null
        ? const <String>[]
        : _scheduledDatesInRange(
            initiative,
            earliestRecorded: earliest,
            today: current,
          );

    final timeline = <InitiativeAttendanceRecord>[...allReal];
    int unrecorded = 0;
    for (final dateStr in scheduledDates) {
      if (!byDate.containsKey(dateStr)) {
        unrecorded++;
        timeline.add(
          InitiativeAttendanceRecord(
            id: '',
            mosqueId: initiative?.mosqueId ?? '',
            initiativeId: initiativeId,
            studentId: studentId,
            sessionDate: dateStr,
            status: 'unrecorded',
          ),
        );
      }
    }
    timeline.sort((a, b) => b.sessionDate.compareTo(a.sessionDate));

    final recordedTotal = allReal.length;
    final weightedScore = present + late * 0.5;
    final rate = recordedTotal > 0
        ? (weightedScore / recordedTotal * 100).toStringAsFixed(1)
        : '0.0';

    final todayStatus = byDate[todayStr]?.status ?? 'unrecorded';
    final isScheduledToday = initiative?.isScheduledOn(current) ?? false;

    return {
      'records': allReal,
      'timeline': timeline,
      'total': recordedTotal,
      'scheduledTotal': scheduledDates.length,
      'present': present,
      'late': late,
      'absent': absent,
      'excused': excused,
      'unrecorded': unrecorded,
      'todayStatus': todayStatus,
      'isScheduledToday': isScheduledToday,
      'attendanceRate': rate,
      'weightedScore': weightedScore,
    };
  }

  @override
  List<Map<String, dynamic>> getInitiativeRankings({
    required String initiativeId,
    String? halaqaId,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? now,
  }) {
    final initiative = getInitiativeById(initiativeId);
    if (initiative == null) return const [];

    final current = now ?? DateTime.now();
    var students = getStudentsForInitiative(initiative).toList();
    if (halaqaId != null && halaqaId.isNotEmpty && halaqaId != 'all') {
      students = students.where((s) => s.halaqaId == halaqaId).toList();
    }

    final startStr = startDate != null ? _formatDate(startDate) : null;
    final endStr = endDate != null ? _formatDate(endDate) : null;

    final filteredRecs = _localDataSource.initiativeAttendanceRecords.where((r) {
      if (r.initiativeId != initiativeId || r.status == 'unrecorded') return false;
      if (startStr != null && r.sessionDate.compareTo(startStr) < 0) return false;
      if (endStr != null && r.sessionDate.compareTo(endStr) > 0) return false;
      return true;
    }).toList();

    final recsByStudent = <String, List<InitiativeAttendanceRecord>>{};
    DateTime? earliest;
    for (final r in filteredRecs) {
      recsByStudent.putIfAbsent(r.studentId, () => []).add(r);
      final parsed = _parseDateStr(r.sessionDate);
      if (parsed != null && (earliest == null || parsed.isBefore(earliest))) {
        earliest = parsed;
      }
    }

    final scheduledDates = _scheduledDatesInRange(
      initiative,
      earliestRecorded: earliest,
      rangeStart: startDate,
      rangeEnd: endDate,
      today: current,
    );
    final scheduledSet = scheduledDates.toSet();

    final mosque = _localDataSource.mosques
        .where((m) => m.id == initiative.mosqueId)
        .firstOrNull;
    final halaqaById = {for (final h in _localDataSource.halaqat) h.id: h.name};

    final rows = <Map<String, dynamic>>[];
    for (final student in students) {
      final recs = recsByStudent[student.id] ?? const [];
      int present = 0;
      int late = 0;
      int absent = 0;
      final recordedDates = <String>{};
      for (final r in recs) {
        recordedDates.add(r.sessionDate);
        if (r.status == 'present') {
          present++;
        } else if (r.status == 'late') {
          late++;
        } else if (r.status == 'absent') {
          absent++;
        }
      }
      final unrecorded = scheduledSet.where((d) => !recordedDates.contains(d)).length;
      final scoreUnits = present * 2 + late; // حاضر = 1.0، متأخر = 0.5

      rows.add({
        'student': student,
        'mosqueName': mosque?.name ?? 'المسجد',
        'halaqaName': halaqaById[student.halaqaId] ?? 'الحلقة',
        'present': present,
        'late': late,
        'absent': absent,
        'unrecorded': unrecorded,
        'scoreUnits': scoreUnits,
        'weightedScore': scoreUnits / 2.0,
        'score': present,
      });
    }

    rows.sort((a, b) {
      final byUnits = (b['scoreUnits'] as int).compareTo(a['scoreUnits'] as int);
      if (byUnits != 0) return byUnits;
      final byPresent = (b['present'] as int).compareTo(a['present'] as int);
      if (byPresent != 0) return byPresent;
      final byAbsent = (a['absent'] as int).compareTo(b['absent'] as int);
      if (byAbsent != 0) return byAbsent;
      return (a['student'] as Student).fullName.compareTo((b['student'] as Student).fullName);
    });

    for (int i = 0; i < rows.length; i++) {
      rows[i]['rank'] = i + 1;
    }

    return rows;
  }
}
