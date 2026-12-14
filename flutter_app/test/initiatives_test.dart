import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_app/data/datasources/datasources.dart';
import 'package:flutter_app/data/repositories/points_writer.dart';
import 'package:flutter_app/data/repositories/repositories.dart';
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/screens/admin/tabs/admin_initiatives_tab.dart';
import 'package:flutter_app/screens/student/tabs/student_attendance_tab.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/services/initiative_schedule.dart';
import 'package:flutter_app/services/points_ledger.dart';
import 'package:flutter_app/services/sync/scaled_sync_engine.dart';
import 'package:flutter_app/services/sync/scope_reconciler.dart';
import 'package:flutter_app/services/sync/sync_scope.dart';

class _FakeScaledRemote implements ScaledSyncRemote {
  ProbeResult probeResult;
  final List<(String, List<String>, String?)> fetchCalls = [];
  final Map<String, List<Map<String, dynamic>>> tableRows = {};

  _FakeScaledRemote(this.probeResult);

  @override
  Future<ProbeResult> probe(List<String> mosqueIds, String? since) async => probeResult;

  @override
  Future<List<Map<String, dynamic>>?> fetchTable(
    String table,
    List<String> mosqueIds, {
    String? since,
  }) async {
    fetchCalls.add((table, mosqueIds, since));
    return tableRows[table] ?? const [];
  }

  @override
  Future<List<Map<String, dynamic>>?> fetchMosqueRows(
    Iterable<String> ids, {
    String? since,
  }) async =>
      [for (final id in ids) {'id': id}];

  @override
  Future<List<Map<String, dynamic>>?> fetchMosqueCardRows(Iterable<String> ids) async =>
      [for (final id in ids) {'id': id}];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Initiative models & schedule', () {
    test('JSON round-trip preserves period, prayer link, points, and targets', () {
      final orig = Initiative(
        id: 'init-1',
        mosqueId: 'm1',
        name: 'مبادرة صلاة الفجر',
        description: 'حضور الفجر جماعة',
        isOpenEnded: false,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
        daysOfWeek: const [6, 7, 1, 2, 3, 4, 5],
        timingType: 'prayer_linked',
        prayerName: 'fajr',
        prayerRelation: 'at',
        sheikhIds: const ['sh1'],
        halaqaIds: const ['h1'],
        studentIds: const ['s2'],
        enableAttendancePoints: true,
        presentPoints: 10,
        latePoints: 4,
        absentPoints: 0,
        isActive: true,
        createdAt: DateTime(2026, 12, 1, 5, 0),
      );

      final parsed = Initiative.fromJson(orig.toJson());
      expect(parsed.id, 'init-1');
      expect(parsed.name, 'مبادرة صلاة الفجر');
      expect(parsed.isOpenEnded, isFalse);
      expect(parsed.startDate, DateTime(2026, 12, 1));
      expect(parsed.endDate, DateTime(2026, 12, 31));
      expect(parsed.timingType, 'prayer_linked');
      expect(parsed.prayerName, 'fajr');
      expect(parsed.enableAttendancePoints, isTrue);
      expect(parsed.presentPoints, 10);
      expect(parsed.latePoints, 4);
      expect(parsed.sheikhIds, ['sh1']);
      expect(parsed.halaqaIds, ['h1']);
      expect(parsed.studentIds, ['s2']);
    });

    test('InitiativeSchedule links to actual app prayer times and between-prayers window', () {
      final originalProvider = InitiativeSchedule.scheduleProvider;
      addTearDown(() => InitiativeSchedule.scheduleProvider = originalProvider);

      InitiativeSchedule.scheduleProvider = (date) => [
            {'name': 'الفجر', 'time': DateTime(date.year, date.month, date.day, 4, 50)},
            {'name': 'الظهر', 'time': DateTime(date.year, date.month, date.day, 12, 35)},
            {'name': 'العصر', 'time': DateTime(date.year, date.month, date.day, 15, 40)},
            {'name': 'المغرب', 'time': DateTime(date.year, date.month, date.day, 18, 10)},
            {'name': 'العشاء', 'time': DateTime(date.year, date.month, date.day, 19, 30)},
          ];

      final fajrInit = Initiative(
        id: 'init-f',
        mosqueId: 'm1',
        name: 'صلاة الفجر',
        timingType: 'prayer_linked',
        prayerName: 'fajr',
        prayerRelation: 'at',
        createdAt: DateTime(2026, 12, 1),
      );

      final day = DateTime(2026, 12, 5);
      final formatted = InitiativeSchedule.formatTiming(fajrInit, forDate: day);
      expect(formatted, contains('الفجر'));
      expect(formatted, contains('4:50 ص'));
      expect(formatted, contains('12:35 م'));

      // بين الفجر والظهر: الساعة 9 صباحاً تبقى ضمن النافذة
      expect(InitiativeSchedule.isWithinActiveWindow(fajrInit, DateTime(2026, 12, 5, 9, 0)), isTrue);
      // بعد الظهر خارج نافذة الفجر (لكن الرصد لا يُقفل)
      expect(InitiativeSchedule.isWithinActiveWindow(fajrInit, DateTime(2026, 12, 5, 13, 0)), isFalse);

      final customInit = Initiative(
        id: 'init-c',
        mosqueId: 'm1',
        name: 'مبادرة مخصصة',
        timingType: 'custom',
        customStartTime: '05:15',
        customEndTime: '06:30',
        createdAt: DateTime(2026, 12, 1),
      );
      expect(InitiativeSchedule.formatTiming(customInit, forDate: day), 'من 5:15 ص إلى 6:30 ص');
    });
  });

  group('InitiativesRepositoryImpl isolation, points, unrecorded, and rankings', () {
    late LocalStorageDataSource local;
    late OfflineSyncQueueManager queue;
    late AttendanceRepositoryImpl attendanceRepo;
    late InitiativesRepositoryImpl initiativesRepo;
    late CompetitionsRepositoryImpl competitionsRepo;

    setUp(() {
      local = LocalStorageDataSource();
      local.pointsLedgerComplete = true;
      queue = OfflineSyncQueueManager();
      attendanceRepo = AttendanceRepositoryImpl(local, queue);
      initiativesRepo = InitiativesRepositoryImpl(local, queue);
      competitionsRepo = CompetitionsRepositoryImpl(local, syncQueueManager: queue);

      local.mosques.add(Mosque(
        id: 'm1',
        name: 'جامع النور',
        city: 'دمشق',
        gender: 'male',
        accessCode: 'MSQ-1',
      ));
      local.halaqat.addAll([
        Halaqa(id: 'h1', mosqueId: 'm1', name: 'حلقة 1', daysOfWeek: const [6, 1, 3]),
        Halaqa(id: 'h2', mosqueId: 'm1', name: 'حلقة 2', daysOfWeek: const [6, 1, 3]),
      ]);
      local.students.addAll([
        Student(
          id: 's1',
          mosqueId: 'm1',
          halaqaId: 'h1',
          fullName: 'أحمد',
          gender: 'male',
          phone: '1',
          totalPoints: 0,
          code: 'STD-1',
        ),
        Student(
          id: 's2',
          mosqueId: 'm1',
          halaqaId: 'h2',
          fullName: 'بلال',
          gender: 'male',
          phone: '2',
          totalPoints: 0,
          code: 'STD-2',
        ),
      ]);
    });

    test('Same-day regular attendance and initiative attendance stay 100% isolated', () {
      final fajr = initiativesRepo.addInitiative(
        mosqueId: 'm1',
        name: 'صلاة الفجر',
        startDate: DateTime(2026, 12, 1),
        enableAttendancePoints: true,
        presentPoints: 5,
        latePoints: 2,
      );

      // نفس اليوم: حضور في الحلقة + غياب في الفجر (أو العكس)
      attendanceRepo.recordAttendance(
        studentId: 's1',
        halaqaId: 'h1',
        sessionDate: '2026-12-05',
        status: 'present',
        pointsEarned: 3,
      );
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-05',
        status: 'absent',
      );

      final regSummary = attendanceRepo.getStudentAttendanceSummary('s1');
      final initSummary = initiativesRepo.getStudentInitiativeSummary(
        's1',
        fajr.id,
        now: DateTime(2026, 12, 5),
      );

      expect(regSummary['present'], 1);
      expect(regSummary['absent'], 0);
      expect(initSummary['present'], 0);
      expect(initSummary['absent'], 1);
      expect(local.students.firstWhere((s) => s.id == 's1').totalPoints, 3);
    });

    test('Idempotent re-recording, clearing back to unrecorded, and PointsLedger invariant', () {
      final fajr = initiativesRepo.addInitiative(
        mosqueId: 'm1',
        name: 'صلاة الفجر',
        startDate: DateTime(2026, 12, 4),
        enableAttendancePoints: true,
        presentPoints: 6,
        latePoints: 3,
        absentPoints: 0,
      );

      // رصد حاضر مرتين لا يضاعف النقاط
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-05',
        status: 'present',
      );
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-05',
        status: 'present',
      );
      expect(local.students.firstWhere((s) => s.id == 's1').totalPoints, 6);

      // تغيير إلى متأخر يعدّل الحركة نفسها بالفرق
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-05',
        status: 'late',
      );
      expect(local.students.firstWhere((s) => s.id == 's1').totalPoints, 3);

      // إلغاء الرصد يُصفّر النقاط (لا يحذف سطر النقاط الثابت) ويعيد اليوم إلى «لم يرصد»
      initiativesRepo.clearInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-05',
      );
      expect(local.students.firstWhere((s) => s.id == 's1').totalPoints, 0);
      expect(
        local.pointsLogs.any((l) =>
            l.id == PointsLedger.initiativeAttendanceLogId(fajr.id, 's1', '2026-12-05') &&
            l.points == 0),
        isTrue,
      );
      final clearedSummary = initiativesRepo.getStudentInitiativeSummary(
        's1',
        fajr.id,
        now: DateTime(2026, 12, 5),
      );
      expect(clearedSummary['todayStatus'], 'unrecorded');
      expect(clearedSummary['unrecorded'], 2); // Dec 4 + Dec 5

      // إعادة الرصد حاضراً بعد الإلغاء تعمل فوراً بلا مانع
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-05',
        status: 'present',
      );
      expect(local.students.firstWhere((s) => s.id == 's1').totalPoints, 6);
      final balances = PointsLedger.balances(local.pointsLogs);
      expect(balances['s1'], local.students.firstWhere((s) => s.id == 's1').totalPoints);
    });

    test('Initiative ranks by attendance while general ranking includes initiative points', () {
      final fajr = initiativesRepo.addInitiative(
        mosqueId: 'm1',
        name: 'صلاة الفجر',
        startDate: DateTime(2026, 12, 1),
        enableAttendancePoints: true,
        presentPoints: 5,
        latePoints: 2,
      );

      // أحمد يحضر فجرين (+10 نقاط)
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-01',
        status: 'present',
      );
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's1',
        sessionDate: '2026-12-02',
        status: 'present',
      );

      // بلال يحضر فجراً واحداً (+5 نقاط) لكن لديه 50 نقطة إضافية من التسميع
      initiativesRepo.recordInitiativeAttendance(
        initiativeId: fajr.id,
        studentId: 's2',
        sessionDate: '2026-12-01',
        status: 'present',
      );
      PointsWriter(local, queue, null).apply(
        studentId: 's2',
        points: 50,
        reason: 'تسميع',
        category: 'memorization',
      );

      // الترتيب العام بالنقاط: بلال الأول (55)، أحمد الثاني (10 — نقاط المبادرة محسوبة!)
      final general = competitionsRepo.getRankings(mosqueId: 'm1', gender: 'male');
      expect((general[0]['student'] as Student).id, 's2');
      expect(general[0]['score'], 55);
      expect((general[1]['student'] as Student).id, 's1');
      expect(general[1]['score'], 10);

      // ترتيب المبادرة بالحضور: أحمد الأول (2 حضور)، بلال الثاني (1 حضور)
      final initRank = initiativesRepo.getInitiativeRankings(
        initiativeId: fajr.id,
        now: DateTime(2026, 12, 3),
      );
      expect((initRank[0]['student'] as Student).id, 's1');
      expect(initRank[0]['present'], 2);
      expect(initRank[0]['unrecorded'], 1); // Dec 3
      expect((initRank[1]['student'] as Student).id, 's2');
      expect(initRank[1]['present'], 1);
      expect(initRank[1]['unrecorded'], 2); // Dec 2 + Dec 3
    });
  });

  group('Pre-migration & scaled sync safety', () {
    test('ScaledSyncEngine skips optional initiative tables if server has not migrated yet', () async {
      final legacyServerKnown = {
        for (final t in kScopedSyncTables)
          if (!kOptionalScopedSyncTables.contains(t)) t,
        'mosques',
      };
      final remote = _FakeScaledRemote(
        ProbeResult(
          ProbeStatus.ok,
          SyncProbe(
            serverNow: '2026-12-05T10:00:00+00:00',
            changedTables: const {},
            tombstones: const [],
            tombstonesMore: false,
            knownTables: legacyServerKnown,
          ),
        ),
      );
      final store = MemorySyncCursorStore();
      final engine = ScaledSyncEngine(remote, store);
      const scope = SyncScope(dataMosqueIds: {'m1'});

      final outcome = await engine.pull(scope);
      expect(outcome.status, ScaledSyncStatus.ok);
      expect(outcome.result!.complete, isTrue);
      expect(remote.fetchCalls.any((c) => c.$1 == 'initiatives'), isFalse);
      expect(remote.fetchCalls.any((c) => c.$1 == 'initiative_attendance'), isFalse);

      // محلياً: ScopeReconciler لا يمسح المبادرات ما دامت غائبة عن الخادم القديم
      final ds = LocalStorageDataSource();
      ds.initiatives.add(Initiative(
        id: 'local-init',
        mosqueId: 'm1',
        name: 'محلية',
        createdAt: DateTime(2026, 12, 5),
      ));
      ScopeReconciler.reconcileBaseline(
        ds,
        scope,
        outcome.result!.rows,
        isPendingUpsert: (_, __) => false,
      );
      expect(ds.initiatives.length, 1);

      await engine.commit(outcome.result!);

      // بعد تطبيق initiatives.sql على الخادم: الجلب التزايدي يكتشف الجدولين فوراً ويجلبهما كاملين
      remote.fetchCalls.clear();
      remote.probeResult = ProbeResult(
        ProbeStatus.ok,
        SyncProbe(
          serverNow: '2026-12-05T10:05:00+00:00',
          changedTables: const {},
          tombstones: const [],
          tombstonesMore: false,
          knownTables: {...legacyServerKnown, 'initiatives', 'initiative_attendance'},
        ),
      );
      final second = await engine.pull(scope);
      expect(second.status, ScaledSyncStatus.ok);
      expect(second.result!.complete, isTrue);
      final fetchedInit = remote.fetchCalls.where((c) => c.$1 == 'initiatives').toList();
      expect(fetchedInit.length, 1);
      expect(fetchedInit.first.$3, isNull); // جلب كامل أول مرة
    });
  });

  group('Widget responsiveness & filtering', () {
    testWidgets('AdminInitiativesTab & StudentAttendanceTab render cleanly on narrow phone', (tester) async {
      final data = DataService();
      final ds = data.localDataSource;
      ds.mosques.clear();
      ds.halaqat.clear();
      ds.students.clear();
      ds.initiatives.clear();
      ds.initiativeAttendanceRecords.clear();
      ds.attendanceRecords.clear();
      ds.pointsLogs.clear();

      final mosque = Mosque(
        id: 'm-w1',
        name: 'جامع الفجر',
        city: 'دمشق',
        gender: 'male',
        accessCode: 'MSQ-W1',
      );
      final halaqa = Halaqa(id: 'h-w1', mosqueId: 'm-w1', name: 'حلقة النور');
      final student = Student(
        id: 's-w1',
        mosqueId: 'm-w1',
        halaqaId: 'h-w1',
        fullName: 'عمر خالد',
        gender: 'male',
        phone: '099',
        totalPoints: 0,
        code: 'STD-W1',
      );
      ds.mosques.add(mosque);
      ds.halaqat.add(halaqa);
      ds.students.add(student);

      data.addInitiative(mosqueId: 'm-w1', name: 'مبادرة صلاة الفجر');
      data.addInitiative(mosqueId: 'm-w1', name: 'مبادرة الجمعة المبكرة');

      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider<DataService>.value(
          value: data,
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: AdminInitiativesTab(
                  mosque: mosque,
                  sheikhs: const [],
                  halaqat: [halaqa],
                  allStudents: [student],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('مبادرة صلاة الفجر'), findsOneWidget);
      expect(find.text('مبادرة الجمعة المبكرة'), findsOneWidget);

      await tester.pumpWidget(
        ChangeNotifierProvider<DataService>.value(
          value: data,
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: StudentAttendanceTab(student: student, isDark: false),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('studentAttendanceFilterPill')), findsOneWidget);
      expect(find.text('لم يرصد'), findsWidgets);
    });
  });
}
