import 'dart:async';
import 'dart:convert';
import 'dart:math' show Random;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/access_code_generator.dart';
import '../data/datasources/datasources.dart';
import '../data/repositories/repositories.dart';
import '../models/models.dart';
import 'audio_upload_queue_manager.dart';
import 'lesson_recording_journal.dart';
import 'lesson_schedule.dart';
import 'sync/discover_search.dart';
import 'sync/scaled_sync_engine.dart';
import 'sync/scope_reconciler.dart';
import 'sync/sync_scope.dart';
import 'windows_audio_compressor.dart';

/// نتيجة محاولة دخول المشرف العام — تفصل بين "بيانات خاطئة" و"لا صلاحية"
/// و"تعذر الوصول للخادم" حتى تعرض الواجهة رسالة دقيقة لكل حالة.
enum SuperAdminLoginResult {
  success,
  invalidCredentials,
  notAuthorized,
  unavailable,
}

/// نتيجة فحص كود تسجيل مسجد — تفصل أسباب الفشل حتى يعرف المستخدم
/// ما إذا كان الكود خاطئاً أم مستخدماً أم أن الجهاز لم يصل للسحابة أصلاً.
enum RegistrationTokenCheck {
  valid,
  alreadyUsed,
  notFound,
  unreachable,
}

/// Central backwards-compatible Facade adapter extending [ChangeNotifier].
/// Delegates all storage, remote sync, and business calculations to modular
/// dedicated DataSources and Clean Architecture Repositories.
class DataService extends ChangeNotifier {
  static final DataService _instance = DataService._internal();
  factory DataService() => _instance;

  static const String supabaseUrl =
      SupabaseRemoteDataSource.defaultSupabaseUrl;
  static const String supabaseAnonKey =
      SupabaseRemoteDataSource.defaultSupabaseAnonKey;

  // Data Sources
  late final LocalStorageDataSource _localDataSource;
  late final SupabaseRemoteDataSource _remoteDataSource;
  late final OfflineSyncQueueManager _syncQueueManager;

  // Domain Repositories
  late final AuthSessionRepositoryImpl _authSessionRepo;
  late final MosquesRepositoryImpl _mosquesRepo;
  late final SheikhsRepositoryImpl _sheikhsRepo;
  late final HalaqatRepositoryImpl _halaqatRepo;
  late final StudentsRepositoryImpl _studentsRepo;
  late final AttendanceRepositoryImpl _attendanceRepo;
  late final RecitationRepositoryImpl _recitationRepo;
  late final RecitationTracksRepositoryImpl _tracksRepo;
  late final CoursesRepositoryImpl _coursesRepo;
  late final TripsRepositoryImpl _tripsRepo;
  late final RewardsRepositoryImpl _rewardsRepo;
  late final CompetitionsRepositoryImpl _competitionsRepo;
  late final CommunityEventsRepositoryImpl _eventsRepo;
  late final MessagesRepositoryImpl _messagesRepo;
  late final ExecutiveOverviewRepositoryImpl _overviewRepo;
  late final InitiativesRepositoryImpl _initiativesRepo;

  final AudioUploadQueueManager audioUploadQueue = AudioUploadQueueManager();

  DataService._internal() {
    _localDataSource = LocalStorageDataSource();
    _remoteDataSource = SupabaseRemoteDataSource();
    _syncQueueManager = OfflineSyncQueueManager();

    _authSessionRepo = AuthSessionRepositoryImpl(_localDataSource, remoteDataSource: _remoteDataSource);
    _mosquesRepo = MosquesRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _sheikhsRepo = SheikhsRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _halaqatRepo = HalaqatRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _studentsRepo = StudentsRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _attendanceRepo = AttendanceRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _recitationRepo = RecitationRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _tracksRepo = RecitationTracksRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _coursesRepo = CoursesRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _tripsRepo = TripsRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _rewardsRepo = RewardsRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _competitionsRepo = CompetitionsRepositoryImpl(
      _localDataSource,
      syncQueueManager: _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _eventsRepo = CommunityEventsRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _messagesRepo = MessagesRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );
    _overviewRepo = ExecutiveOverviewRepositoryImpl(
      _localDataSource,
      _recitationRepo,
    );
    _initiativesRepo = InitiativesRepositoryImpl(
      _localDataSource,
      _syncQueueManager,
      remoteDataSource: _remoteDataSource,
    );

    audioUploadQueue.setOnMediaUploadSuccess((eventId, mediaUrl, isVideo) {
      return isVideo ? setEventVideoUrl(eventId, mediaUrl) : setEventAudioUrl(eventId, mediaUrl);
    });
  }

  // ==========================================
  // Getters for Modular Architecture Components
  // ==========================================
  LocalStorageDataSource get localDataSource => _localDataSource;
  SupabaseRemoteDataSource get remoteDataSource => _remoteDataSource;
  OfflineSyncQueueManager get syncQueueManager => _syncQueueManager;

  AuthSessionRepositoryImpl get authSessionRepository => _authSessionRepo;
  MosquesRepositoryImpl get mosquesRepository => _mosquesRepo;
  SheikhsRepositoryImpl get sheikhsRepository => _sheikhsRepo;
  HalaqatRepositoryImpl get halaqatRepository => _halaqatRepo;
  StudentsRepositoryImpl get studentsRepository => _studentsRepo;
  AttendanceRepositoryImpl get attendanceRepository => _attendanceRepo;
  RecitationRepositoryImpl get recitationRepository => _recitationRepo;
  RecitationTracksRepositoryImpl get recitationTracksRepository => _tracksRepo;
  CoursesRepositoryImpl get coursesRepository => _coursesRepo;
  TripsRepositoryImpl get tripsRepository => _tripsRepo;
  RewardsRepositoryImpl get rewardsRepository => _rewardsRepo;
  CompetitionsRepositoryImpl get competitionsRepository => _competitionsRepo;
  CommunityEventsRepositoryImpl get communityEventsRepository => _eventsRepo;
  MessagesRepositoryImpl get messagesRepository => _messagesRepo;
  ExecutiveOverviewRepositoryImpl get executiveOverviewRepository => _overviewRepo;
  InitiativesRepositoryImpl get initiativesRepository => _initiativesRepo;

  // ==========================================
  // Client & State Accessors
  // ==========================================
  SupabaseClient? get supabase => _remoteDataSource.client;

  bool get isDarkMode => _localDataSource.isDarkMode;

  void toggleTheme() {
    setDarkMode(!_localDataSource.isDarkMode);
  }

  void setDarkMode(bool dark) {
    if (_localDataSource.isDarkMode == dark) return;
    _localDataSource.isDarkMode = dark;
    _localDataSource.saveThemeMode();
    notifyListeners();
  }

  String get appMode => _localDataSource.appMode;
  bool get hasCompletedOnboarding => _localDataSource.hasCompletedOnboarding;

  Future<void> setAppMode(String mode) async {
    await _localDataSource.saveAppMode(mode);
    notifyListeners();
  }

  Future<void> completeOnboarding(String mode) async {
    await _localDataSource.completeOnboarding(mode);
    notifyListeners();
  }

  Future<void> resetOnboarding() async {
    await _localDataSource.resetOnboarding();
    notifyListeners();
  }

  ActiveSession? get currentSession => _authSessionRepo.currentSession;
  List<ActiveSession> get savedSessions => _authSessionRepo.savedSessions;

  // ==========================================
  // Initialization & Cloud Sync
  // ==========================================
  Future<void> init() async {
    // 1. Instant cold-start load from local storage (0ms latency)
    // نُحمّل كافة البيانات المخزنة محلياً في الذاكرة بالتوازي بأقصى سرعة ممكنة
    await Future.wait([
      _localDataSource.loadAllFromStorage(),
      _restoreSavedDonations(),
      _syncQueueManager.loadQueue(),
      audioUploadQueue.init(),
      _remoteDataSource.initialize(),
    ]);

    // استعادة جلسة السوبر أدمن إذا كان الجهاز مصادقاً مسبقاً في الخلفية
    unawaited(restoreSuperAdminSessionIfNeeded());

    // تنظيف تلقائي: تصفير أي بث مباشر معلق بالخطأ عند بدء التطبيق
    for (var ev in _localDataSource.communityEvents) {
      if (ev.eventStatus == 'live') {
        ev.eventStatus = 'upcoming';
      }
    }

    // إخطار الواجهة بأن البيانات المحلية الأولية جاهزة فوراً للعرض دون أي تأخير
    notifyListeners();

    // درس كان يُسجَّل حين أُغلق التطبيق: يُختم ويدخل طابور الرفع
    unawaited(recoverUnfinishedRecording());

    // 2. إطلاق عمليات المزامنة السحابية في الخلفية بشكل صامت تماماً دون تعطيل فتح التطبيق
    unawaited(_startBackgroundSync());
  }

  /// إطلاق المزامنة السحابية والمؤقتات والاشتراكات في الخلفية بعد ظهور الواجهة
  Future<void> _startBackgroundSync() async {
    try {
      // تفريغ طابور العمليات العالقة في الخلفية
      unawaited(_syncQueueManager.processQueue(_remoteDataSource));

      // مزامنة كافة الجداول السحابية مع الكاش المحلي في الخلفية
      await syncWithSupabase();

      // تفعيل الاشتراك اللحظي في قاعدة البيانات للتحديثات المباشرة
      _realtimeWanted = true;
      startRealtimeSubscription();

      // مزامنة دورية خفيفة في الواجهة الأمامية فقط (تتوقف فور الانتقال للخلفية):
      // كل 3 إلى 3.5 دقائق بالنطاق لأن Realtime يغطي الإضافات والتعديلات لحظياً،
      // ودقيقة بالطريقة الكاملة، مع تراجع تدريجي عند التعثّر المتتالي.
      _autoSyncOn = true;
      _armAutoSync();

      // دروس «اكتشف» العامة (بالنطاق لا تصل مع مساجد الجهاز): جلب أولي بلا موقع
      unawaited(refreshDiscoverEvents());

      // رفع تلقائي إذا كانت قاعدة بيانات Supabase جديدة ولدينا بيانات محلية.
      // إذا أكّدت المزامنة بالنطاق للتو وجود مساجد على الخادم فلا داعي لطلب إضافي.
      final alreadyKnowRemoteHasMosques =
          _platformMosqueIds != null && _platformMosqueIds!.isNotEmpty;
      if (_localDataSource.mosques.isNotEmpty && !alreadyKnowRemoteHasMosques) {
        // سؤال خفيف «هل الجدول فارغ؟» بدل جلب كل المساجد مع كل فتح للتطبيق
        final remoteEmpty = await _remoteDataSource.isTableEmpty('mosques');
        if (remoteEmpty == true) {
          debugPrint('☁️ Supabase is connected but empty, auto-pushing local data...');
          await pushAllLocalToSupabase();
        }
      }
    } catch (e) {
      debugPrint('⚠️ Background sync initialization note: $e');
    }
  }

  /// رفع كافة البيانات المخزنة محلياً إلى سحابة Supabase فوراً
  Future<int> pushAllLocalToSupabase() async {
    final client = _remoteDataSource.client;
    if (client == null) return 0;
    int pushedCount = 0;

    try {
      for (final m in _localDataSource.mosques) {
        await _remoteDataSource.upsert('mosques', m.toJson());
        pushedCount++;
      }
      for (final s in _localDataSource.sheikhs) {
        await _remoteDataSource.upsert('sheikhs', s.toJson());
        pushedCount++;
      }
      for (final h in _localDataSource.halaqat) {
        await _remoteDataSource.upsert('halaqat', h.toJson());
        pushedCount++;
      }
      for (final st in _localDataSource.students) {
        await _remoteDataSource.upsert('students', st.toJson());
        pushedCount++;
      }
      for (final ev in _localDataSource.communityEvents) {
        await _remoteDataSource.upsert('community_events', ev.toJson());
        pushedCount++;
      }
      for (final mem in _localDataSource.memorizationRecords) {
        await _remoteDataSource.upsert('memorization_records', mem.toJson());
        pushedCount++;
      }
      for (final att in _localDataSource.attendanceRecords) {
        await _remoteDataSource.upsert('attendance', att.toJson());
        pushedCount++;
      }
      for (final msg in _localDataSource.messages) {
        await _remoteDataSource.upsert('messages', msg.toJson());
        pushedCount++;
      }
      for (final comp in _localDataSource.competitions) {
        await _remoteDataSource.upsert('competitions', comp.toJson());
        pushedCount++;
      }
      for (final course in _localDataSource.intensiveCourses) {
        await _remoteDataSource.upsert('intensive_courses', course.toJson());
        pushedCount++;
      }
      for (final trip in _localDataSource.trips) {
        await _remoteDataSource.upsert('trips', trip.toJson());
        pushedCount++;
      }
      for (final rew in _localDataSource.rewards) {
        await _remoteDataSource.upsert('rewards', rew.toJson());
        pushedCount++;
      }
      for (final rdm in _localDataSource.redemptions) {
        await _remoteDataSource.upsert('reward_redemptions', rdm.toJson());
        pushedCount++;
      }
      for (final track in _localDataSource.recitationTracks) {
        await _remoteDataSource.upsert('recitation_tracks', track.toJson());
        pushedCount++;
      }
      for (final srec in _localDataSource.subjectRecitationRecords) {
        await _remoteDataSource.upsert('subject_recitation_records', srec.toJson());
        pushedCount++;
      }
      for (final pts in _localDataSource.pointsLogs) {
        await _remoteDataSource.upsert('points_logs', pts.toJson());
        pushedCount++;
      }
      for (final eq in _localDataSource.eventQuestions) {
        await _remoteDataSource.upsert('event_questions', eq.toJson());
        pushedCount++;
      }
      for (final init in _localDataSource.initiatives) {
        await _remoteDataSource.upsert('initiatives', init.toJson());
        pushedCount++;
      }
      for (final iatt in _localDataSource.initiativeAttendanceRecords) {
        await _remoteDataSource.upsert('initiative_attendance', iatt.toJson());
        pushedCount++;
      }

      _syncQueueManager.clearQueue();
      await _syncQueueManager.saveQueue();
      debugPrint('☁️ Successfully pushed $pushedCount items to Supabase.');
    } catch (e) {
      debugPrint('⚠️ Error pushing local data to Supabase: $e');
    }
    return pushedCount;
  }

  // ==========================================
  // Supabase Realtime Synchronization Engine
  // ==========================================
  RealtimeChannel? _realtimeChannel;
  Timer? _autoSyncTimer;

  bool _realtimeWanted = false;
  String? _realtimeKey;

  /// مفتاح الاشتراك المطلوب الآن: القديم لكل المساجد، أو مفتاح نطاق الجهاز.
  String get _desiredRealtimeKey {
    if (!_scaledActive) return 'legacy';
    final scope = _scaledScope;
    if (scope == null || scope.isEmpty) return 'scaled-empty';
    return 'scaled:${scope.key}';
  }

  /// Starts listening to Supabase Postgres Realtime changes.
  ///
  /// بالمزامنة القديمة: كل جداول المنصة لكل الأجهزة. بالمزامنة بالنطاق: كل جدول
  /// بمرشّح على مساجد الجهاز وحدها، فلا يصل إليه تغيير مسجد آخر. (أحداث الحذف لا
  /// تُرشَّح في Realtime، وشواهد الحذف في المزامنة الدورية تغطيها.)
  void startRealtimeSubscription() {
    final client = _remoteDataSource.client;
    if (client == null || !_isForeground) return;

    try {
      _realtimeChannel?.unsubscribe();
      _realtimeChannel = null;
      final key = _desiredRealtimeKey;
      _realtimeKey = key;

      if (key == 'legacy') {
        _realtimeChannel = client.channel('public:db-realtime-sync')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            callback: (PostgresChangePayload payload) => _handleRealtimePayload(payload),
          )
          .subscribe();
        debugPrint('📡 Supabase Realtime channel active for instantaneous multi-device sync.');
      } else if (key != 'scaled-empty') {
        final ids = (_scaledScope!.dataMosqueIds.toList()..sort());
        var channel = client.channel('scoped:${key.hashCode}');
        for (final table in ['mosques', ...kScopedSyncTables]) {
          channel = channel.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.inFilter,
              column: table == 'mosques' ? 'id' : 'mosque_id',
              value: ids,
            ),
            callback: (PostgresChangePayload payload) => _handleRealtimePayload(payload),
          );
        }
        _realtimeChannel = channel.subscribe();
        debugPrint('📡 Supabase Realtime scoped to ${ids.length} mosque(s).');
      }
    } catch (e) {
      debugPrint('⚠️ Realtime subscription setup note: $e');
    }
  }

  /// يعيد الاشتراك إذا تغيّر الوضع (انتقلنا إلى المزامنة بالنطاق) أو تغيّر النطاق.
  void _refreshRealtimeIfNeeded() {
    if (!_realtimeWanted || !_isForeground) return;
    if (_realtimeKey != _desiredRealtimeKey) startRealtimeSubscription();
  }

  /// Stops Realtime subscription and heartbeat timer when disposing
  void stopRealtimeSubscription() {
    _realtimeChannel?.unsubscribe();
    _realtimeChannel = null;
    _realtimeWanted = false;
    _realtimeKey = null;
    _autoSyncOn = false;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }

  /// المزامنة الدورية الاحتياطية في الواجهة الأمامية بالمزامنة بالنطاق:
  /// الاشتراك اللحظي (Realtime) يوصل الإضافات والتعديلات فوراً، وهذه الدورة
  /// شباك أمان لشواهد الحذف وأي حدث فائت (3 إلى 3.5 دقائق بدل 45 ثانية).
  static const int scaledSyncBaseSeconds = 180;
  static const int scaledSyncJitterSeconds = 31;

  /// المزامنة الدورية الاحتياطية بالطريقة الكاملة (إن لم تكن `scale_sync.sql` مطبّقة).
  static const int legacySyncBaseSeconds = 60;
  static const int legacySyncJitterSeconds = 16;

  /// سقف التراجع التدريجي عند تعثّر متتالٍ للخادم أو انقطاع الشبكة (10 دقائق).
  static const int maxSyncBackoffSeconds = 600;

  /// مدة الاحتفاظ بقائمة معرّفات المساجد لمعرفة حجم المنصة قبل إعادة السؤال.
  static const Duration platformSizeCacheTtl = Duration(hours: 6);

  bool _autoSyncOn = false;
  bool _isForeground = true;
  int _consecutiveSyncFailures = 0;
  DateTime? _lastSyncCompletedAt;
  final Random _syncRandom = Random();

  bool get isForeground => _isForeground;

  @visibleForTesting
  bool get isAutoSyncScheduled => _autoSyncTimer?.isActive ?? false;

  @visibleForTesting
  int get consecutiveSyncFailures => _consecutiveSyncFailures;

  /// يحسب مهلة المزامنة الدورية التالية بالثواني، مع تراجع تدريجي عند التعثّر المتتالي.
  @visibleForTesting
  static int computeAutoSyncSeconds({
    required bool scaled,
    required int consecutiveFailures,
    required int jitterOffset,
  }) {
    final base = scaled ? scaledSyncBaseSeconds : legacySyncBaseSeconds;
    final jitterRange = scaled ? scaledSyncJitterSeconds : legacySyncJitterSeconds;
    final multiplier = consecutiveFailures <= 0
        ? 1
        : (1 << consecutiveFailures.clamp(0, 3));
    final backedOff = (base * multiplier).clamp(base, maxSyncBackoffSeconds);
    final jitter = jitterRange > 0 ? jitterOffset.abs() % jitterRange : 0;
    return backedOff + jitter;
  }

  /// يوقف المؤقت الدوري واشتراك Realtime فور انتقال التطبيق إلى الخلفية أو تصغير
  /// نافذته (صفر طلبات في الخلفية)، ويعيدهما مع مزامنة فورية عند العودة.
  void setAppForeground(bool foreground) {
    if (_isForeground == foreground) return;
    _isForeground = foreground;
    if (!foreground) {
      _autoSyncTimer?.cancel();
      _autoSyncTimer = null;
      _realtimeChannel?.unsubscribe();
      _realtimeChannel = null;
      _realtimeKey = null;
      debugPrint('⏸️ App moved to background: paused periodic sync & Realtime.');
      return;
    }
    debugPrint('▶️ App returned to foreground: resuming sync & Realtime.');
    if (_realtimeWanted) {
      startRealtimeSubscription();
    }
    if (_autoSyncOn) {
      _consecutiveSyncFailures = 0;
      unawaited(syncWithSupabase());
    }
  }

  /// يزامن فقط إذا مرّ على آخر مزامنة ناجحة [minAge] على الأقل (مثل العودة من نافذة نظام عابرة).
  Future<void> syncIfStale(Duration minAge) async {
    final last = _lastSyncCompletedAt;
    if (last != null && DateTime.now().difference(last) < minAge) return;
    await syncWithSupabase();
  }

  /// يجدول المزامنة التالية ما دام التطبيق في الواجهة الأمامية فقط.
  /// بالنطاق: 3 دقائق + تشتيت حتى 30 ثانية (مع تراجع حتى 10 دقائق عند التعثّر)؛
  /// بالطريقة الكاملة: دقيقة واحدة + تشتيت.
  void _armAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    if (!_autoSyncOn || !_isForeground) return;
    final seconds = computeAutoSyncSeconds(
      scaled: _scaledActive || _scaledSupported == true,
      consecutiveFailures: _consecutiveSyncFailures,
      jitterOffset: _syncRandom.nextInt(1000),
    );
    _autoSyncTimer = Timer(Duration(seconds: seconds), () {
      syncWithSupabase();
    });
  }

  /// صف مسجد يصل من Realtime وهو ليس مسجد هذا الجهاز: يُحذف منه كل كود دخول (الحدث يحمل
  /// الصف كاملاً مهما كان الاشتراك).
  Map<String, dynamic> _scrubForeignMosqueRow(String table, Map<String, dynamic> row) {
    if (table != 'mosques' || !_scaledActive) return row;
    final own = _scaledScope?.ownMosqueIds ?? const <String>{};
    if (own.contains(row['id']?.toString())) return row;
    return Map<String, dynamic>.of(row)
      ..remove('access_code')
      ..remove('cashier_access_code')
      ..remove('women_access_code');
  }

  /// Dispatches realtime events (INSERT, UPDATE, DELETE) directly into local cache
  void _handleRealtimePayload(PostgresChangePayload payload) async {
    try {
      final table = payload.table;
      final eventType = payload.eventType;
      final newRecord = _scrubForeignMosqueRow(table, payload.newRecord);
      final oldRecord = payload.oldRecord;

      debugPrint('⚡ Realtime notification received: $eventType on table $table');

      switch (table) {
        case 'mosques':
          if (eventType == PostgresChangeEvent.update || eventType == PostgresChangeEvent.insert) {
            // Merge donation settings: prefer local values if remote doesn't carry them
            final remoteM = Mosque.fromJson(newRecord);
            final localIdx = _localDataSource.mosques.indexWhere((m) => m.id == remoteM.id);
            final localM = localIdx != -1 ? _localDataSource.mosques[localIdx] : null;
            final merged = localM == null
                ? remoteM
                : remoteM.copyWith(
                    isDonationEnabled: remoteM.hasActiveDonation
                        ? remoteM.isDonationEnabled
                        : (localM.hasActiveDonation ? localM.isDonationEnabled : remoteM.isDonationEnabled),
                    donationAccountName: (remoteM.donationAccountName?.isNotEmpty ?? false)
                        ? remoteM.donationAccountName
                        : localM.donationAccountName,
                    donationAccountNumber: (remoteM.donationAccountNumber?.isNotEmpty ?? false)
                        ? remoteM.donationAccountNumber
                        : localM.donationAccountNumber,
                    donationDescription: (remoteM.donationDescription?.isNotEmpty ?? false)
                        ? remoteM.donationDescription
                        : localM.donationDescription,
                    donationImageUrl: (remoteM.donationImageUrl?.isNotEmpty ?? false)
                        ? remoteM.donationImageUrl
                        : localM.donationImageUrl,
                  );
            if (localIdx != -1) {
              _localDataSource.mosques[localIdx] = merged;
            } else if (eventType == PostgresChangeEvent.insert) {
              _localDataSource.mosques.insert(0, merged);
            }
          } else {
            _applyRealtimeChange<Mosque>(
              list: _localDataSource.mosques,
              eventType: eventType,
              oldRecord: oldRecord,
              newRecord: newRecord,
              getId: (m) => m.id,
              fromJson: (json) => Mosque.fromJson(json),
              table: 'mosques',
            );
          }
          break;

        case 'sheikhs':
          _applyRealtimeChange<Sheikh>(
            list: _localDataSource.sheikhs,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (s) => s.id,
            fromJson: (json) => Sheikh.fromJson(json),
            table: 'sheikhs',
          );
          break;
        case 'halaqat':
          _applyRealtimeChange<Halaqa>(
            list: _localDataSource.halaqat,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (h) => h.id,
            fromJson: (json) => Halaqa.fromJson(json),
            table: 'halaqat',
          );
          break;
        case 'students':
          _applyRealtimeChange<Student>(
            list: _localDataSource.students,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (s) => s.id,
            fromJson: (json) => Student.fromJson(json),
            table: 'students',
          );
          break;
        case 'community_events':
          if (newRecord['event_type'] == 'system_donation_config') {
            _applyDonationConfigFromRecord(newRecord);
          }
          _applyRealtimeChange<CommunityEvent>(
            list: _localDataSource.communityEvents,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (e) => e.id,
            fromJson: (json) => CommunityEvent.fromJson(json),
            table: 'community_events',
          );
          break;
        case 'memorization_records':
          _applyRealtimeChange<MemorizationRecord>(
            list: _localDataSource.memorizationRecords,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (m) => m.id,
            fromJson: (json) => MemorizationRecord.fromJson(json),
            table: 'memorization_records',
          );
          break;
        case 'attendance':
          _applyRealtimeChange<AttendanceRecord>(
            list: _localDataSource.attendanceRecords,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (a) => a.id,
            fromJson: (json) => AttendanceRecord.fromJson(json),
            table: 'attendance',
          );
          break;
        case 'messages':
          _applyRealtimeChange<AppMessage>(
            list: _localDataSource.messages,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (m) => m.id,
            fromJson: (json) => AppMessage.fromJson(json),
            table: 'messages',
          );
          break;
        case 'competitions':
          _applyRealtimeChange<Competition>(
            list: _localDataSource.competitions,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (c) => c.id,
            fromJson: (json) => Competition.fromJson(json),
            table: 'competitions',
          );
          break;
        case 'intensive_courses':
          _applyRealtimeChange<IntensiveCourse>(
            list: _localDataSource.intensiveCourses,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (c) => c.id,
            fromJson: (json) => IntensiveCourse.fromJson(json),
            table: 'intensive_courses',
          );
          break;
        case 'trips':
          _applyRealtimeChange<Trip>(
            list: _localDataSource.trips,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (t) => t.id,
            fromJson: (json) => Trip.fromJson(json),
            table: 'trips',
          );
          break;
        case 'rewards':
          _applyRealtimeChange<Reward>(
            list: _localDataSource.rewards,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (r) => r.id,
            fromJson: (json) => Reward.fromJson(json),
            table: 'rewards',
          );
          break;
        case 'reward_redemptions':
          _applyRealtimeChange<RewardRedemption>(
            list: _localDataSource.redemptions,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (r) => r.id,
            fromJson: (json) => RewardRedemption.fromJson(json),
            table: 'reward_redemptions',
          );
          break;
        case 'recitation_tracks':
          _applyRealtimeChange<RecitationTrack>(
            list: _localDataSource.recitationTracks,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (t) => t.id,
            fromJson: (json) => RecitationTrack.fromJson(json),
            table: 'recitation_tracks',
          );
          break;
        case 'subject_recitation_records':
          _applyRealtimeChange<SubjectRecitationRecord>(
            list: _localDataSource.subjectRecitationRecords,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (s) => s.id,
            fromJson: (json) => SubjectRecitationRecord.fromJson(json),
            table: 'subject_recitation_records',
          );
          break;
        case 'points_logs':
          _applyRealtimeChange<PointsLog>(
            list: _localDataSource.pointsLogs,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (p) => p.id,
            fromJson: (json) => PointsLog.fromJson(json),
            table: 'points_logs',
          );
          break;
        case 'event_questions':
          _applyRealtimeChange<EventQuestion>(
            list: _localDataSource.eventQuestions,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (q) => q.id,
            fromJson: (json) => EventQuestion.fromJson(json),
            table: 'event_questions',
          );
          break;
        case 'initiatives':
          _applyRealtimeChange<Initiative>(
            list: _localDataSource.initiatives,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (i) => i.id,
            fromJson: (json) => Initiative.fromJson(json),
            table: 'initiatives',
          );
          break;
        case 'initiative_attendance':
          _applyRealtimeChange<InitiativeAttendanceRecord>(
            list: _localDataSource.initiativeAttendanceRecords,
            eventType: eventType,
            oldRecord: oldRecord,
            newRecord: newRecord,
            getId: (r) => r.id,
            fromJson: (json) => InitiativeAttendanceRecord.fromJson(json),
            table: 'initiative_attendance',
          );
          break;
        case 'registration_tokens':
          await syncRegistrationTokens();
          break;
      }

      if (table == 'students' || table == 'points_logs') {
        _localDataSource.recomputePointBalances();
      }
      await _localDataSource.saveToStorage();
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Error processing realtime event: $e');
    }
  }

  // ==========================================
  // Tombstone Deletion Tracking
  // ==========================================
  final Map<String, DateTime> _recentlyDeletedIds = {};

  bool isRecentlyDeleted(String id) {
    _cleanupExpiredTombstones();
    return _recentlyDeletedIds.containsKey(id) || _localDataSource.isEntityDeleted(id);
  }

  void recordDeletedId(String id) {
    if (id.isEmpty) return;
    _recentlyDeletedIds[id] = DateTime.now();
    _localDataSource.recordDeletedId(id);
  }

  void _cleanupExpiredTombstones() {
    final now = DateTime.now();
    _recentlyDeletedIds.removeWhere((_, time) => now.difference(time).inMinutes > 60);
  }

  void validateActiveSessions() {
    _authSessionRepo.validateActiveSessions();
    notifyListeners();
  }

  void _applyRealtimeChange<T>({
    required List<T> list,
    required PostgresChangeEvent eventType,
    required Map<String, dynamic> oldRecord,
    required Map<String, dynamic> newRecord,
    required String Function(T) getId,
    required T Function(Map<String, dynamic>) fromJson,
    String? table,
  }) {
    if (eventType == PostgresChangeEvent.delete) {
      final id = (oldRecord['id'] ?? newRecord['id'])?.toString();
      if (id != null && id.isNotEmpty) {
        recordDeletedId(id);
        list.removeWhere((item) => getId(item) == id);

        // تطهير التبعيات محلياً على بقية الأجهزة عند استلام حدث حذف
        if (table == 'mosques') {
          _localDataSource.sheikhs.removeWhere((s) => s.mosqueId == id);
          _localDataSource.halaqat.removeWhere((h) => h.mosqueId == id);
          _localDataSource.students.removeWhere((st) => st.mosqueId == id);
          _localDataSource.initiatives.removeWhere((i) => i.mosqueId == id);
          _localDataSource.initiativeAttendanceRecords.removeWhere((a) => a.mosqueId == id);
        } else if (table == 'sheikhs') {
          for (var h in _localDataSource.halaqat) {
            if (h.sheikhId == id) h.sheikhId = null;
            h.coSheikhIds = h.coSheikhIds.where((cId) => cId != id).toList();
          }
        } else if (table == 'halaqat') {
          _localDataSource.students.removeWhere((st) => st.halaqaId == id);
        } else if (table == 'students') {
          _localDataSource.pointsLogs.removeWhere((p) => p.studentId == id);
          _localDataSource.memorizationRecords.removeWhere((m) => m.studentId == id);
          _localDataSource.attendanceRecords.removeWhere((a) => a.studentId == id);
          _localDataSource.initiativeAttendanceRecords.removeWhere((a) => a.studentId == id);
          _localDataSource.messages.removeWhere((m) => m.studentId == id);
        } else if (table == 'community_events') {
          _localDataSource.eventQuestions.removeWhere((q) => q.eventId == id);
        } else if (table == 'initiatives') {
          _localDataSource.initiativeAttendanceRecords.removeWhere((a) => a.initiativeId == id);
        }

        _authSessionRepo.validateActiveSessions();
      } else if (table != null && table.isNotEmpty) {
        // خط دفاع احتياطي فوري: إذا لم ترسل سوبابيز المعرف القديم أثناء الحذف (بسبب سياسات RLS أو هوية النسخ)
        // نقوم فوراً بإطلاق مزامنة لحظية مستهدفة لهذا الجدول لتطهير السجلات المحذوفة دون تأخير
        syncTable(table);
      }
    } else if (eventType == PostgresChangeEvent.insert) {
      final newItem = fromJson(newRecord);
      final newId = getId(newItem);
      if (isRecentlyDeleted(newId) || (table != null && _syncQueueManager.isPendingDelete(table, newId))) {
        if (table != null) {
          _remoteDataSource.delete(table, matchingColumn: 'id', matchingValue: newId).catchError((_) {});
        }
        return;
      }
      // تعديل محلي لهذا السجل ما زال ينتظر الرفع: هو الأحدث، وصدى نسخة أقدم لا يعيده
      if (table != null && _syncQueueManager.isPendingUpsert(table, newId)) return;
      final existingIndex = list.indexWhere((item) => getId(item) == newId);
      if (existingIndex != -1) {
        list[existingIndex] = newItem;
      } else {
        list.insert(0, newItem);
      }
    } else if (eventType == PostgresChangeEvent.update) {
      final updatedItem = fromJson(newRecord);
      final updatedId = getId(updatedItem);
      if (isRecentlyDeleted(updatedId) || (table != null && _syncQueueManager.isPendingDelete(table, updatedId))) {
        if (table != null) {
          _remoteDataSource.delete(table, matchingColumn: 'id', matchingValue: updatedId).catchError((_) {});
        }
        return;
      }
      if (table != null && _syncQueueManager.isPendingUpsert(table, updatedId)) return;
      final existingIndex = list.indexWhere((item) => getId(item) == updatedId);
      if (existingIndex != -1) {
        list[existingIndex] = updatedItem;
      }
    }
  }

  /// دمج ذكي غير تدميري يضمن تحديث البيانات السحابية مع الحفاظ المطلق على البيانات المنشأة دون اتصال
  void _syncCollection<T>({
    required List<T> list,
    required List<Map<String, dynamic>> remoteData,
    required String table,
    required String Function(T) getId,
    required T Function(Map<String, dynamic>) fromJson,
    T Function(T local, T remote)? onMerge,
  }) {
    final remoteMap = <String, Map<String, dynamic>>{};
    for (var item in remoteData) {
      final id = item['id']?.toString() ?? '';
      if (id.isNotEmpty) remoteMap[id] = item;
    }

    // 1. تحديث أو إضافة السجلات الواردة من السيرفر
    for (var entry in remoteMap.entries) {
      final id = entry.key;
      if (isRecentlyDeleted(id) || _syncQueueManager.isPendingDelete(table, id) || _localDataSource.isEntityDeleted(id)) {
        // فرض الحذف السحابي فوراً لمنع عودة السجلات المحذوفة محلياً
        _remoteDataSource.delete(table, matchingColumn: 'id', matchingValue: id).catchError((_) {});
        continue;
      }
      final remoteItem = fromJson(entry.value);
      final localIdx = list.indexWhere((x) => getId(x) == id);
      if (localIdx != -1) {
        if (_syncQueueManager.isPendingUpsert(table, id)) {
          // الحفاظ على التعديل المحلي المعلق في الطابور
          continue;
        }
        if (onMerge != null) {
          list[localIdx] = onMerge(list[localIdx], remoteItem);
        } else {
          list[localIdx] = remoteItem;
        }
      } else {
        if (remoteItem is CommunityEvent && (remoteItem as CommunityEvent).eventType == 'system_donation_config') {
          _applyDonationConfigEvent(remoteItem as CommunityEvent);
        }
        list.add(remoteItem);
      }
    }

    // 2. حذف العناصر المحذوفة، مع الحفاظ الصارم على العناصر المنشأة محلياً المعلقة في الطابور
    list.removeWhere((item) {
      final id = getId(item);
      if (isRecentlyDeleted(id) || _syncQueueManager.isPendingDelete(table, id) || _localDataSource.isEntityDeleted(id)) {
        return true;
      }
      // بالمزامنة بالتزايد الغياب عن الرد لا يعني الحذف (الرد يحوي ما تغيّر فقط):
      // الحذف يأتي من شواهد الحذف وجلب النطاق الأساسي (ScopeReconciler)
      if (!_syncRemoveAbsent) return false;
      if (!remoteMap.containsKey(id)) {
        if (_syncQueueManager.isPendingUpsert(table, id)) {
          return false;
        }
        return true;
      }
      return false;
    });
  }


  bool _isSyncing = false;

  /// Cloud Synchronization with Supabase across all 17 collections
  Future<void> syncWithSupabase() async {
    if (_isSyncing) {
      // بالنطاق: طلب وصل أثناء مزامنة جارية (دخول بمسجد جديد، سحب للتحديث) يُنفَّذ فور
      // انتهائها بدل أن يضيع، وإلا انتظرت بيانات الجلسة الجديدة الدورة التالية.
      if (_scaledSupported == true) _syncAgain = true;
      return;
    }
    _isSyncing = true;
    // تسجيلات دروس تنتظر الرفع: تُحاوَل مع كل مزامنة (سحب للتحديث، عودة للتطبيق)
    audioUploadQueue.retryNow();
    try {
      // تفريغ طابور العمليات العالقة أولاً
      await _syncQueueManager.processQueue(_remoteDataSource);

      // بالنطاق وبالتزايد إن كانت ترقية الخادم مطبَّقة (ما يخص مساجد الجهاز وما
      // تغيّر وحده)، وإلا الطريقة الكاملة كما كانت.
      final scaled = await _tryScaledPull();
      final List<List<Map<String, dynamic>>?> results;
      if (scaled == null) {
        _syncRemoveAbsent = true;
        // جلب كافة الجداول الـ 17 بالتوازي عبر Future.wait بدلاً من الانتظار التسلسلي المرهق
        results = await Future.wait([
          _remoteDataSource.fetchMosquesForSync(),                     // 0
          _remoteDataSource.fetchTable('sheikhs'),                     // 1
          _remoteDataSource.fetchTable('halaqat'),                     // 2
          _remoteDataSource.fetchTable('students'),                    // 3
          _remoteDataSource.fetchTable('community_events'),            // 4
          _remoteDataSource.fetchTable('memorization_records'),        // 5
          _remoteDataSource.fetchTable('attendance'),                  // 6
          _remoteDataSource.fetchTable('messages'),                    // 7
          _remoteDataSource.fetchTable('competitions'),                // 8
          _remoteDataSource.fetchTable('intensive_courses'),           // 9
          _remoteDataSource.fetchTable('trips'),                       // 10
          _remoteDataSource.fetchTable('rewards'),                     // 11
          _remoteDataSource.fetchTable('reward_redemptions'),          // 12
          _remoteDataSource.fetchTable('recitation_tracks'),           // 13
          _remoteDataSource.fetchTable('subject_recitation_records'),  // 14
          _remoteDataSource.fetchTable('points_logs'),                 // 15
          _remoteDataSource.fetchTable('event_questions'),             // 16
          _remoteDataSource.fetchTable('initiatives'),                 // 17
          _remoteDataSource.fetchTable('initiative_attendance'),       // 18
        ]);
      } else if (scaled.skip) {
        // خطأ عابر في المزامنة بالنطاق: نترك هذه الدورة (كما لو انقطعت الشبكة) ولا
        // نقفز إلى الجلب الكامل الثقيل بسبب تعثّر لحظي.
        _consecutiveSyncFailures++;
        return;
      } else {
        _syncRemoveAbsent = false;
        results = scaled.toResultsList();
      }

      final remoteMosques = results[0];
      if (remoteMosques != null) {
        _syncCollection<Mosque>(
          list: _localDataSource.mosques,
          remoteData: remoteMosques,
          table: 'mosques',
          getId: (m) => m.id,
          fromJson: (json) => Mosque.fromJson(json),
          onMerge: (localM, remoteM) {
            return remoteM.copyWith(
              // Codes and branch links are preserved from the local copy when
              // the remote row does not carry them: the branch-isolation
              // columns may not exist yet on an un-migrated database, and losing
              // the link would let a parent mint a second women's branch.
              accessCode: remoteM.accessCode.isNotEmpty
                  ? remoteM.accessCode
                  : localM.accessCode,
              cashierAccessCode:
                  remoteM.cashierAccessCode ?? localM.cashierAccessCode,
              womenBranchId: remoteM.womenBranchId ?? localM.womenBranchId,
              parentMosqueId: remoteM.parentMosqueId ?? localM.parentMosqueId,
              isDonationEnabled: remoteM.hasActiveDonation
                  ? remoteM.isDonationEnabled
                  : (localM.hasActiveDonation ? localM.isDonationEnabled : remoteM.isDonationEnabled),
              donationAccountName: (remoteM.donationAccountName?.isNotEmpty ?? false)
                  ? remoteM.donationAccountName
                  : localM.donationAccountName,
              donationAccountNumber: (remoteM.donationAccountNumber?.isNotEmpty ?? false)
                  ? remoteM.donationAccountNumber
                  : localM.donationAccountNumber,
              donationDescription: (remoteM.donationDescription?.isNotEmpty ?? false)
                  ? remoteM.donationDescription
                  : localM.donationDescription,
              donationImageUrl: (remoteM.donationImageUrl?.isNotEmpty ?? false)
                  ? remoteM.donationImageUrl
                  : localM.donationImageUrl,
            );
          },
        );
      }

      final remoteSheikhs = results[1];
      if (remoteSheikhs != null) {
        _syncCollection<Sheikh>(
          list: _localDataSource.sheikhs,
          remoteData: remoteSheikhs,
          table: 'sheikhs',
          getId: (s) => s.id,
          fromJson: (json) => Sheikh.fromJson(json),
        );
      }

      final remoteHalaqat = results[2];
      if (remoteHalaqat != null) {
        _syncCollection<Halaqa>(
          list: _localDataSource.halaqat,
          remoteData: remoteHalaqat,
          table: 'halaqat',
          getId: (h) => h.id,
          fromJson: (json) => Halaqa.fromJson(json),
        );
      }

      final remoteStudents = results[3];
      if (remoteStudents != null) {
        _syncCollection<Student>(
          list: _localDataSource.students,
          remoteData: remoteStudents,
          table: 'students',
          getId: (s) => s.id,
          fromJson: (json) => Student.fromJson(json),
        );
      }

      final remoteEvents = results[4];
      if (remoteEvents != null) {
        _syncCollection<CommunityEvent>(
          list: _localDataSource.communityEvents,
          remoteData: remoteEvents,
          table: 'community_events',
          getId: (e) => e.id,
          fromJson: (json) => CommunityEvent.fromJson(json),
          onMerge: (localEv, remoteItem) {
            if (remoteItem.eventType == 'system_donation_config') {
              _applyDonationConfigEvent(remoteItem);
            }
            if ((remoteItem.audioRecordUrl == null || remoteItem.audioRecordUrl!.isEmpty) &&
                (localEv.audioRecordUrl != null && localEv.audioRecordUrl!.isNotEmpty)) {
              remoteItem.audioRecordUrl = localEv.audioRecordUrl;
            }
            if (localEv.distanceMeters != null) {
              remoteItem.distanceMeters = localEv.distanceMeters;
            }
            return remoteItem;
          },
        );
      }

      final remoteMem = results[5];
      if (remoteMem != null) {
        _syncCollection<MemorizationRecord>(
          list: _localDataSource.memorizationRecords,
          remoteData: remoteMem,
          table: 'memorization_records',
          getId: (m) => m.id,
          fromJson: (json) => MemorizationRecord.fromJson(json),
        );
      }

      final remoteAtt = results[6];
      if (remoteAtt != null) {
        _syncCollection<AttendanceRecord>(
          list: _localDataSource.attendanceRecords,
          remoteData: remoteAtt,
          table: 'attendance',
          getId: (a) => a.id,
          fromJson: (json) => AttendanceRecord.fromJson(json),
        );
      }

      final remoteMsgs = results[7];
      if (remoteMsgs != null) {
        _syncCollection<AppMessage>(
          list: _localDataSource.messages,
          remoteData: remoteMsgs,
          table: 'messages',
          getId: (m) => m.id,
          fromJson: (json) => AppMessage.fromJson(json),
        );
      }

      final remoteComps = results[8];
      if (remoteComps != null) {
        _syncCollection<Competition>(
          list: _localDataSource.competitions,
          remoteData: remoteComps,
          table: 'competitions',
          getId: (c) => c.id,
          fromJson: (json) => Competition.fromJson(json),
        );
      }

      final remoteCourses = results[9];
      if (remoteCourses != null) {
        _syncCollection<IntensiveCourse>(
          list: _localDataSource.intensiveCourses,
          remoteData: remoteCourses,
          table: 'intensive_courses',
          getId: (c) => c.id,
          fromJson: (json) => IntensiveCourse.fromJson(json),
        );
      }

      final remoteTrips = results[10];
      if (remoteTrips != null) {
        _syncCollection<Trip>(
          list: _localDataSource.trips,
          remoteData: remoteTrips,
          table: 'trips',
          getId: (t) => t.id,
          fromJson: (json) => Trip.fromJson(json),
        );
      }

      final remoteRewards = results[11];
      if (remoteRewards != null) {
        _syncCollection<Reward>(
          list: _localDataSource.rewards,
          remoteData: remoteRewards,
          table: 'rewards',
          getId: (r) => r.id,
          fromJson: (json) => Reward.fromJson(json),
        );
      }

      final remoteRedemptions = results[12];
      if (remoteRedemptions != null) {
        _syncCollection<RewardRedemption>(
          list: _localDataSource.redemptions,
          remoteData: remoteRedemptions,
          table: 'reward_redemptions',
          getId: (r) => r.id,
          fromJson: (json) => RewardRedemption.fromJson(json),
        );
      }

      final remoteTracks = results[13];
      if (remoteTracks != null) {
        _syncCollection<RecitationTrack>(
          list: _localDataSource.recitationTracks,
          remoteData: remoteTracks,
          table: 'recitation_tracks',
          getId: (t) => t.id,
          fromJson: (json) => RecitationTrack.fromJson(json),
        );
      }

      final remoteSubjectRec = results[14];
      if (remoteSubjectRec != null) {
        _syncCollection<SubjectRecitationRecord>(
          list: _localDataSource.subjectRecitationRecords,
          remoteData: remoteSubjectRec,
          table: 'subject_recitation_records',
          getId: (s) => s.id,
          fromJson: (json) => SubjectRecitationRecord.fromJson(json),
        );
      }

      final remotePoints = results[15];
      if (remotePoints != null) {
        _syncCollection<PointsLog>(
          list: _localDataSource.pointsLogs,
          remoteData: remotePoints,
          table: 'points_logs',
          getId: (p) => p.id,
          fromJson: (json) => PointsLog.fromJson(json),
        );
      }

      final remoteQuestions = results[16];
      if (remoteQuestions != null) {
        _syncCollection<EventQuestion>(
          list: _localDataSource.eventQuestions,
          remoteData: remoteQuestions,
          table: 'event_questions',
          getId: (q) => q.id,
          fromJson: (json) => EventQuestion.fromJson(json),
        );
      }

      final remoteInitiatives = results.length > 17 ? results[17] : null;
      if (remoteInitiatives != null) {
        _syncCollection<Initiative>(
          list: _localDataSource.initiatives,
          remoteData: remoteInitiatives,
          table: 'initiatives',
          getId: (i) => i.id,
          fromJson: (json) => Initiative.fromJson(json),
        );
      }

      final remoteInitiativeAtt = results.length > 18 ? results[18] : null;
      if (remoteInitiativeAtt != null) {
        _syncCollection<InitiativeAttendanceRecord>(
          list: _localDataSource.initiativeAttendanceRecords,
          remoteData: remoteInitiativeAtt,
          table: 'initiative_attendance',
          getId: (r) => r.id,
          fromJson: (json) => InitiativeAttendanceRecord.fromJson(json),
        );
      }

      // المحذوف سحابياً، وما خرج من نطاق الجهاز (قبل أي حساب مبني على القوائم)
      if (scaled != null) _applyScaledTail(scaled);

      // أكواد التسجيل جدول يكبر مع كل مسجد جديد: لا يحتاجه إلا جهاز المشرف العام.
      // (بالطريقة الكاملة تبقى كما كانت لكل الأجهزة.)
      if (scaled == null || _hasSuperAdminSession) await syncRegistrationTokens();

      // الرصيد يُشتق من سجل النقاط بعد كل دمج: عدّاد الرصيد القادم مع سجل الطالب قد
      // يكون كتبه جهاز بنسخة قديمة فوق حركات جهاز آخر
      if (remotePoints != null) _localDataSource.markPointsLedgerComplete();
      _localDataSource.recomputePointBalances();

      // التحقق من صلاحية الجلسات النشطة بعد تحديث البيانات
      _authSessionRepo.validateActiveSessions();

      await _localDataSource.saveToStorage();

      // المؤشر يتقدّم بعد أن حُفظ الدمج على القرص فقط: انقطاع بينهما يعني إعادة جلب آمنة
      if (scaled?.result != null) await _scaledEngine.commit(scaled!.result!);
      _refreshRealtimeIfNeeded();

      final succeeded = scaled != null || results.any((r) => r != null);
      if (succeeded) {
        _consecutiveSyncFailures = 0;
        _lastSyncCompletedAt = DateTime.now();
      } else {
        _consecutiveSyncFailures++;
      }

      notifyListeners();
    } catch (e) {
      _consecutiveSyncFailures++;
      debugPrint('⚠️ SyncWithSupabase exception: $e');
    } finally {
      _isSyncing = false;
      _armAutoSync();
      if (_syncAgain) {
        _syncAgain = false;
        unawaited(syncWithSupabase());
      }
    }
  }

  /// طلب مزامنة وصل والدورة الحالية جارية (انظر [syncWithSupabase]).
  bool _syncAgain = false;

  // ==========================================
  // المزامنة بالنطاق وبالتزايد
  // (lib/services/sync/ و supabase/migrations/scale_sync.sql)
  // ==========================================
  late final SupabaseScaledSyncRemote _scaledRemote =
      SupabaseScaledSyncRemote(_remoteDataSource);
  late final ScaledSyncEngine _scaledEngine =
      ScaledSyncEngine(_scaledRemote, PrefsSyncCursorStore());

  /// هل الدورة الأخيرة بالنطاق؟ (تحدد توقيت المؤقت ونوع اشتراك Realtime)
  bool _scaledActive = false;

  /// null = لم نعرف بعد، true = دالة الخادم موجودة، false = غير موجودة (نعيد الفحص بعد قليل).
  bool? _scaledSupported;
  DateTime? _scaledRecheckAt;
  SyncScope? _scaledScope;

  /// هل يُزال من الجهاز ما غاب عن رد الخادم؟ (صحيح بالجلب الكامل، خطأ بالتزايد)
  bool _syncRemoveAbsent = true;

  /// دروس «اكتشف» من مساجد أخرى ومساجدها: تبقى رغم خروجها من نطاق الجهاز.
  final Set<String> _discoverEventIds = {};
  final Set<String> _discoverMosqueIds = {};

  bool get _hasSuperAdminSession =>
      _localDataSource.savedSessions.any((s) => s.role == 'super_admin') ||
      _localDataSource.currentSession?.role == 'super_admin';

  /// ترتيب نتائج `syncWithSupabase` (مطابق لقائمة الجلب الكاملة أعلاه).
  static const List<String> _resultTableOrder = [
    'mosques',
    'sheikhs',
    'halaqat',
    'students',
    'community_events',
    'memorization_records',
    'attendance',
    'messages',
    'competitions',
    'intensive_courses',
    'trips',
    'rewards',
    'reward_redemptions',
    'recitation_tracks',
    'subject_recitation_records',
    'points_logs',
    'event_questions',
    'initiatives',
    'initiative_attendance',
  ];

  /// `null` = استعمل الجلب الكامل القديم. [_ScaledPull.skip] = تعثّر عابر، اترك الدورة.
  Future<_ScaledPull?> _tryScaledPull() async {
    if (_remoteDataSource.client == null) return null;

    final recheck = _scaledRecheckAt;
    if (_scaledSupported == false && recheck != null && DateTime.now().isBefore(recheck)) {
      _scaledActive = false;
      return null;
    }

    final sessions = [
      ..._localDataSource.savedSessions,
      if (_localDataSource.currentSession != null) _localDataSource.currentSession!,
    ];
    final scope = SyncScope.fromSessions(
      sessions: sessions,
      students: _localDataSource.students,
      sheikhs: _localDataSource.sheikhs,
      mosques: _localDataSource.mosques,
    );
    // جلسة لا نعرف مسجدها: لا نخمّن نطاقاً، فخطؤه يحذف بيانات المستخدم من جهازه
    if (scope == null) {
      _scaledActive = false;
      return null;
    }

    // المنصة صغيرة: كل المساجد (كما قبل المزامنة بالنطاق)، وإلا مساجد الجهاز وحدها.
    // مشرف عام وحده لا يحتاج بيانات (أرقامه من الخادم).
    var effective = scope;
    final superAdminOnly = scope.isEmpty && sessions.any((s) => s.role == 'super_admin');
    if (!superAdminOnly) {
      final sized = await _scopeForPlatformSize(scope);
      // لا نعرف حجم المنصة: لا نخمّن، فتضييق النطاق بالخطأ يمسح بيانات الجهاز
      if (sized == null) return _ScaledPull.skip(scope);
      effective = sized;
    }

    if (effective.isEmpty) {
      // مشرف عام، أو زائر على منصة كبيرة: لا بيانات مسجد. نتأكد فقط أن الخادم يدعم الأسلوب
      // الجديد، وإلا بقي الزائر على الجلب الكامل كما كان.
      if (_scaledSupported != true) {
        final probe = await _scaledRemote.probe(const [], null);
        if (probe.status == ProbeStatus.unsupported) return _markScaledUnsupported();
        if (probe.status != ProbeStatus.ok) return _ScaledPull.skip(effective);
        _scaledSupported = true;
      }
      _scaledActive = true;
      _scaledScope = effective;
      return _ScaledPull(effective, null);
    }

    final outcome = await _scaledEngine.pull(effective);
    switch (outcome.status) {
      case ScaledSyncStatus.unsupported:
        return _markScaledUnsupported();
      case ScaledSyncStatus.failed:
        return _ScaledPull.skip(effective);
      case ScaledSyncStatus.ok:
        _scaledSupported = true;
        _scaledActive = true;
        _scaledScope = effective;
        return _ScaledPull(effective, outcome.result);
    }
  }

  List<String>? _platformMosqueIds;
  DateTime? _platformMosqueIdsAt;
  bool _wholePlatform = false;

  /// يوسّع نطاق الجهاز إلى كل المنصة إن كانت صغيرة ([SyncScope.smallPlatformMosques])، فيرى
  /// الجهاز كل المساجد كما كان قبل المزامنة بالنطاق. يعيد `null` إن تعذّر معرفة الحجم
  /// ولا قيمة سابقة نعتمد عليها (تُترك الدورة).
  Future<SyncScope?> _scopeForPlatformSize(SyncScope own) async {
    final now = DateTime.now();
    var ids = _platformMosqueIds;
    final stale = _platformMosqueIdsAt == null ||
        now.difference(_platformMosqueIdsAt!) > platformSizeCacheTtl;
    if (ids == null || stale) {
      final fetched = await _scaledRemote.fetchMosqueIds(
        limit: SyncScope.smallPlatformKeepMosques + 1,
      );
      if (fetched != null) {
        ids = fetched;
        _platformMosqueIds = fetched;
        _platformMosqueIdsAt = now;
      } else if (ids == null) {
        return null;
      }
    }

    final scope = SyncScope.forPlatform(
      own: own,
      platformIds: ids,
      wasWholePlatform: _wholePlatform,
    );
    _wholePlatform = scope.wholePlatform;
    return scope;
  }

  _ScaledPull? _markScaledUnsupported() {
    _scaledSupported = false;
    _scaledActive = false;
    _scaledRecheckAt = DateTime.now().add(const Duration(minutes: 10));
    return null;
  }

  /// بعد دمج الصفوف: يحذف المحذوف سحابياً، وبعد جلب أساسي كامل يجعل الجهاز مطابقاً
  /// للسحابة ضمن نطاقه ويمسح ما خرج منه.
  void _applyScaledTail(_ScaledPull pull) {
    final r = pull.result;
    if (r == null) return;
    if (r.tombstones.isNotEmpty) {
      ScopeReconciler.applyTombstones(
        _localDataSource,
        r.tombstones,
        isPendingUpsert: _syncQueueManager.isPendingUpsert,
      );
    }
    if (r.baseline && r.complete) {
      ScopeReconciler.reconcileBaseline(
        _localDataSource,
        pull.scope,
        r.rows,
        isPendingUpsert: _syncQueueManager.isPendingUpsert,
        keepEventIds: {..._discoverEventIds, ..._searchEventIds},
        keepMosqueIds: {..._discoverMosqueIds, ..._searchMosqueIds},
      );
    }
  }

  /// يدمج دروساً من مساجد خارج نطاق الجهاز في النسخة المحلية، ويعيد معرّفاتها. مساجد
  /// الدروس غير الموجودة محلياً تُضاف إلى [foreignMosqueIds].
  Set<String> _mergeForeignEvents(
    List<Map<String, dynamic>> rows,
    SyncScope scope,
    Set<String> foreignMosqueIds,
  ) {
    final merged = <String>{};
    for (final row in rows) {
      final id = '${row['id']}';
      if (id.isEmpty || id == 'null') continue;
      if (isRecentlyDeleted(id) ||
          _syncQueueManager.isPendingDelete('community_events', id)) {
        continue;
      }
      final ev = CommunityEvent.fromJson(row);
      merged.add(id);
      if (!scope.contains(ev.mosqueId)) foreignMosqueIds.add(ev.mosqueId);

      final list = _localDataSource.communityEvents;
      final idx = list.indexWhere((e) => e.id == id);
      if (idx == -1) {
        list.add(ev);
      } else if (!_syncQueueManager.isPendingUpsert('community_events', id)) {
        final local = list[idx];
        if ((ev.audioRecordUrl == null || ev.audioRecordUrl!.isEmpty) &&
            (local.audioRecordUrl?.isNotEmpty ?? false)) {
          ev.audioRecordUrl = local.audioRecordUrl;
        }
        if (local.distanceMeters != null) ev.distanceMeters = local.distanceMeters;
        list[idx] = ev;
      }
    }
    return merged;
  }

  /// يدمج صفوف مساجد بأعمدة البطاقة العامة (بلا أكواد دخول). صف مسجد من نطاق الجهاز
  /// لا يُستبدل أبداً: هو الصف الكامل الذي تعتمد عليه الإدارة.
  void _mergeForeignMosques(List<Map<String, dynamic>> rows, SyncScope scope) {
    final list = _localDataSource.mosques;
    for (final r in rows) {
      final m = Mosque.fromJson(r);
      if (m.id.isEmpty || scope.allMosqueRowIds.contains(m.id)) continue;
      if (_syncQueueManager.isPendingUpsert('mosques', m.id)) continue;
      final idx = list.indexWhere((x) => x.id == m.id);
      if (idx == -1) {
        list.add(m);
      } else {
        list[idx] = m;
      }
    }
  }

  /// دروس «اكتشف» ومساجد التبرع القريبة من الزائر. بالنطاق لا تصل دروس المساجد
  /// الأخرى ولا صفوفها مع المزامنة، فتُجلب هنا بمربع حول الموقع (أو الأحدث دون موقع).
  /// لا أثر بالمزامنة الكاملة (كل شيء عندها أصلاً).
  Future<void> refreshDiscoverEvents({double? latitude, double? longitude}) async {
    if (_scaledSupported != true || _scaledScope?.wholePlatform == true) return;
    final rows = await _scaledRemote.fetchDiscoverEvents(
      latitude: latitude,
      longitude: longitude,
    );
    if (rows == null) return;

    final scope = _scaledScope ?? const SyncScope();
    final foreignMosqueIds = <String>{};
    final fetchedIds = _mergeForeignEvents(rows, scope, foreignMosqueIds);

    // مساجد هذه الدروس (للاسم والعنوان)، ومساجد قريبة فيها تبرع مفعّل لتبويب التبرع
    final cardRows = <Map<String, dynamic>>[];
    final knownMosques = {for (final m in _localDataSource.mosques) m.id};
    final missing = foreignMosqueIds.where((m) => !knownMosques.contains(m));
    final fetchedMosques = await _scaledRemote.fetchMosqueCardRows(missing);
    if (fetchedMosques != null) cardRows.addAll(fetchedMosques);
    if (latitude != null && longitude != null) {
      final donors = await _scaledRemote.fetchNearbyDonationMosques(
        latitude: latitude,
        longitude: longitude,
      );
      if (donors != null) {
        cardRows.addAll(donors);
        foreignMosqueIds.addAll(donors.map((d) => '${d['id']}'));
      }
    }
    _mergeForeignMosques(cardRows, scope);

    // دروس مساجد أخرى سبق جلبها ولم تعد في الرد (حُذفت أو أُوقفت): تُزال، إلا نتائج
    // بحث المستخدم الجارية
    _localDataSource.communityEvents.removeWhere((e) =>
        !scope.contains(e.mosqueId) &&
        !fetchedIds.contains(e.id) &&
        !_searchEventIds.contains(e.id) &&
        !_syncQueueManager.isPendingUpsert('community_events', e.id));
    _discoverEventIds
      ..clear()
      ..addAll(fetchedIds.where((id) => _localDataSource.communityEvents
          .any((e) => e.id == id && !scope.contains(e.mosqueId))));
    _discoverMosqueIds
      ..clear()
      ..addAll(foreignMosqueIds);

    await _localDataSource.saveToStorage();
    notifyListeners();
  }

  /// نتائج بحث «اكتشف» الجارية (دروس ومساجد من خارج نطاق الجهاز).
  final Set<String> _searchEventIds = {};
  final Set<String> _searchMosqueIds = {};

  /// يبحث في الخادم عن [query] (مسجد، مدينة، عنوان، عنوان درس، محاضِر) ويضم النتائج إلى
  /// النسخة المحلية فتعرضها الشاشات بقوائمها المعتادة. يعيد `false` إن تعذّر الخادم
  /// (فتبقى القوائم المحلية). بالمزامنة الكاملة لا حاجة للخادم: كل شيء محلي.
  Future<bool> searchDiscover(String query) async {
    if (!DiscoverSearch.isSearchable(query)) {
      clearDiscoverSearch();
      return true;
    }
    // منصة صغيرة: كل شيء في الجهاز والفلترة المحلية تكفي
    if (_scaledSupported != true || _scaledScope?.wholePlatform == true) return true;

    final result = await _scaledRemote.searchDiscover(query);
    if (result == null) return false;

    final scope = _scaledScope ?? const SyncScope();
    final foreign = <String>{};
    final eventIds = _mergeForeignEvents(result.events, scope, foreign);
    _mergeForeignMosques(result.mosques, scope);

    // نتائج بحث سابق غير مطابقة لهذا: تُسحب من الاحتفاظ (تذهب مع أول تنظيف)
    _searchEventIds
      ..clear()
      ..addAll(eventIds.where((id) => _localDataSource.communityEvents
          .any((e) => e.id == id && !scope.contains(e.mosqueId))));
    _searchMosqueIds
      ..clear()
      ..addAll({
        for (final m in result.mosques) '${m['id']}',
        ...foreign,
      }.where((id) => !scope.allMosqueRowIds.contains(id)));

    await _localDataSource.saveToStorage();
    notifyListeners();
    return true;
  }

  /// ينهي البحث: يزيل ما جاء به من دروس ومساجد خارج نطاق الجهاز (ولم يكن من دروس
  /// «اكتشف» القريبة)، فتعود القوائم إلى ما حول المستخدم.
  void clearDiscoverSearch() {
    if (_searchEventIds.isEmpty && _searchMosqueIds.isEmpty) return;
    final scope = _scaledScope ?? const SyncScope();
    _localDataSource.communityEvents.removeWhere((e) =>
        _searchEventIds.contains(e.id) &&
        !scope.contains(e.mosqueId) &&
        !_discoverEventIds.contains(e.id) &&
        !_syncQueueManager.isPendingUpsert('community_events', e.id));
    _localDataSource.mosques.removeWhere((m) =>
        _searchMosqueIds.contains(m.id) &&
        !scope.allMosqueRowIds.contains(m.id) &&
        !_discoverMosqueIds.contains(m.id) &&
        !_syncQueueManager.isPendingUpsert('mosques', m.id));
    _searchEventIds.clear();
    _searchMosqueIds.clear();
    unawaited(_localDataSource.saveToStorage());
    notifyListeners();
  }

  /// مزامنة فورية ومستهدفة لجدول محدد عند استلام أحداث الحذف أو التعديل لضمان الانعكاس اللحظي الفولاذي
  Future<void> syncTable(String table) async {
    // بالمزامنة بالنطاق جلب جدول كامل لكل المساجد ممنوع: الحذف تغطيه شواهد الحذف في
    // الدورة التالية، فنطلبها الآن بدل الجدول كله.
    if (_scaledActive) {
      unawaited(syncWithSupabase());
      return;
    }
    try {
      final remoteData = await _remoteDataSource.fetchTable(table);
      if (remoteData == null) return;

      switch (table) {
        case 'mosques':
          _syncCollection<Mosque>(
            list: _localDataSource.mosques,
            remoteData: remoteData,
            table: 'mosques',
            getId: (m) => m.id,
            fromJson: (json) => Mosque.fromJson(json),
            onMerge: (localM, remoteM) {
              return remoteM.copyWith(
                isDonationEnabled: remoteM.hasActiveDonation
                    ? remoteM.isDonationEnabled
                    : (localM.hasActiveDonation ? localM.isDonationEnabled : remoteM.isDonationEnabled),
                donationAccountName: (remoteM.donationAccountName?.isNotEmpty ?? false)
                    ? remoteM.donationAccountName
                    : localM.donationAccountName,
                donationAccountNumber: (remoteM.donationAccountNumber?.isNotEmpty ?? false)
                    ? remoteM.donationAccountNumber
                    : localM.donationAccountNumber,
                donationDescription: (remoteM.donationDescription?.isNotEmpty ?? false)
                    ? remoteM.donationDescription
                    : localM.donationDescription,
                donationImageUrl: (remoteM.donationImageUrl?.isNotEmpty ?? false)
                    ? remoteM.donationImageUrl
                    : localM.donationImageUrl,
              );
            },
          );
          final mosqueIds = _localDataSource.mosques.map((m) => m.id).toSet();
          _localDataSource.sheikhs.removeWhere((s) => !mosqueIds.contains(s.mosqueId));
          _localDataSource.halaqat.removeWhere((h) => !mosqueIds.contains(h.mosqueId));
          _localDataSource.students.removeWhere((st) => !mosqueIds.contains(st.mosqueId));
          break;

        case 'sheikhs':
          _syncCollection<Sheikh>(
            list: _localDataSource.sheikhs,
            remoteData: remoteData,
            table: 'sheikhs',
            getId: (s) => s.id,
            fromJson: (json) => Sheikh.fromJson(json),
          );
          final sheikhIds = _localDataSource.sheikhs.map((s) => s.id).toSet();
          for (var h in _localDataSource.halaqat) {
            if (h.sheikhId != null && !sheikhIds.contains(h.sheikhId)) {
              h.sheikhId = null;
            }
            h.coSheikhIds = h.coSheikhIds.where((id) => sheikhIds.contains(id)).toList();
          }
          break;

        case 'halaqat':
          _syncCollection<Halaqa>(
            list: _localDataSource.halaqat,
            remoteData: remoteData,
            table: 'halaqat',
            getId: (h) => h.id,
            fromJson: (json) => Halaqa.fromJson(json),
          );
          final halaqaIds = _localDataSource.halaqat.map((h) => h.id).toSet();
          _localDataSource.students.removeWhere((st) => st.halaqaId.isNotEmpty && !halaqaIds.contains(st.halaqaId));
          break;

        case 'students':
          _syncCollection<Student>(
            list: _localDataSource.students,
            remoteData: remoteData,
            table: 'students',
            getId: (s) => s.id,
            fromJson: (json) => Student.fromJson(json),
          );
          final studentIds = _localDataSource.students.map((st) => st.id).toSet();
          _localDataSource.pointsLogs.removeWhere((p) => !studentIds.contains(p.studentId));
          _localDataSource.memorizationRecords.removeWhere((m) => !studentIds.contains(m.studentId));
          _localDataSource.attendanceRecords.removeWhere((a) => !studentIds.contains(a.studentId));
          _localDataSource.initiativeAttendanceRecords.removeWhere((a) => !studentIds.contains(a.studentId));
          _localDataSource.messages.removeWhere((m) => !studentIds.contains(m.studentId));
          break;

        case 'community_events':
          _syncCollection<CommunityEvent>(
            list: _localDataSource.communityEvents,
            remoteData: remoteData,
            table: 'community_events',
            getId: (e) => e.id,
            fromJson: (json) => CommunityEvent.fromJson(json),
            onMerge: (localEv, remoteItem) {
              if (remoteItem.eventType == 'system_donation_config') {
                _applyDonationConfigEvent(remoteItem);
              }
              if ((remoteItem.audioRecordUrl == null || remoteItem.audioRecordUrl!.isEmpty) &&
                  (localEv.audioRecordUrl != null && localEv.audioRecordUrl!.isNotEmpty)) {
                remoteItem.audioRecordUrl = localEv.audioRecordUrl;
              }
              if (localEv.distanceMeters != null) {
                remoteItem.distanceMeters = localEv.distanceMeters;
              }
              return remoteItem;
            },
          );
          final eventIds = _localDataSource.communityEvents.map((e) => e.id).toSet();
          _localDataSource.eventQuestions.removeWhere((q) => !eventIds.contains(q.eventId));
          break;

        case 'memorization_records':
          _syncCollection<MemorizationRecord>(
            list: _localDataSource.memorizationRecords,
            remoteData: remoteData,
            table: 'memorization_records',
            getId: (m) => m.id,
            fromJson: (json) => MemorizationRecord.fromJson(json),
          );
          break;

        case 'attendance':
          _syncCollection<AttendanceRecord>(
            list: _localDataSource.attendanceRecords,
            remoteData: remoteData,
            table: 'attendance',
            getId: (a) => a.id,
            fromJson: (json) => AttendanceRecord.fromJson(json),
          );
          break;

        case 'messages':
          _syncCollection<AppMessage>(
            list: _localDataSource.messages,
            remoteData: remoteData,
            table: 'messages',
            getId: (m) => m.id,
            fromJson: (json) => AppMessage.fromJson(json),
          );
          break;

        case 'competitions':
          _syncCollection<Competition>(
            list: _localDataSource.competitions,
            remoteData: remoteData,
            table: 'competitions',
            getId: (c) => c.id,
            fromJson: (json) => Competition.fromJson(json),
          );
          break;

        case 'intensive_courses':
          _syncCollection<IntensiveCourse>(
            list: _localDataSource.intensiveCourses,
            remoteData: remoteData,
            table: 'intensive_courses',
            getId: (c) => c.id,
            fromJson: (json) => IntensiveCourse.fromJson(json),
          );
          break;

        case 'trips':
          _syncCollection<Trip>(
            list: _localDataSource.trips,
            remoteData: remoteData,
            table: 'trips',
            getId: (t) => t.id,
            fromJson: (json) => Trip.fromJson(json),
          );
          break;

        case 'rewards':
          _syncCollection<Reward>(
            list: _localDataSource.rewards,
            remoteData: remoteData,
            table: 'rewards',
            getId: (r) => r.id,
            fromJson: (json) => Reward.fromJson(json),
          );
          break;

        case 'reward_redemptions':
          _syncCollection<RewardRedemption>(
            list: _localDataSource.redemptions,
            remoteData: remoteData,
            table: 'reward_redemptions',
            getId: (r) => r.id,
            fromJson: (json) => RewardRedemption.fromJson(json),
          );
          break;

        case 'recitation_tracks':
          _syncCollection<RecitationTrack>(
            list: _localDataSource.recitationTracks,
            remoteData: remoteData,
            table: 'recitation_tracks',
            getId: (t) => t.id,
            fromJson: (json) => RecitationTrack.fromJson(json),
          );
          break;

        case 'subject_recitation_records':
          _syncCollection<SubjectRecitationRecord>(
            list: _localDataSource.subjectRecitationRecords,
            remoteData: remoteData,
            table: 'subject_recitation_records',
            getId: (s) => s.id,
            fromJson: (json) => SubjectRecitationRecord.fromJson(json),
          );
          break;

        case 'points_logs':
          _syncCollection<PointsLog>(
            list: _localDataSource.pointsLogs,
            remoteData: remoteData,
            table: 'points_logs',
            getId: (p) => p.id,
            fromJson: (json) => PointsLog.fromJson(json),
          );
          _localDataSource.markPointsLedgerComplete();
          break;

        case 'event_questions':
          _syncCollection<EventQuestion>(
            list: _localDataSource.eventQuestions,
            remoteData: remoteData,
            table: 'event_questions',
            getId: (q) => q.id,
            fromJson: (json) => EventQuestion.fromJson(json),
          );
          break;

        case 'initiatives':
          _syncCollection<Initiative>(
            list: _localDataSource.initiatives,
            remoteData: remoteData,
            table: 'initiatives',
            getId: (i) => i.id,
            fromJson: (json) => Initiative.fromJson(json),
          );
          final initIds = _localDataSource.initiatives.map((i) => i.id).toSet();
          _localDataSource.initiativeAttendanceRecords
              .removeWhere((a) => !initIds.contains(a.initiativeId));
          break;

        case 'initiative_attendance':
          _syncCollection<InitiativeAttendanceRecord>(
            list: _localDataSource.initiativeAttendanceRecords,
            remoteData: remoteData,
            table: 'initiative_attendance',
            getId: (r) => r.id,
            fromJson: (json) => InitiativeAttendanceRecord.fromJson(json),
          );
          break;
      }

      if (table == 'students' || table == 'points_logs') {
        _localDataSource.recomputePointBalances();
      }
      _authSessionRepo.validateActiveSessions();
      await _localDataSource.saveToStorage();
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Exception during targeted syncTable($table): $e');
    }
  }

  // ==========================================
  // Multi-Role Session Management
  // ==========================================
  void switchSession(ActiveSession session) {
    _authSessionRepo.switchSession(session);
    notifyListeners();
  }

  void setRoleSession(ActiveSession session) {
    _authSessionRepo.setRoleSession(session);
    notifyListeners();
  }

  ActiveSession? getSessionForRole(String role) =>
      _authSessionRepo.getSessionForRole(role);

  bool hasRole(String role) => _authSessionRepo.hasRole(role);

  bool get isSuperAdminAuthenticated => _localDataSource.isSuperAdminAuthenticated;

  void disconnectRole(String role) {
    if (role == 'super_admin') {
      _localDataSource.isSuperAdminAuthenticated = false;
      _localDataSource.saveToStorage();
      // إنهاء جلسة Supabase فعلياً، وإلا بقي التوكن صالحاً على الجهاز
      _remoteDataSource.client?.auth.signOut().catchError((Object e) {
        debugPrint('⚠️ تعذر تسجيل الخروج من Supabase: $e');
      });
    }
    _authSessionRepo.disconnectRole(role);
    notifyListeners();
  }

  void clearSession() {
    _authSessionRepo.clearSession();
    notifyListeners();
  }

  // ==========================================
  // Multi-Student Profile Management
  // ==========================================
  List<ActiveSession> getStudentSessions() => _authSessionRepo.getStudentSessions();

  ActiveSession? getActiveStudentSession() => _authSessionRepo.getActiveStudentSession();

  void setActiveStudent(String studentId) {
    _authSessionRepo.setActiveStudent(studentId);
    notifyListeners();
  }

  void addStudentSession(ActiveSession session) {
    _authSessionRepo.addStudentSession(session);
    notifyListeners();
  }

  void removeStudentSession(String studentId) {
    _authSessionRepo.removeStudentSession(studentId);
    notifyListeners();
  }

  List<Student> getLinkedStudents() {
    final sessions = getStudentSessions();
    final allStudents = getStudents();
    final result = <Student>[];
    for (final sess in sessions) {
      final st = allStudents
          .where((s) => (sess.studentId != null && s.id == sess.studentId) || s.code == sess.code)
          .firstOrNull;
      if (st != null) {
        result.add(st);
      } else {
        result.add(Student(
          id: sess.studentId ?? 'std-${sess.code}',
          mosqueId: sess.mosqueId ?? '',
          halaqaId: sess.halaqaId ?? '',
          sheikhId: sess.sheikhId,
          fullName: sess.name,
          gender: sess.gender ?? 'male',
          phone: '',
          code: sess.code,
        ));
      }
    }
    return result;
  }

  /// ربط طالب جديد عبر الكود مع التحقق السحابي والمحلي ومزامنة السجلات فوراً
  Future<({bool success, String message, ActiveSession? session})> linkStudentByCode(String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty) {
      return (success: false, message: 'يرجى إدخال كود الطالب', session: null);
    }

    final session = await verifyCode(clean);
    if (session == null) {
      return (
        success: false,
        message: 'الكود غير صحيح أو لم يتم العثور على طالب بهذا الرمز في المنظومة',
        session: null,
      );
    }

    if (session.role != 'student') {
      return (
        success: false,
        message: 'هذا الكود يتبع لرتبة (${session.roleLabel}) وليس كود طالب.',
        session: null,
      );
    }

    addStudentSession(session);

    // مزامنة فورية في الخلفية لجلب سجلات حفظ ونقاط وحضور هذا الطالب
    syncWithSupabase().catchError((e) {
      debugPrint('⚠️ Sync after linking student error: $e');
    });

    return (
      success: true,
      message: 'تم ربط ملف الطالب ${session.name} بنجاح!',
      session: session,
    );
  }

  void logoutCompletely() {
    final current = currentSession;
    final isSuper = current?.role == 'super_admin';

    // الاحتفاظ بجلسة السوبر أدمن إذا كانت موجودة في السجلات المحفوظة
    final superAdminSession = _localDataSource.savedSessions.firstWhere(
      (s) => s.role == 'super_admin',
      orElse: () => ActiveSession(role: 'visitor', code: ''),
    );

    // إذا لم نكن سوبر أدمن حالياً، نصفر الجلسة النشطة
    if (!isSuper) {
      _authSessionRepo.clearSession();
    }

    // مسح كافة الرتب الأخرى المحفوظة
    _localDataSource.savedSessions.clear();
    
    // إعادة إضافة السوبر أدمن فقط للسجلات المحفوظة
    if (superAdminSession.role == 'super_admin') {
      _localDataSource.savedSessions.add(superAdminSession);
    }
    
    _localDataSource.saveToStorage();
    notifyListeners();
  }

  Future<ActiveSession?> verifyCode(String code) async {
    final session = await _authSessionRepo.verifyCode(code);
    if (session != null) {
      notifyListeners();
    }
    return session;
  }

  // ==========================================
  // Gender branch resolution
  // ==========================================

  /// Branch of a mosque record ('male' | 'female'), defaulting to 'male' for
  /// unknown ids so nothing leaks into the women's side by accident.
  String branchOfMosque(String? mosqueId) {
    if (mosqueId == null || mosqueId.isEmpty) return 'male';
    return getMosqueById(mosqueId)?.gender ?? 'male';
  }

  /// Branch the given session belongs to. The mosque record is authoritative:
  /// a stale `gender` stored on the session or on a student row never wins.
  String branchOfSession(ActiveSession? session) {
    if (session == null) return 'male';
    if (session.mosqueId != null && session.mosqueId!.isNotEmpty) {
      final mosque = getMosqueById(session.mosqueId!);
      if (mosque != null) return mosque.gender;
    }
    return session.genderBranch;
  }

  /// Branch used to filter public screens. Anonymous visitors are treated as
  /// the men's branch, so women's content is never shown without a session.
  String get viewerBranch => branchOfSession(currentSession);

  /// Women's branches publish and manage their own lessons but never produce
  /// archive recordings, so no women's audio or video can ever be stored.
  bool get canRecordArchive => viewerBranch != 'female';

  /// الجهاز في «الحالة النسائية»: فيه جلسة لقسم نسائي بأي صفة (إدارة، معلمة،
  /// صرّافة، طالبة) ولو كانت الجلسة النشطة الآن غيرها. في هذه الحالة لا يُعلَن
  /// درس عام من شاشة الفعاليات، ويبقى الأرشيف والدروس العامة للاستماع.
  bool get isWomenMode => [currentSession, ...savedSessions]
      .any((s) => s != null && s.role != 'super_admin' && branchOfSession(s) == 'female');

  bool canSessionRecordArchive(ActiveSession? session) =>
      branchOfSession(session) != 'female';

  // ==========================================
  // Mosques Management
  // ==========================================
  List<Mosque> getMosques({String? gender}) =>
      _mosquesRepo.getMosques(gender: gender);

  /// Mosques the current viewer may see. Men and anonymous visitors never see a
  /// women's branch; use this everywhere a public list of mosques is rendered.
  List<Mosque> getVisibleMosques({String? viewerBranch}) =>
      _mosquesRepo.getMosquesForViewer(viewerBranch ?? this.viewerBranch);

  Mosque? getMosqueById(String id) => _mosquesRepo.getMosqueById(id);

  // ==========================================
  // Women's branch provisioning
  // ==========================================

  /// Mints the single-use QR token the men's administration hands over so the
  /// women's administration can create its own isolated branch.
  String? issueWomenProvisionToken(String mosqueId) {
    final token = _mosquesRepo.issueWomenProvisionToken(mosqueId);
    if (token != null) notifyListeners();
    return token;
  }

  /// Resolves a scanned token without granting anything. Looks locally first,
  /// then in Supabase so a brand-new device can redeem a token it has never
  /// cached. Returns null for any code that is not a live token.
  Future<WomenBranchProvisionOffer?> inspectWomenProvisionToken(
      String code) async {
    final clean = code.trim().toUpperCase();
    if (!AccessCodeGenerator.isWomenProvisionToken(clean)) return null;

    var parent = _mosquesRepo.findMosqueByProvisionToken(clean);

    if (parent == null) {
      final remote = await _remoteDataSource
          .resolveMosqueByCode(clean)
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
      if (remote != null) {
        final fetched = Mosque.fromJson(remote);
        // A women's branch may not provision another branch beneath itself.
        if (fetched.isWomenSection) return null;
        if (fetched.womenProvisionToken != clean) return null;
        final idx =
            _localDataSource.mosques.indexWhere((m) => m.id == fetched.id);
        if (idx >= 0) {
          _localDataSource.mosques[idx] = fetched;
        } else {
          _localDataSource.mosques.add(fetched);
        }
        await _localDataSource.saveToStorage();
        parent = fetched;
      }
    }

    if (parent == null) return null;

    return WomenBranchProvisionOffer(
      parentMosque: parent,
      token: clean,
      isHandover: parent.hasWomenBranch,
    );
  }

  /// Creates the women's branch (or hands over the existing one) and signs the
  /// device in as its administration. The resulting session carries the branch's
  /// own mosque id and access code, which is what keeps the two branches apart.
  Future<Mosque?> redeemWomenProvisionToken({
    required WomenBranchProvisionOffer offer,
    required String name,
    required String city,
    required String address,
    String? phone,
    double? latitude,
    double? longitude,
  }) async {
    final branch = offer.isHandover
        ? _mosquesRepo.consumeProvisionTokenForExistingBranch(
            parentMosqueId: offer.parentMosque.id,
            token: offer.token,
          )
        : _mosquesRepo.createWomenBranch(
            parentMosqueId: offer.parentMosque.id,
            token: offer.token,
            name: name,
            city: city,
            address: address,
            phone: phone,
            latitude: latitude,
            longitude: longitude,
          );

    if (branch == null) return null;

    _authSessionRepo.setRoleSession(ActiveSession(
      role: 'mosque_admin',
      code: branch.accessCode,
      name: 'إدارة ${branch.name}',
      mosqueId: branch.id,
      mosqueName: branch.name,
      gender: 'female',
    ));

    await _localDataSource.saveToStorage();
    notifyListeners();
    return branch;
  }

  Mosque addMosque({
    required String name,
    required String address,
    required String city,
    required String gender,
    String? phone,
    double? latitude,
    double? longitude,
    String? parentMosqueId,
  }) {
    final mosque = _mosquesRepo.addMosque(
      name: name,
      address: address,
      city: city,
      gender: gender,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
      parentMosqueId: parentMosqueId,
    );
    notifyListeners();
    return mosque;
  }

  void updateMosque({
    required String id,
    required String name,
    required String address,
    required String city,
    String? phone,
    double? latitude,
    double? longitude,
  }) {
    final before = getMosqueById(id);
    _mosquesRepo.updateMosque(
      id: id,
      name: name,
      address: address,
      city: city,
      phone: phone,
      latitude: latitude,
      longitude: longitude,
    );

    // الجلسات المحفوظة تحمل اسم المسجد: تُحدَّث معه حتى لا يبقى الاسم القديم في الواجهة
    final after = getMosqueById(id);
    if (before != null && after != null && before.name != after.name) {
      ActiveSession renamed(ActiveSession s) => s.mosqueId != id
          ? s
          : s.copyWith(
              mosqueName: after.name,
              name: s.role == 'mosque_admin' ? s.name.replaceAll(before.name, after.name) : null,
            );
      final sessions = _localDataSource.savedSessions;
      for (var i = 0; i < sessions.length; i++) {
        sessions[i] = renamed(sessions[i]);
      }
      final current = _localDataSource.currentSession;
      if (current != null) _localDataSource.currentSession = renamed(current);
      _localDataSource.saveToStorage();
    }
    notifyListeners();
  }

  /// يحذف الجامع بالكامل وبشكل نظيف ونهائي مع كافة متعلقاته (الشيوخ، الحلقات،
  /// الطلاب، السجلات، الفعاليات، المسابقات، المكافآت، الجلسات المحفوظة)
  /// محلياً وسحابياً مع تسجيل شواهد الحذف لمنع أي عودة أو تعليق للبيانات.
  ///
  /// [fallback]: صفّ المسجد حين لا نسخة محلية منه (المشرف العام لا يحمّل بيانات
  /// المساجد بالمزامنة بالنطاق، فيحذف بمعرّف المسجد والحذف المتسلسل في الخادم يتولى الباقي).
  Future<void> deleteMosqueCompletely(String mosqueId, {Mosque? fallback}) async {
    final mosque = getMosqueById(mosqueId) ?? fallback;
    if (mosque == null) return;

    final mosqueAccessCode = mosque.accessCode;
    final mosqueName = mosque.name;

    // 1. جمع معرّفات كافة الكيانات المرتبطة بالمسجد
    final sheikhsToDelete = _localDataSource.sheikhs.where((s) => s.mosqueId == mosqueId).toList();
    final sheikhIds = sheikhsToDelete.map((s) => s.id).toSet();

    final halaqatToDelete = _localDataSource.halaqat.where((h) => h.mosqueId == mosqueId).toList();
    final halaqaIds = halaqatToDelete.map((h) => h.id).toSet();

    final studentsToDelete = _localDataSource.students.where(
      (st) => st.mosqueId == mosqueId || halaqaIds.contains(st.halaqaId),
    ).toList();
    final studentIds = studentsToDelete.map((st) => st.id).toSet();

    final eventsToDelete = _localDataSource.communityEvents.where((e) => e.mosqueId == mosqueId).toList();
    final eventIds = eventsToDelete.map((e) => e.id).toSet();

    final competitionsToDelete = _localDataSource.competitions.where((c) => c.mosqueId == mosqueId).toList();
    final competitionIds = competitionsToDelete.map((c) => c.id).toSet();

    final rewardsToDelete = _localDataSource.rewards.where((r) => r.mosqueId == mosqueId).toList();
    final rewardIds = rewardsToDelete.map((r) => r.id).toSet();

    final coursesToDelete = _localDataSource.intensiveCourses.where((c) => c.mosqueId == mosqueId).toList();
    final courseIds = coursesToDelete.map((c) => c.id).toSet();

    final tripsToDelete = _localDataSource.trips.where((t) => t.mosqueId == mosqueId).toList();
    final tripIds = tripsToDelete.map((t) => t.id).toSet();

    final tracksToDelete = _localDataSource.recitationTracks.where((t) => t.mosqueId == mosqueId).toList();
    final trackIds = tracksToDelete.map((t) => t.id).toSet();

    final initiativesToDelete = _localDataSource.initiatives.where((i) => i.mosqueId == mosqueId).toList();
    final initiativeIds = initiativesToDelete.map((i) => i.id).toSet();

    // 2. تسجيل شواهد الحذف (Tombstones) لكافة المعرفات لمنع المزامنة السحابية من إعادة إحيائها
    final allDeletedIds = <String>{
      mosqueId,
      ...sheikhIds,
      ...halaqaIds,
      ...studentIds,
      ...eventIds,
      ...competitionIds,
      ...rewardIds,
      ...courseIds,
      ...tripIds,
      ...trackIds,
      ...initiativeIds,
    };
    for (final id in allDeletedIds) {
      recordDeletedId(id);
    }

    // 3. حذف كافة الكيانات من الذاكرة المحلية
    _localDataSource.mosques.removeWhere((m) => m.id == mosqueId);
    _localDataSource.sheikhs.removeWhere((s) => sheikhIds.contains(s.id));
    _localDataSource.halaqat.removeWhere((h) => halaqaIds.contains(h.id));
    _localDataSource.students.removeWhere((st) => studentIds.contains(st.id));
    _localDataSource.communityEvents.removeWhere((e) => eventIds.contains(e.id));
    _localDataSource.eventQuestions.removeWhere((q) => eventIds.contains(q.eventId));
    _localDataSource.competitions.removeWhere((c) => competitionIds.contains(c.id));
    _localDataSource.rewards.removeWhere((r) => rewardIds.contains(r.id));
    _localDataSource.redemptions.removeWhere(
      (red) => rewardIds.contains(red.rewardId) || studentIds.contains(red.studentId),
    );
    _localDataSource.intensiveCourses.removeWhere((c) => courseIds.contains(c.id));
    _localDataSource.trips.removeWhere((t) => tripIds.contains(t.id));
    _localDataSource.memorizationRecords.removeWhere(
      (rec) => studentIds.contains(rec.studentId) || halaqaIds.contains(rec.halaqaId),
    );
    _localDataSource.attendanceRecords.removeWhere(
      (att) => studentIds.contains(att.studentId) || halaqaIds.contains(att.halaqaId),
    );
    _localDataSource.pointsLogs.removeWhere((pl) => studentIds.contains(pl.studentId));
    _localDataSource.messages.removeWhere(
      (msg) => studentIds.contains(msg.studentId) || halaqaIds.contains(msg.halaqaId),
    );
    _localDataSource.subjectRecitationRecords.removeWhere((srr) => studentIds.contains(srr.studentId));
    _localDataSource.recitationTracks.removeWhere((rt) => rt.mosqueId == mosqueId);
    _localDataSource.initiatives.removeWhere((i) => initiativeIds.contains(i.id));
    _localDataSource.initiativeAttendanceRecords.removeWhere(
      (a) => a.mosqueId == mosqueId || initiativeIds.contains(a.initiativeId) || studentIds.contains(a.studentId),
    );

    // تنظيف سجل استخدام الأكواد في حال كان المسجد مسجلاً فيه
    _localDataSource.tokenUsageHistory.removeWhere(
      (h) => h['mosqueAccessCode'] == mosqueAccessCode || h['mosqueName'] == mosqueName,
    );

    // 4. معالجة ارتباطات الفرع النسائي والمسجد الأب
    final parentId = mosque.parentMosqueId;
    if (parentId != null && parentId.isNotEmpty) {
      final pIdx = _localDataSource.mosques.indexWhere((m) => m.id == parentId);
      if (pIdx != -1 && _localDataSource.mosques[pIdx].womenBranchId == mosqueId) {
        final released = _localDataSource.mosques[pIdx].copyWith(
          clearWomenBranch: true,
          clearWomenAccessCode: true,
        );
        _localDataSource.mosques[pIdx] = released;
      }
    }
    final womenBranchId = mosque.womenBranchId;
    if (womenBranchId != null && womenBranchId.isNotEmpty) {
      final wIdx = _localDataSource.mosques.indexWhere((m) => m.id == womenBranchId);
      if (wIdx != -1) {
        final released = _localDataSource.mosques[wIdx].copyWith(
          parentMosqueId: '',
        );
        _localDataSource.mosques[wIdx] = released;
      }
    }

    // 5. تصفير الجلسات المحفوظة أو الجلسة النشطة الخاصة بالمسجد
    _localDataSource.savedSessions.removeWhere(
      (s) => s.mosqueId == mosqueId ||
             (s.studentId != null && studentIds.contains(s.studentId)) ||
             (s.sheikhId != null && sheikhIds.contains(s.sheikhId)),
    );
    if (_localDataSource.currentSession?.mosqueId == mosqueId ||
        studentIds.contains(_localDataSource.currentSession?.studentId) ||
        sheikhIds.contains(_localDataSource.currentSession?.sheikhId)) {
      _localDataSource.currentSession = _localDataSource.savedSessions.isNotEmpty
          ? _localDataSource.savedSessions.last
          : null;
    }
    if (_localDataSource.activeStudentId != null &&
        studentIds.contains(_localDataSource.activeStudentId)) {
      _localDataSource.activeStudentId = null;
    }

    // 6. الحفظ الفوري في التخزين المحلي
    await _localDataSource.saveToStorage();

    // 7. الحذف السحابي من Supabase
    final client = _remoteDataSource.client;
    if (client != null) {
      try {
        await client.from('mosques').delete().eq('id', mosqueId);
      } catch (e) {
        debugPrint('⚠️ خطأ حذف المسجد سحابياً: $e');
      }
      if (mosqueAccessCode.isNotEmpty) {
        try {
          await client.from('registration_tokens').delete().eq('mosque_access_code', mosqueAccessCode);
        } catch (_) {}
      }
    }

    // إدراج الحذف في طابور المزامنة للطوارئ (إن كان بدون إنترنت)
    _syncQueueManager.queueSync(
      table: 'mosques',
      action: 'delete',
      data: {},
      id: mosqueId,
      remoteDataSource: _remoteDataSource,
    );

    _authSessionRepo.validateActiveSessions();
    notifyListeners();
  }

  void deleteMosque(String mosqueId) {
    unawaited(deleteMosqueCompletely(mosqueId));
  }


// ==========================================
  // Sheikhs Management
  // ==========================================
  List<Sheikh> getSheikhs({String? mosqueId, String? gender}) =>
      _sheikhsRepo.getSheikhs(mosqueId: mosqueId, gender: gender);

  Sheikh? getSheikhById(String id) =>
      _sheikhsRepo.getSheikhs().where((s) => s.id == id).firstOrNull;


  Sheikh addSheikh(
      String mosqueId,
      String fullName,
      String? phone, {
        String? profileImageUrl,
      }) {
    final sheikh = _sheikhsRepo.addSheikh(
      mosqueId,
      fullName,
      phone,
      profileImageUrl: profileImageUrl,
    );
    notifyListeners();
    return sheikh;
  }

  void updateSheikh({
    required String sheikhId,
    required String fullName,
    String? phone,
    String? profileImageUrl,
    int? defaultAttendancePoints,
  }) {
    _sheikhsRepo.updateSheikh(
      sheikhId: sheikhId,
      fullName: fullName,
      phone: phone,
      profileImageUrl: profileImageUrl,
      defaultAttendancePoints: defaultAttendancePoints,
    );
    notifyListeners();
  }

  void deleteSheikh(String sheikhId) {
    recordDeletedId(sheikhId);
    _sheikhsRepo.deleteSheikh(sheikhId);
    _authSessionRepo.validateActiveSessions();
    notifyListeners();
  }

  // ==========================================
  // Halaqat Management
  // ==========================================
  List<Halaqa> getHalaqat({String? mosqueId, String? sheikhId}) =>
      _halaqatRepo.getHalaqat(mosqueId: mosqueId, sheikhId: sheikhId);

  Halaqa? getHalaqaById(String id) => _halaqatRepo.getHalaqaById(id);

  Halaqa addHalaqa({
    required String mosqueId,
    String? sheikhId,
    List<String> coSheikhIds = const [],
    required String name,
    String? description,
    int ageGroupMin = 6,
    int ageGroupMax = 18,
    String schedule = 'السبت - الإثنين - الأربعاء (عصراً)',
    List<int> daysOfWeek = const [6, 1, 3],
    String timingType = 'prayer_linked',
    String? prayerName = 'asr',
    String prayerRelation = 'after',
    String? customTime,
  }) {
    final halaqa = _halaqatRepo.addHalaqa(
      mosqueId: mosqueId,
      sheikhId: sheikhId,
      coSheikhIds: coSheikhIds,
      name: name,
      description: description,
      ageGroupMin: ageGroupMin,
      ageGroupMax: ageGroupMax,
      schedule: schedule,
      daysOfWeek: daysOfWeek,
      timingType: timingType,
      prayerName: prayerName,
      prayerRelation: prayerRelation,
      customTime: customTime,
    );
    notifyListeners();
    return halaqa;
  }

  void updateHalaqa({
    required String id,
    required String name,
    String? description,
    String? sheikhId,
    List<String>? coSheikhIds,
    int? ageGroupMin,
    int? ageGroupMax,
    String? schedule,
    List<int>? daysOfWeek,
    String? timingType,
    String? prayerName,
    String? prayerRelation,
    String? customTime,
  }) {
    _halaqatRepo.updateHalaqa(
      id: id,
      name: name,
      description: description,
      sheikhId: sheikhId,
      coSheikhIds: coSheikhIds,
      ageGroupMin: ageGroupMin,
      ageGroupMax: ageGroupMax,
      schedule: schedule,
      daysOfWeek: daysOfWeek,
      timingType: timingType,
      prayerName: prayerName,
      prayerRelation: prayerRelation,
      customTime: customTime,
    );
    notifyListeners();
  }

  void deleteHalaqa(String halaqaId) {
    recordDeletedId(halaqaId);
    _halaqatRepo.deleteHalaqa(halaqaId);
    notifyListeners();
  }

  // ==========================================
  // Students Management
  // ==========================================
  List<Student> getStudents({
    String? halaqaId,
    String? sheikhId,
    String? mosqueId,
    String? gender,
  }) =>
      _studentsRepo.getStudents(
        halaqaId: halaqaId,
        sheikhId: sheikhId,
        mosqueId: mosqueId,
        gender: gender,
      );

  Student addStudent({
    required String mosqueId,
    required String halaqaId,
    String? sheikhId,
    required String fullName,
    required String gender,
    required String phone,
    String? notes,
    String? birthDate,
    int welcomePoints = 0,
    String? profileImageUrl,
  }) {
    final student = _studentsRepo.addStudent(
      mosqueId: mosqueId,
      halaqaId: halaqaId,
      sheikhId: sheikhId,
      fullName: fullName,
      gender: gender,
      phone: phone,
      notes: notes,
      birthDate: birthDate,
      welcomePoints: welcomePoints,
      profileImageUrl: profileImageUrl,
    );
    notifyListeners();
    return student;
  }

  void updateStudent({
    required String studentId,
    required String fullName,
    required String halaqaId,
    required String phone,
    String? birthDate,
    String? notes,
    String? profileImageUrl,
  }) {
    _studentsRepo.updateStudent(
      studentId: studentId,
      fullName: fullName,
      halaqaId: halaqaId,
      phone: phone,
      birthDate: birthDate,
      notes: notes,
      profileImageUrl: profileImageUrl,
    );
    notifyListeners();
  }

  void deleteStudent(String studentId) {
    recordDeletedId(studentId);
    _studentsRepo.deleteStudent(studentId);
    _authSessionRepo.validateActiveSessions();
    notifyListeners();
  }

  List<PointsLog> getStudentPointsLog(String studentId) =>
      _studentsRepo.getStudentPointsLog(studentId);

  /// تعديل يدوي لرصيد نقاط الطالب (إضافة أو خصم) مع تسجيل الحركة ومزامنتها.
  Map<String, dynamic> adjustStudentPoints({
    required String studentId,
    required int delta,
    String? reason,
    String? actorName,
  }) {
    final result = _studentsRepo.adjustStudentPoints(
      studentId: studentId,
      delta: delta,
      reason: reason,
      actorName: actorName,
    );
    if (result['success'] == true) {
      notifyListeners();
    }
    return result;
  }

  // ==========================================
  // Attendance Management
  // ==========================================
  List<AttendanceRecord> getAttendanceForDate(
      String halaqaId, String sessionDate) =>
      _attendanceRepo.getAttendanceForDate(halaqaId, sessionDate);

  void recordAttendance({
    required String studentId,
    required String halaqaId,
    required String sessionDate,
    required String status,
    int pointsEarned = 0,
    String? notes,
  }) {
    _attendanceRepo.recordAttendance(
      studentId: studentId,
      halaqaId: halaqaId,
      sessionDate: sessionDate,
      status: status,
      pointsEarned: pointsEarned,
      notes: notes,
    );
    notifyListeners();
  }

  Map<String, dynamic> getStudentAttendanceSummary(String studentId) =>
      _attendanceRepo.getStudentAttendanceSummary(studentId);

  // ==========================================
  // Memorization Records (Authentic Quran Progress)
  // ==========================================
  List<MemorizationRecord> getStudentMemorizations(String studentId) =>
      _recitationRepo.getStudentMemorizations(studentId);

  List<MemorizationRecord> getTodayMemorizations(
      {String? halaqaId, String? sheikhId}) =>
      _recitationRepo.getTodayMemorizations(
        halaqaId: halaqaId,
        sheikhId: sheikhId,
      );

  void recordRecitationBatch({
    required String studentId,
    String? halaqaId,
    String? sheikhId,
    String? courseId,
    required List<Map<String, dynamic>> items,
    required String sessionType,
    required int points,
    String? notes,
    bool countsTowardsStatistics = true,
  }) {
    _recitationRepo.recordRecitationBatch(
      studentId: studentId,
      halaqaId: halaqaId,
      sheikhId: sheikhId,
      courseId: courseId,
      items: items,
      sessionType: sessionType,
      points: points,
      notes: notes,
      countsTowardsStatistics: countsTowardsStatistics,
    );
    notifyListeners();
  }

  void recordMemorization({
    required String studentId,
    String? halaqaId,
    String? sheikhId,
    String? courseId,
    required String surahName,
    required int fromAyah,
    required int toAyah,
    required int juzNumber,
    required String sessionType,
    String qualityRating = 'excellent',
    required int points,
    String? notes,
    bool countsTowardsStatistics = true,
  }) {
    _recitationRepo.recordMemorization(
      studentId: studentId,
      halaqaId: halaqaId,
      sheikhId: sheikhId,
      courseId: courseId,
      surahName: surahName,
      fromAyah: fromAyah,
      toAyah: toAyah,
      juzNumber: juzNumber,
      sessionType: sessionType,
      qualityRating: qualityRating,
      points: points,
      notes: notes,
      countsTowardsStatistics: countsTowardsStatistics,
    );
    notifyListeners();
  }

  void recordHadith({
    required String studentId,
    String? halaqaId,
    required String hadithTitle,
    required int points,
  }) {
    _recitationRepo.recordHadith(
      studentId: studentId,
      halaqaId: halaqaId,
      hadithTitle: hadithTitle,
      points: points,
    );
    notifyListeners();
  }

  Set<String> getStudentMemorizedAyahKeys(String studentId) =>
      _recitationRepo.getStudentMemorizedAyahKeys(studentId);

  Map<String, dynamic> getStudentJuzProgress(
      String studentId, int juzNumber) =>
      _recitationRepo.getStudentJuzProgress(studentId, juzNumber);

  Map<String, dynamic> getStudentOverallQuranProgress(String studentId) =>
      _recitationRepo.getStudentOverallQuranProgress(studentId);

  Map<int, Map<String, dynamic>> getStudent30AjzaStatus(String studentId) =>
      _recitationRepo.getStudent30AjzaStatus(studentId);

  int getStudentCompletedAjzaCount(String studentId) =>
      _recitationRepo.getStudentCompletedAjzaCount(studentId);

  // ==========================================
  // Executive Oversight Matrix
  // ==========================================
  List<Map<String, dynamic>> getExecutiveOverview({
    String? mosqueId,
    String? sheikhId,
    String? halaqaId,
    String? searchQuery,
    DateTime? date,
    String? initiativeId,
  }) =>
      _overviewRepo.getExecutiveOverview(
        mosqueId: mosqueId,
        sheikhId: sheikhId,
        halaqaId: halaqaId,
        searchQuery: searchQuery,
        date: date,
        initiativeId: initiativeId,
      );

  // ==========================================
  // Messages & Notifications
  // ==========================================
  List<AppMessage> getStudentMessages(String studentId) =>
      _messagesRepo.getStudentMessages(studentId);

  List<AppMessage> getHalaqaMessages(String halaqaId) =>
      _messagesRepo.getHalaqaMessages(halaqaId);

  void sendMessage({
    required String studentId,
    required String halaqaId,
    required String senderType,
    required String senderName,
    required String content,
    String messageType = 'general',
  }) {
    _messagesRepo.sendMessage(
      studentId: studentId,
      halaqaId: halaqaId,
      senderType: senderType,
      senderName: senderName,
      content: content,
      messageType: messageType,
    );
    notifyListeners();
  }

  // ==========================================
  // Community Events
  // ==========================================
  List<CommunityEvent> getCommunityEvents({String? gender, String? mosqueId}) =>
      _eventsRepo.getCommunityEvents(gender: gender, mosqueId: mosqueId);

  CommunityEvent addCommunityEvent({
    required String mosqueId,
    required String title,
    required String description,
    required String eventType,
    String? customTypeName,
    String timingType = 'prayer_linked',
    String? prayerName,
    String prayerRelation = 'after',
    required String targetAudience,
    required DateTime eventDateTime,
    required String organizerType,
    required String organizerName,
    int durationMinutes = 60,
    bool isQaEnabled = false,
    int maxQuestions = 10,
    bool isRecurring = true,
    String? recurringDays,
    String? sheikhId,
    String lessonFormat = 'single',
    List<String> sheikhIds = const [],
  }) {
    final event = _eventsRepo.addCommunityEvent(
      mosqueId: mosqueId,
      title: title,
      description: description,
      eventType: eventType,
      customTypeName: customTypeName,
      timingType: timingType,
      prayerName: prayerName,
      prayerRelation: prayerRelation,
      targetAudience: targetAudience,
      eventDateTime: eventDateTime,
      organizerType: organizerType,
      organizerName: organizerName,
      durationMinutes: durationMinutes,
      isRecurring: isRecurring,
      recurringDays: recurringDays,
      isQaEnabled: isQaEnabled,
      maxQuestions: maxQuestions,
      sheikhId: sheikhId,
      lessonFormat: lessonFormat,
      sheikhIds: sheikhIds,
    );

    notifyListeners();
    return event;
  }

  void updateCommunityEvent({
    required String eventId,
    required String title,
    required String description,
    required String eventType,
    String? customTypeName,
    String? timingType,
    String? prayerName,
    String? prayerRelation,
    String? targetAudience,
    String? organizerName,
    DateTime? eventDateTime,
    int? durationMinutes,
    bool? isQaEnabled,
    int? maxQuestions,
    bool? isRecurring,
    String? recurringDays,
    String? sheikhId,
    String? lessonFormat,
    List<String>? sheikhIds,
  }) {
    _eventsRepo.updateCommunityEvent(
      eventId: eventId,
      title: title,
      description: description,
      eventType: eventType,
      customTypeName: customTypeName,
      timingType: timingType,
      prayerName: prayerName,
      prayerRelation: prayerRelation,
      targetAudience: targetAudience,
      organizerName: organizerName,
      eventDateTime: eventDateTime,
      durationMinutes: durationMinutes,
      isQaEnabled: isQaEnabled,
      maxQuestions: maxQuestions,
      isRecurring: isRecurring,
      recurringDays: recurringDays,
      sheikhId: sheikhId,
      lessonFormat: lessonFormat,
      sheikhIds: sheikhIds,
    );

    notifyListeners();
  }

  void deleteCommunityEvent(String eventId) {
    recordDeletedId(eventId);
    _eventsRepo.deleteCommunityEvent(eventId);
    _remoteDataSource.delete('community_events', matchingColumn: 'id', matchingValue: eventId).catchError((e) {
      debugPrint('⚠️ Direct remote delete note for community_events ($eventId): $e');
    });
    notifyListeners();
  }

  void toggleEventStatus(String eventId) {
    _eventsRepo.toggleEventStatus(eventId);
    notifyListeners();
  }

  void tapAttendance(String eventId) {
    _eventsRepo.tapAttendance(eventId);
    notifyListeners();
  }

  Sheikh? findSheikhByCode(String code) {
    final list = _sheikhsRepo.getSheikhs();
    return list.where((s) => s.code.trim().toUpperCase() == code.trim().toUpperCase()).firstOrNull;
  }

  // ==========================================
  // Community Events Q&A and Live Status
  // ==========================================

  List<EventQuestion> getEventQuestions(String eventId) {
    return _localDataSource.eventQuestions.where((q) => q.eventId == eventId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// أسئلة الجلسة الجارية أو القادمة فقط. الدرس المتكرر يحمل أسئلة كل جلساته
  /// السابقة تحت المعرّف نفسه: لو عُدّت كلها لامتلأ الحد الأقصى بعد أول أسبوع
  /// ولظهرت للشيخ أسئلة أُجيبت قبل أسابيع.
  List<EventQuestion> getCurrentEventQuestions(
    CommunityEvent ev, {
    bool forSpeaker = false,
    DateTime? now,
  }) {
    final since = LessonSchedule.questionsSince(ev, now ?? DateTime.now(), forSpeaker: forSpeaker);
    return getEventQuestions(ev.id).where((q) => q.createdAt.isAfter(since)).toList();
  }

  EventQuestion submitEventQuestion(String eventId, String content) {
    final q = EventQuestion(
      // معرّف مقاوم للتصادم: الطابع الزمني وحده يمنح سؤالين طُرحا في اللحظة نفسها
      // من جهازين المعرّف نفسه، فيمحو أحدهما الآخر عند الرفع.
      id: AccessCodeGenerator.entityId('q'),
      eventId: eventId,
      content: content.trim(),
      createdAt: DateTime.now(),
    );
    _localDataSource.eventQuestions.insert(0, q);
    _localDataSource.saveToStorage();
    _syncQueueManager.queueSync(
      table: 'event_questions',
      action: 'upsert',
      data: q.toJson(),
      remoteDataSource: _remoteDataSource,
    );
    notifyListeners();
    return q;
  }

  void toggleQuestionAnswered(String questionId) {
    final q = _localDataSource.eventQuestions.where((q) => q.id == questionId).firstOrNull;
    if (q != null) {
      q.isAnswered = !q.isAnswered;
      _localDataSource.saveToStorage();
      _syncQueueManager.queueSync(
        table: 'event_questions',
        action: 'upsert',
        data: q.toJson(),
        remoteDataSource: _remoteDataSource,
      );
      notifyListeners();
    }
  }

  void changeEventStatus(String eventId, String newStatus) {
    final ev = _localDataSource.communityEvents.where((e) => e.id == eventId).firstOrNull;
    if (ev != null) {
      ev.eventStatus = newStatus;
      _localDataSource.saveToStorage();
      _syncQueueManager.queueSync(
        table: 'community_events',
        action: 'upsert',
        data: ev.toJson(),
        remoteDataSource: _remoteDataSource,
      );
      notifyListeners();
    }
  }

  /// الوقت المحفوظ لسجل الأرشيف: موعد الجلسة نفسها لا وقت الرفع؛ وللأجزاء التالية نضيف
  /// ثواني معدودة ضمن اليوم نفسه فيبقى التاريخ ذاته والترتيب بين الأجزاء مضبوطاً.
  static DateTime _archiveTimestamp(DateTime sessionDate, int part) {
    if (part <= 1) return sessionDate;
    final shifted = sessionDate.add(Duration(seconds: part - 1));
    if (shifted.year == sessionDate.year &&
        shifted.month == sessionDate.month &&
        shifted.day == sessionDate.day) {
      return shifted;
    }
    return DateTime(
      sessionDate.year,
      sessionDate.month,
      sessionDate.day,
      23,
      59,
      59,
      (part - 1).clamp(1, 999),
    );
  }

  /// Last line of defence for the "no women's archive" rule: even if a UI path
  /// were missed, no recording can be attached or archived from a women's branch
  /// session, nor onto an event owned by a women's branch.
  bool _archiveWriteAllowed(String? eventMosqueId) {
    if (!canRecordArchive) {
      debugPrint('⛔ التسجيل والأرشفة غير متاحين للقسم النسائي.');
      return false;
    }
    if (eventMosqueId != null && branchOfMosque(eventMosqueId) == 'female') {
      debugPrint('⛔ لا يمكن أرشفة درس تابع للقسم النسائي.');
      return false;
    }
    return true;
  }

  /// ينهي جلسة الدرس ويعيد معرّف سجل الأرشيف الذي يُربط به تسجيلها: لقطة جديدة
  /// للدرس المتكرر، والدرس نفسه للدرس لمرة واحدة. null إن لم يُؤرشف شيء.
  ///
  /// [part] > 1: جزء تالٍ من الجلسة نفسها (تجاوز الدرس حد الساعة فتابع الشيخ التسجيل).
  /// له لقطة أرشيف مستقلة «— الجزء n»، ولا يُمسّ الدرس نفسه: الجزء الأول أرشفه،
  /// ورفع تسجيلين على سجل واحد كان سيكتب الثاني فوق الأول.
  ///
  /// [recordedAt]: وقت بدء الجلسة الفعلي إن عُرف (التسجيل المباشر وإنقاذه). إن غاب
  /// (مثل رفع ملف صوتي لاحقاً) يُؤخذ موعد آخر جلسة انعقد فيها الدرس ([LessonSchedule.lastSessionStart])
  /// لا وقت الرفع.
  String? finalizeLiveSession(String eventId, {int part = 1, DateTime? recordedAt}) {
    final ev = _localDataSource.communityEvents.where((e) => e.id == eventId).firstOrNull;
    if (ev == null) return null;
    if (!_archiveWriteAllowed(ev.mosqueId)) return null;

    final sessionDate = recordedAt ?? LessonSchedule.lastSessionStart(ev, LessonSchedule.clock());
    final archiveDate = _archiveTimestamp(sessionDate, part);

    if (part > 1) {
      final partSnapshot = CommunityEvent(
        id: 'archived-${ev.id}-p$part-${_archiveStamp()}',
        mosqueId: ev.mosqueId,
        title: '${ev.title} — الجزء $part',
        description: ev.description,
        eventType: ev.eventType,
        customTypeName: ev.customTypeName,
        timingType: 'custom_time',
        eventDateTime: archiveDate,
        organizerType: ev.organizerType,
        organizerName: ev.organizerName,
        targetAudience: ev.targetAudience,
        latitude: ev.latitude,
        longitude: ev.longitude,
        durationMinutes: ev.durationMinutes,
        eventStatus: 'archived',
        isRecurring: false,
        sheikhId: ev.sheikhId,
        lessonFormat: ev.lessonFormat,
        sheikhIds: ev.sheikhIds,
      );
      _localDataSource.communityEvents.insert(0, partSnapshot);
      _syncQueueManager.queueSync(
        table: 'community_events',
        action: 'upsert',
        data: partSnapshot.toJson(),
        remoteDataSource: _remoteDataSource,
      );
      // بدء الجزء جعله «مباشر»: يعود إلى ما تركه الجزء الأول
      ev.eventStatus = ev.isRecurring ? 'upcoming' : 'archived';
      _syncQueueManager.queueSync(
        table: 'community_events',
        action: 'upsert',
        data: ev.toJson(),
        remoteDataSource: _remoteDataSource,
      );
      _localDataSource.saveToStorage();
      notifyListeners();
      return partSnapshot.id;
    }

    var archiveId = ev.id;
    if (ev.isRecurring) {
      // 1. إنشاء لقطة الأرشيف فوراً وبشكل دائم ومضمون بتاريخ الدرس نفسه
      final archivedSnapshot = CommunityEvent(
        id: 'archived-${ev.id}-${_archiveStamp()}',
        mosqueId: ev.mosqueId,
        title: ev.title,
        description: ev.description,
        eventType: ev.eventType,
        customTypeName: ev.customTypeName,
        timingType: 'custom_time',
        eventDateTime: archiveDate,
        organizerType: ev.organizerType,
        organizerName: ev.organizerName,
        targetAudience: ev.targetAudience,
        latitude: ev.latitude,
        longitude: ev.longitude,
        durationMinutes: ev.durationMinutes,
        audioRecordUrl: ev.audioRecordUrl,
        videoRecordUrl: ev.videoRecordUrl,
        eventStatus: 'archived',
        isRecurring: false,
        sheikhId: ev.sheikhId,
        lessonFormat: ev.lessonFormat,
        sheikhIds: ev.sheikhIds,
      );
      archiveId = archivedSnapshot.id;
      _localDataSource.communityEvents.insert(0, archivedSnapshot);
      _syncQueueManager.queueSync(
        table: 'community_events',
        action: 'upsert',
        data: archivedSnapshot.toJson(),
        remoteDataSource: _remoteDataSource,
      );

      // 2. إعادة الدرس الأصلي لحالة «قادم» بلا تقديم تاريخه: LessonSchedule يحسب
      // الجلسة القادمة وأسئلة كل جلسة من أيام التكرار تلقائياً؛ تقديم eventDateTime
      // إلى الغد كان يُسقط جلسة اليوم عند رفع ملف قديم صباحاً ويُعيد أسئلة جلسات سابقة.
      ev.eventStatus = 'upcoming';
      ev.audioRecordUrl = null;
      ev.videoRecordUrl = null;

      _syncQueueManager.queueSync(
        table: 'community_events',
        action: 'upsert',
        data: ev.toJson(),
        remoteDataSource: _remoteDataSource,
      );
    } else {
      // للدروس لمرة واحدة، نحوله لأرشيف فوراً ليختفي من قائمة القادم ويبقى في الأرشيف
      // بتاريخ الدرس الحقيقي (للمربوط بصلاة يكون الحقل وقت الإعلان لا يوم الدرس).
      ev.eventStatus = 'archived';
      ev.timingType = 'custom_time';
      ev.eventDateTime = archiveDate;
      _syncQueueManager.queueSync(
        table: 'community_events',
        action: 'upsert',
        data: ev.toJson(),
        remoteDataSource: _remoteDataSource,
      );
    }

    _localDataSource.saveToStorage();
    notifyListeners();
    return archiveId;
  }

  /// يُنقذ درساً بقي تسجيله بلا ختام (أُغلق التطبيق أثناءه، أو غادر الشيخ الشاشة):
  /// يختم جلسته في الأرشيف ويضع الملف في طابور الرفع. يُستدعى عند الفتح وعند مغادرة
  /// شاشة التسجيل بلا ختام.
  Future<RecordingRecovery> recoverUnfinishedRecording() async {
    final result = await LessonRecordingJournal.recover(
      finalize: (eventId, part, startedAt) =>
          finalizeLiveSession(eventId, part: part, recordedAt: startedAt),
      enqueue: ({
        required String eventId,
        required String title,
        required String speaker,
        required String filePath,
        required int durationSeconds,
      }) =>
          audioUploadQueue.addToQueue(
        eventId: eventId,
        title: title,
        speaker: speaker,
        filePath: filePath,
        durationSeconds: durationSeconds,
      ),
      compress: WindowsAudioCompressor.compress,
    );
    if (result != RecordingRecovery.none) {
      debugPrint('🎙️ تسجيل درس غير مختوم: $result');
    }
    return result;
  }

  /// يربط تسجيل الدرس بسجل أرشيفه. يعيد false إن لم يوجد السجل على الجهاز بعد (البيانات
  /// لم تُحمَّل أو لم يصل من السحابة)، فيُبقيه طابور الرفع ويعيد الربط لاحقاً بلا رفع جديد.
  /// قبل ذلك كان التسجيل يُرفع ويُحذف من الجهاز ثم لا يُربط بشيء، فيضيع من المكتبة.
  bool setEventAudioUrl(String eventId, String audioUrl) =>
      _attachRecording(eventId, (ev) => ev.audioRecordUrl = audioUrl);

  bool setEventVideoUrl(String eventId, String videoUrl) =>
      _attachRecording(eventId, (ev) => ev.videoRecordUrl = videoUrl);

  bool _attachRecording(String eventId, void Function(CommunityEvent ev) apply) {
    final owner = _localDataSource.communityEvents
        .where((e) => e.id == eventId)
        .firstOrNull;
    // ممنوع للأبد (قسم نسائي): لا معنى لإعادة المحاولة
    if (!_archiveWriteAllowed(owner?.mosqueId)) return true;

    // 1. فحص إذا كان هناك لقطة أرشيف مرتبطة بهذا الدرس، وإلا فالدرس نفسه (لمرة واحدة)
    final target = _archivedSnapshotFor(eventId, owner) ?? owner;
    if (target == null) {
      // حُذف الدرس: لا شيء يُربط به
      return isRecentlyDeleted(eventId);
    }

    apply(target);
    _syncQueueManager.queueSync(
      table: 'community_events',
      action: 'upsert',
      data: target.toJson(),
      remoteDataSource: _remoteDataSource,
    );

    _localDataSource.saveToStorage();
    notifyListeners();
    return true;
  }

  /// ذيل معرّف سجل الأرشيف: الوقت ثم محارف عشوائية. الوقت وحده كان يمنح سجلين أُنشئا
  /// في الميلي ثانية نفسها المعرّف نفسه، فيُكتب أحدهما فوق الآخر.
  String _archiveStamp() => AccessCodeGenerator.entityId('s').substring(2);

  /// لقطة الأرشيف التابعة لهذا الدرس. المطابقة مقيَّدة بنفس المسجد حتى لا تُكتب
  /// تسجيلات درس على درس آخر (أو على فرع آخر) عند تشابه المعرّفات.
  CommunityEvent? _archivedSnapshotFor(String eventId, CommunityEvent? owner) {
    bool archivedHere(CommunityEvent e) =>
        e.eventStatus == 'archived' && (owner == null || e.mosqueId == owner.mosqueId);
    // السجل نفسه أولاً: للدرس لمرة واحدة الجزء الأول هو الدرس، و«الجزء 2» لقطة اسمها
    // يحوي معرّفه؛ المطابقة الجزئية وحدها كانت تضع تسجيل الجزء الأول على الجزء الثاني.
    final exact = _localDataSource.communityEvents.where((e) => e.id == eventId && archivedHere(e)).firstOrNull;
    if (exact != null) return exact;
    // طلبات رفع قديمة موجّهة إلى الدرس المتكرر نفسه: لقطة جلسته، لا جزءاً تالياً منها
    final part = RegExp('^archived-${RegExp.escape(eventId)}' r'-p\d+-');
    return _localDataSource.communityEvents
        .where((e) => archivedHere(e) && e.id.contains('archived-$eventId-') && !part.hasMatch(e.id))
        .firstOrNull;
  }

  void updateMosqueDonationSettings({
    required String mosqueId,
    required bool isEnabled,
    String? accountName,
    String? accountNumber,
    String? description,
    String? imageUrl,
  }) {
    final mosque = getMosqueById(mosqueId);
    if (mosque == null) return;

    final cleanImageUrl = imageUrl?.trim();
    final hasImage = cleanImageUrl != null && cleanImageUrl.isNotEmpty;
    final updated = mosque.copyWith(
      isDonationEnabled: isEnabled,
      donationAccountName: accountName,
      donationAccountNumber: accountNumber,
      donationDescription: description,
      donationImageUrl: hasImage ? cleanImageUrl : null,
      clearDonationImage: !hasImage,
    );

    final idx = _localDataSource.mosques.indexWhere((m) => m.id == mosqueId);
    if (idx != -1) {
      _localDataSource.mosques[idx] = updated;
    }

    _persistMosqueDonationLocally(updated);

    // Broadcast donation configuration to all other users via community_events table
    final configEventId = 'donation_cfg_$mosqueId';
    final payload = jsonEncode({
      'is_enabled': isEnabled,
      'account_name': accountName,
      'account_number': accountNumber,
      'description': description,
      'image_url': updated.donationImageUrl,
    });

    final donationEvent = CommunityEvent(
      id: configEventId,
      mosqueId: mosqueId,
      title: accountName ?? mosque.name,
      description: payload,
      eventType: 'system_donation_config',
      targetAudience: 'general',
      eventDateTime: DateTime.now(),
      organizerType: 'system',
      organizerName: 'نظام التبرع المعتمد',
      isActive: isEnabled,
    );

    final existingEvIdx = _localDataSource.communityEvents.indexWhere((e) => e.id == configEventId);
    if (existingEvIdx != -1) {
      _localDataSource.communityEvents[existingEvIdx] = donationEvent;
    } else {
      _localDataSource.communityEvents.insert(0, donationEvent);
    }

    _syncQueueManager.queueSync(
      table: 'community_events',
      action: 'upsert',
      data: donationEvent.toJson(),
      remoteDataSource: _remoteDataSource,
    );

    // حقول التبرع وحدها: الحفظ الكامل للصف كان يعيد كتابة رمز تسليم القسم
    // النسائي وربط الفرع من نسخة محلية قد تكون قديمة.
    _syncQueueManager.queueSync(
      table: 'mosques',
      action: 'patch',
      id: updated.id,
      data: {
        'is_donation_enabled': updated.isDonationEnabled,
        'donation_account_name': updated.donationAccountName,
        'donation_account_number': updated.donationAccountNumber,
        'donation_description': updated.donationDescription,
        'donation_image_url': updated.donationImageUrl,
      },
      remoteDataSource: _remoteDataSource,
    );

    _localDataSource.saveToStorage();
    notifyListeners();
  }

  void _applyDonationConfigFromRecord(Map<String, dynamic> record) {
    try {
      final desc = record['description']?.toString() ?? '';
      if (desc.isEmpty) return;
      final config = jsonDecode(desc);
      final mosqueId = record['mosque_id']?.toString() ?? '';
      if (mosqueId.isEmpty) return;
      final idx = _localDataSource.mosques.indexWhere((m) => m.id == mosqueId);
      if (idx != -1) {
        final existing = _localDataSource.mosques[idx];
        final updated = existing.copyWith(
          isDonationEnabled: config['is_enabled'] ?? existing.isDonationEnabled,
          donationAccountName: (config['account_name']?.toString().isNotEmpty ?? false)
              ? config['account_name']
              : existing.donationAccountName,
          donationAccountNumber: (config['account_number']?.toString().isNotEmpty ?? false)
              ? config['account_number']
              : existing.donationAccountNumber,
          donationDescription: (config['description']?.toString().isNotEmpty ?? false)
              ? config['description']
              : existing.donationDescription,
          donationImageUrl: (config['image_url']?.toString().isNotEmpty ?? false)
              ? config['image_url']
              : existing.donationImageUrl,
        );
        _localDataSource.mosques[idx] = updated;
        _persistMosqueDonationLocally(updated);
      }
    } catch (e) {
      debugPrint('Error applying realtime donation config: $e');
    }
  }

  void _applyDonationConfigEvent(CommunityEvent event) {
    try {
      if (event.description.isEmpty) return;
      final config = jsonDecode(event.description);
      final mosqueId = event.mosqueId;
      final idx = _localDataSource.mosques.indexWhere((m) => m.id == mosqueId);
      if (idx != -1) {
        final existing = _localDataSource.mosques[idx];
        final updated = existing.copyWith(
          isDonationEnabled: config['is_enabled'] ?? existing.isDonationEnabled,
          donationAccountName: (config['account_name']?.toString().isNotEmpty ?? false)
              ? config['account_name']
              : existing.donationAccountName,
          donationAccountNumber: (config['account_number']?.toString().isNotEmpty ?? false)
              ? config['account_number']
              : existing.donationAccountNumber,
          donationDescription: (config['description']?.toString().isNotEmpty ?? false)
              ? config['description']
              : existing.donationDescription,
          donationImageUrl: (config['image_url']?.toString().isNotEmpty ?? false)
              ? config['image_url']
              : existing.donationImageUrl,
        );
        _localDataSource.mosques[idx] = updated;
        _persistMosqueDonationLocally(updated);
      }
    } catch (e) {
      debugPrint('Error applying donation config event: $e');
    }
  }

  void _persistMosqueDonationLocally(Mosque mosque) {
    SharedPreferences.getInstance().then((prefs) {
      final key = 'mosque_donation_${mosque.id}';
      final data = jsonEncode({
        'is_enabled': mosque.isDonationEnabled,
        'account_name': mosque.donationAccountName,
        'account_number': mosque.donationAccountNumber,
        'description': mosque.donationDescription,
        'image_url': mosque.donationImageUrl,
      });
      prefs.setString(key, data);
    }).catchError((_) {});
  }

  Future<void> _restoreSavedDonations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (int i = 0; i < _localDataSource.mosques.length; i++) {
        final m = _localDataSource.mosques[i];
        final key = 'mosque_donation_${m.id}';
        final jsonStr = prefs.getString(key);
        if (jsonStr != null && jsonStr.isNotEmpty) {
          final map = jsonDecode(jsonStr);
          _localDataSource.mosques[i] = m.copyWith(
            isDonationEnabled: map['is_enabled'] ?? true,
            donationAccountName: map['account_name'] ?? m.donationAccountName,
            donationAccountNumber: map['account_number'] ?? m.donationAccountNumber,
            donationDescription: map['description'] ?? m.donationDescription,
            donationImageUrl: map['image_url'] ?? m.donationImageUrl,
          );
        }
      }
    } catch (e) {
      debugPrint('Error restoring saved donations: $e');
    }
  }

  // ==========================================
  // Competitions & Leaderboards
  // ==========================================
  List<Competition> getCompetitions({String? gender, String? mosqueId}) =>
      _competitionsRepo.getCompetitions(gender: gender, mosqueId: mosqueId);

  Competition addCompetition({
    String mosqueId = '',
    required String title,
    required String description,
    required DateTime startDate,
    required DateTime endDate,
    bool countQuran = true,
    bool countHadith = true,
    bool countAttendance = true,
    int bonusPoints = 0,
    required String genderBranch,
  }) {
    final comp = _competitionsRepo.addCompetition(
      mosqueId: mosqueId,
      title: title,
      description: description,
      startDate: startDate,
      endDate: endDate,
      countQuran: countQuran,
      countHadith: countHadith,
      countAttendance: countAttendance,
      bonusPoints: bonusPoints,
      genderBranch: genderBranch,
    );
    notifyListeners();
    return comp;
  }

  void updateCompetition(Competition comp) {
    _competitionsRepo.updateCompetition(comp);
    notifyListeners();
  }

  void deleteCompetition(String competitionId) {
    recordDeletedId(competitionId);
    _competitionsRepo.deleteCompetition(competitionId);
    notifyListeners();
  }

  List<Map<String, dynamic>> getRankings({
    String? competitionId,
    String? mosqueId,
    String? halaqaId,
    String? gender,
    String? courseId,
    DateTime? startDate,
    DateTime? endDate,
  }) =>
      _competitionsRepo.getRankings(
        competitionId: competitionId,
        mosqueId: mosqueId,
        halaqaId: halaqaId,
        gender: gender,
        courseId: courseId,
        startDate: startDate,
        endDate: endDate,
      );

  // ==========================================
  // Rewards & Cashier Portal
  // ==========================================
  List<Reward> getRewards({String? mosqueId}) =>
      _rewardsRepo.getRewards(mosqueId: mosqueId);

  Reward addReward({
    required String mosqueId,
    required String title,
    String? description,
    required int pointsCost,
    bool isActive = true,
  }) {
    final reward = _rewardsRepo.addReward(
      mosqueId: mosqueId,
      title: title,
      description: description,
      pointsCost: pointsCost,
      isActive: isActive,
    );
    notifyListeners();
    return reward;
  }

  void updateReward(Reward reward) {
    _rewardsRepo.updateReward(reward);
    notifyListeners();
  }

  void deleteReward(String rewardId) {
    recordDeletedId(rewardId);
    _rewardsRepo.deleteReward(rewardId);
    notifyListeners();
  }

  List<RewardRedemption> getRedemptions(
      {String? mosqueId, String? studentId, String? status}) =>
      _rewardsRepo.getRedemptions(
        mosqueId: mosqueId,
        studentId: studentId,
        status: status,
      );

  RewardRedemption? claimReward({
    required String studentId,
    required String rewardId,
  }) {
    final red = _rewardsRepo.claimReward(
      studentId: studentId,
      rewardId: rewardId,
    );
    if (red != null) {
      notifyListeners();
    }
    return red;
  }

  Map<String, dynamic> sellReward({
    required String studentId,
    required String rewardId,
    required String cashierName,
  }) {
    final res = _rewardsRepo.sellReward(
      studentId: studentId,
      rewardId: rewardId,
      cashierName: cashierName,
    );
    notifyListeners();
    return res;
  }

  Map<String, dynamic> dispenseReward({
    required String voucherCode,
    required String cashierName,
  }) {
    final res = _rewardsRepo.dispenseReward(
      voucherCode: voucherCode,
      cashierName: cashierName,
    );
    if (res['success'] == true) {
      notifyListeners();
    }
    return res;
  }

  // ==========================================
  // Intensive Courses
  // ==========================================
  List<IntensiveCourse> getIntensiveCourses(
      {String? mosqueId, String? sheikhId}) =>
      _coursesRepo.getIntensiveCourses(
        mosqueId: mosqueId,
        sheikhId: sheikhId,
      );

  IntensiveCourse addIntensiveCourse({
    required String mosqueId,
    required String name,
    String? description,
    required DateTime startDate,
    required DateTime endDate,
    List<String> sheikhIds = const [],
    List<String> halaqaIds = const [],
    List<String> studentIds = const [],
    List<int> daysOfWeek = const [6, 1, 3],
    String? startTime,
    String? endTime,
    bool countsTowardsQuranProgress = true,
  }) {
    final course = _coursesRepo.addIntensiveCourse(
      mosqueId: mosqueId,
      name: name,
      description: description,
      startDate: startDate,
      endDate: endDate,
      sheikhIds: sheikhIds,
      halaqaIds: halaqaIds,
      studentIds: studentIds,
      daysOfWeek: daysOfWeek,
      startTime: startTime,
      endTime: endTime,
      countsTowardsQuranProgress: countsTowardsQuranProgress,
    );
    notifyListeners();
    return course;
  }

  void updateIntensiveCourse(IntensiveCourse course) {
    _coursesRepo.updateIntensiveCourse(course);
    notifyListeners();
  }

  void deleteIntensiveCourse(String courseId) {
    recordDeletedId(courseId);
    _coursesRepo.deleteIntensiveCourse(courseId);
    notifyListeners();
  }

  // ==========================================
  // Initiatives & Independent Attendance
  // ==========================================
  List<Initiative> getInitiatives({
    String? mosqueId,
    String? sheikhId,
    bool activeOnly = false,
  }) =>
      _initiativesRepo.getInitiatives(
        mosqueId: mosqueId,
        sheikhId: sheikhId,
        activeOnly: activeOnly,
      );

  List<Initiative> getInitiativesForStudent(
    Student student, {
    bool activeOnly = false,
  }) =>
      _initiativesRepo.getInitiativesForStudent(
        student,
        activeOnly: activeOnly,
      );

  Initiative? getInitiativeById(String id) =>
      _initiativesRepo.getInitiativeById(id);

  List<Student> getStudentsForInitiative(Initiative initiative) =>
      _initiativesRepo.getStudentsForInitiative(initiative);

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
    final initiative = _initiativesRepo.addInitiative(
      mosqueId: mosqueId,
      name: name,
      description: description,
      isOpenEnded: isOpenEnded,
      startDate: startDate,
      endDate: endDate,
      daysOfWeek: daysOfWeek,
      timingType: timingType,
      prayerName: prayerName,
      prayerRelation: prayerRelation,
      customStartTime: customStartTime,
      customEndTime: customEndTime,
      sheikhIds: sheikhIds,
      halaqaIds: halaqaIds,
      studentIds: studentIds,
      enableAttendancePoints: enableAttendancePoints,
      presentPoints: presentPoints,
      latePoints: latePoints,
      absentPoints: absentPoints,
    );
    notifyListeners();
    return initiative;
  }

  void updateInitiative(Initiative initiative) {
    _initiativesRepo.updateInitiative(initiative);
    notifyListeners();
  }

  void toggleInitiativeActive(String initiativeId, bool isActive) {
    _initiativesRepo.toggleInitiativeActive(initiativeId, isActive);
    notifyListeners();
  }

  void deleteInitiative(String initiativeId) {
    recordDeletedId(initiativeId);
    _initiativesRepo.deleteInitiative(initiativeId);
    notifyListeners();
  }

  List<InitiativeAttendanceRecord> getInitiativeAttendanceForDate(
    String initiativeId,
    String sessionDate,
  ) =>
      _initiativesRepo.getInitiativeAttendanceForDate(initiativeId, sessionDate);

  void recordInitiativeAttendance({
    required String initiativeId,
    required String studentId,
    required String sessionDate,
    required String status,
    String? recordedBy,
    String? notes,
  }) {
    _initiativesRepo.recordInitiativeAttendance(
      initiativeId: initiativeId,
      studentId: studentId,
      sessionDate: sessionDate,
      status: status,
      recordedBy: recordedBy,
      notes: notes,
    );
    notifyListeners();
  }

  void clearInitiativeAttendance({
    required String initiativeId,
    required String studentId,
    required String sessionDate,
    String? recordedBy,
  }) {
    _initiativesRepo.clearInitiativeAttendance(
      initiativeId: initiativeId,
      studentId: studentId,
      sessionDate: sessionDate,
      recordedBy: recordedBy,
    );
    notifyListeners();
  }

  Map<String, dynamic> getStudentInitiativeSummary(
    String studentId,
    String initiativeId, {
    DateTime? now,
  }) =>
      _initiativesRepo.getStudentInitiativeSummary(
        studentId,
        initiativeId,
        now: now,
      );

  List<Map<String, dynamic>> getInitiativeRankings({
    required String initiativeId,
    String? halaqaId,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? now,
  }) =>
      _initiativesRepo.getInitiativeRankings(
        initiativeId: initiativeId,
        halaqaId: halaqaId,
        startDate: startDate,
        endDate: endDate,
        now: now,
      );

  // ==========================================
  // Smart Session Timing Detection
  // ==========================================
  Map<String, dynamic> detectSessionTimingMode({
    required String halaqaId,
    String? studentId,
    DateTime? currentTime,
  }) =>
      _coursesRepo.detectSessionTimingMode(
        halaqaId: halaqaId,
        studentId: studentId,
        currentTime: currentTime,
      );

  // ==========================================
  // Trips & Outings Management
  // ==========================================
  List<Trip> getTrips({String? mosqueId, String? studentId, String? halaqaId}) =>
      _tripsRepo.getTrips(
        mosqueId: mosqueId,
        studentId: studentId,
        halaqaId: halaqaId,
      );

  Trip addTrip({
    required String mosqueId,
    required String title,
    required String destination,
    required DateTime tripDate,
    String meetingTime = '08:00 صباحاً',
    DateTime? deadlineDate,
    String? description,
    String requiredItems = 'لباس مريح، مصحف جيب، مياه وطعام خفيف',
    List<String> targetHalaqaIds = const [],
    List<String> targetStudentIds = const [],
    int costPoints = 0,
  }) {
    final trip = _tripsRepo.addTrip(
      mosqueId: mosqueId,
      title: title,
      destination: destination,
      tripDate: tripDate,
      meetingTime: meetingTime,
      deadlineDate: deadlineDate,
      description: description,
      requiredItems: requiredItems,
      targetHalaqaIds: targetHalaqaIds,
      targetStudentIds: targetStudentIds,
      costPoints: costPoints,
    );
    notifyListeners();
    return trip;
  }

  void updateTrip(Trip trip) {
    _tripsRepo.updateTrip(trip);
    notifyListeners();
  }

  void deleteTrip(String tripId) {
    recordDeletedId(tripId);
    _tripsRepo.deleteTrip(tripId);
    notifyListeners();
  }

  // ==========================================
  // Recitation Tracks & Custom Subjects
  // ==========================================
  List<RecitationTrack> getRecitationTracks({
    String? mosqueId,
    String? halaqaId,
    bool activeOnly = true,
  }) =>
      _tracksRepo.getRecitationTracks(
        mosqueId: mosqueId,
        halaqaId: halaqaId,
        activeOnly: activeOnly,
      );

  RecitationTrack addRecitationTrack({
    required String mosqueId,
    required String name,
    String category = 'custom',
    String unitLabel = 'حديث',
    int totalUnits = 40,
    int pointsPerUnit = 2,
    bool isActive = true,
    List<String> targetHalaqaIds = const [],
    String? sheikhId,
  }) {
    final track = _tracksRepo.addRecitationTrack(
      mosqueId: mosqueId,
      name: name,
      category: category,
      unitLabel: unitLabel,
      totalUnits: totalUnits,
      pointsPerUnit: pointsPerUnit,
      isActive: isActive,
      targetHalaqaIds: targetHalaqaIds,
      sheikhId: sheikhId,
    );
    notifyListeners();
    return track;
  }

  void updateRecitationTrack(RecitationTrack track) {
    _tracksRepo.updateRecitationTrack(track);
    notifyListeners();
  }

  void deleteRecitationTrack(String trackId) {
    recordDeletedId(trackId);
    _tracksRepo.deleteRecitationTrack(trackId);
    notifyListeners();
  }

  SubjectRecitationRecord recordSubjectRecitation({
    required String studentId,
    String? halaqaId,
    String? sheikhId,
    required String trackId,
    required String trackName,
    required int fromUnit,
    required int toUnit,
    required int pointsEarned,
    String? courseId,
    String? notes,
    bool countsTowardsStatistics = true,
  }) {
    final rec = _tracksRepo.recordSubjectRecitation(
      studentId: studentId,
      halaqaId: halaqaId,
      sheikhId: sheikhId,
      trackId: trackId,
      trackName: trackName,
      fromUnit: fromUnit,
      toUnit: toUnit,
      pointsEarned: pointsEarned,
      courseId: courseId,
      notes: notes,
      countsTowardsStatistics: countsTowardsStatistics,
    );
    notifyListeners();
    return rec;
  }

  Map<String, dynamic> getStudentSubjectProgress(
      String studentId, String trackId) =>
      _tracksRepo.getStudentSubjectProgress(studentId, trackId);

  List<Map<String, dynamic>> getAllStudentSubjectProgresses(
      String studentId) =>
      _tracksRepo.getAllStudentSubjectProgresses(studentId);

  // ==========================================
  // Super Admin & Registration Management
  // ==========================================

  /// جدول الصلاحية: صف واحد لكل مشرف عام، محمي بـ RLS بحيث لا يقرأ المستخدم
  /// إلا صفه هو، ولا يستطيع أحد الكتابة فيه عبر واجهة الـ API إطلاقاً.
  static const String _superAdminsTable = 'super_admins';

  /// يتحقق أن المستخدم المسجَّل دخوله يملك فعلاً صلاحية المشرف العام.
  ///
  /// القرار يصدر من الخادم لا من التطبيق: سياسة RLS هي التي تحدد ما إذا كان
  /// الصف مرئياً، فلا ينفع تزوير أي شيء من جهة العميل.
  Future<bool> _verifySuperAdminRole(SupabaseClient client, String userId) async {
    final row = await client
        .from(_superAdminsTable)
        .select('user_id')
        .eq('user_id', userId)
        .maybeSingle();
    return row != null;
  }

  void _activateSuperAdminSession() {
    final alreadyActive = _authSessionRepo.currentSession?.role == 'super_admin';
    if (!alreadyActive) {
      _authSessionRepo.setRoleSession(ActiveSession(
        role: 'super_admin',
        code: 'SUPER-ADMIN-ROOT',
        name: 'المشرف العام',
      ));
    }
  }

  /// يستعيد جلسة المشرف العام عند الإقلاع ويثبت بقاءها دائماً على هذا الجهاز.
  /// طالما تمت المصادقة بنجاح مسبقاً، تظل الصلاحية محفوظة ومفعلة للأبد،
  /// ولا تُجرَّد إلا إذا قام المطور شخصياً بحذف السجل من جدول super_admins في الباك إند
  /// أو عند تسجيل الخروج اليدوي من اللوحة.
  Future<void> restoreSuperAdminSessionIfNeeded() async {
    _watchSuperAdminAuthState();

    if (!_localDataSource.isSuperAdminAuthenticated) return;

    // تفعيل الجلسة فوراً بدون تأخير اعتماداً على التوثيق الدائم للجهاز
    _activateSuperAdminSession();
    notifyListeners();

    // التحقق السحابي في الخلفية: فقط إذا كان الاتصال متاحاً، نتأكد أن الصلاحية لم تُجرّد من الباك إند
    unawaited(_verifyBackendSuperAdminStatus());
  }

  /// يتحقق سحابياً في الخلفية من بقاء صلاحية المشرف العام في جدول super_admins.
  /// لا يسقط التوثيق أبداً بسبب انقطاع الإنترنت أو انتهاء التوكن المؤقت،
  /// بل فقط وفقط إذا استجاب السيرفر صراحة بأن المستخدم لم يعد موجوداً في جدول المشرفين.
  Future<void> _verifyBackendSuperAdminStatus() async {
    final client = _remoteDataSource.client;
    if (client == null) return;

    try {
      await _remoteDataSource.waitForSessionRestore(timeout: const Duration(seconds: 4));
      final user = client.auth.currentUser;
      if (user == null) {
        // انقطاع إنترنت أو توكن مؤقت يحتاج تجديد، نحافظ على التوثيق كما هو
        return;
      }

      final isStillSuper = await _verifySuperAdminRole(client, user.id);
      if (!isStillSuper) {
        // المطور قام شخصياً بتجريد المستخدم من جدول super_admins بالباك إند
        debugPrint('⛔ تم تجريد صلاحية المشرف العام من الباك إند (قاعدة البيانات)');
        _localDataSource.isSuperAdminAuthenticated = false;
        await _localDataSource.saveToStorage();
        _authSessionRepo.disconnectRole('super_admin');
        notifyListeners();
      }
    } catch (e) {
      debugPrint('ℹ️ تعذر التحقق من صلاحية المشرف العام في الباك إند: $e');
    }
  }

  StreamSubscription<AuthState>? _superAdminAuthSub;

  /// يربط جلسة المشرف العام بحالة المصادقة الحقيقية طوال عمر التطبيق.
  void _watchSuperAdminAuthState() {
    final client = _remoteDataSource.client;
    if (client == null || _superAdminAuthSub != null) return;

    _superAdminAuthSub = client.auth.onAuthStateChange.listen((state) {
      // لا نسقط التوثيق المحلي إطلاقاً عند حدث signedOut التلقائي، لأن التوكن ينتهي كل ساعة
      // وأي انقطاع إنترنت يطلق signedOut. التجريد يتم يدوياً عبر disconnectRole أو تجريد الباك إند.
      if (state.event == AuthChangeEvent.signedOut) {
        return;
      }

      if (state.session == null) return;
      if (!_localDataSource.isSuperAdminAuthenticated) return;
      if (_authSessionRepo.currentSession?.role == 'super_admin') return;

      _activateSuperAdminSession();
      notifyListeners();
    });
  }

  /// تسجيل دخول المشرف العام عبر Supabase Auth.
  ///
  /// كلمة السر لا تُخزَّن في التطبيق ولا تُقارَن محلياً: يتحقق منها خادم
  /// Supabase مقابل تجزئة مُملّحة، ثم تُفحص الصلاحية من جدول محمي بـ RLS.
  Future<SuperAdminLoginResult> superAdminLoginAsync(String email, String password) async {
    final client = _remoteDataSource.client;
    if (client == null) return SuperAdminLoginResult.unavailable;

    try {
      final res = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = res.user;
      if (user == null) return SuperAdminLoginResult.invalidCredentials;

      if (!await _verifySuperAdminRole(client, user.id)) {
        // حساب صحيح لكنه لا يملك الصلاحية: لا نُبقي جلسته مفتوحة
        await client.auth.signOut();
        return SuperAdminLoginResult.notAuthorized;
      }

      _activateSuperAdminSession();
      _localDataSource.isSuperAdminAuthenticated = true;
      await _localDataSource.saveToStorage();
      notifyListeners();
      return SuperAdminLoginResult.success;
    } on AuthException catch (e) {
      debugPrint('⚠️ فشل دخول المشرف العام: ${e.message}');
      return SuperAdminLoginResult.invalidCredentials;
    } catch (e) {
      debugPrint('⚠️ تعذر الوصول لخادم المصادقة: $e');
      return SuperAdminLoginResult.unavailable;
    }
  }


  // ---- أكواد تسجيل المساجد: مخزّنة سحابياً ليراها كل أجهزة المشرف العام ----
  static const String _tokensTable = 'registration_tokens';

  /// يعيد بناء قائمتي الأكواد النشطة وسجل الاستخدام من صفوف Supabase
  void _applyRemoteTokens(List<Map<String, dynamic>> rows) {
    final active = <String>[];
    final history = <Map<String, dynamic>>[];

    for (final row in rows) {
      final token = (row['id'] ?? '').toString().trim();
      if (token.isEmpty) continue;

      if (row['is_used'] == true) {
        history.add({
          'token': token,
          'mosqueName': (row['mosque_name'] ?? 'مسجد جديد').toString(),
          'mosqueAddress': (row['mosque_address'] ?? '').toString(),
          'mosqueAccessCode': (row['mosque_access_code'] ?? '').toString(),
          'timestamp': (row['used_at'] ?? row['created_at'] ?? DateTime.now().toIso8601String()).toString(),
        });
      } else if (!_syncQueueManager.isPendingDelete(_tokensTable, token)) {
        active.add(token);
      }
    }

    // الإبقاء على الأكواد المولّدة محلياً والتي لم تُرفع بعد (وضع عدم الاتصال)
    for (final local in _localDataSource.registrationTokens) {
      if (!active.contains(local) && _syncQueueManager.isPendingUpsert(_tokensTable, local)) {
        active.add(local);
      }
    }

    history.sort((a, b) => (a['timestamp'] as String).compareTo(b['timestamp'] as String));

    _localDataSource.registrationTokens
      ..clear()
      ..addAll(active);
    _localDataSource.tokenUsageHistory
      ..clear()
      ..addAll(history);
  }

  /// ترحيل الأكواد المحفوظة محلياً إلى السحابة عند إنشاء الجدول لأول مرة
  Future<void> _uploadLocalTokensToCloud() async {
    for (final t in _localDataSource.registrationTokens) {
      await _remoteDataSource.upsert(_tokensTable, {'id': t, 'is_used': false});
    }
    for (final h in _localDataSource.tokenUsageHistory) {
      final id = (h['token'] ?? '').toString();
      if (id.isEmpty) continue;
      await _remoteDataSource.upsert(_tokensTable, {
        'id': id,
        'is_used': true,
        'mosque_name': h['mosqueName'],
        'mosque_address': h['mosqueAddress'],
        'mosque_access_code': h['mosqueAccessCode'],
        'used_at': h['timestamp'],
      });
    }
  }

  /// يسحب أكواد التسجيل وسجلها من Supabase ليظهر نفس المحتوى على كل أجهزة المشرف العام
  Future<void> syncRegistrationTokens() async {
    try {
      final rows = await _remoteDataSource.fetchTable(_tokensTable);
      // الجدول غير منشأ أو لا يوجد اتصال: نُبقي النسخة المحلية كما هي
      if (rows == null) return;

      if (rows.isEmpty &&
          (_localDataSource.registrationTokens.isNotEmpty ||
              _localDataSource.tokenUsageHistory.isNotEmpty)) {
        await _uploadLocalTokensToCloud();
        final refreshed = await _remoteDataSource.fetchTable(_tokensTable);
        if (refreshed != null) _applyRemoteTokens(refreshed);
      } else {
        _applyRemoteTokens(rows);
      }

      await _localDataSource.saveToStorage();
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ syncRegistrationTokens error: $e');
    }
  }

  Future<String> generateRegistrationToken() async {
    final token =
        '${AccessCodeGenerator.registrationPrefix}${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}-${_localDataSource.mosques.length + 1}';
    final row = {
      'id': token,
      'is_used': false,
      'created_at': DateTime.now().toIso8601String(),
    };

    _localDataSource.registrationTokens.add(token);
    await _localDataSource.saveToStorage();
    notifyListeners();

    try {
      await _remoteDataSource.upsert(_tokensTable, row);
    } catch (_) {
      _syncQueueManager.queueSync(
        table: _tokensTable,
        action: 'upsert',
        data: row,
        id: token,
        remoteDataSource: _remoteDataSource,
      );
    }
    return token;
  }

  /// يتحقق من الكود عبر السحابة أولاً، حتى ينجح مسح باركود مولَّد على جهاز
  /// المشرف العام من جهاز مدير المسجد الجديد.
  ///
  /// يميّز بين أسباب الفشل بدل إرجاع `false` مبهم: "غير موجود" و"مستخدم"
  /// و"تعذر الاتصال" حالات مختلفة تماماً، وخلطها كان يُخفي السبب الحقيقي.
  Future<RegistrationTokenCheck> checkRegistrationToken(String token) async {
    final clean = token.trim().toUpperCase();
    if (clean.isEmpty) return RegistrationTokenCheck.notFound;

    final client = _remoteDataSource.client;
    if (client != null) {
      try {
        final row = await client
            .from(_tokensTable)
            .select('id, is_used')
            .eq('id', clean)
            .maybeSingle();

        if (row == null) return RegistrationTokenCheck.notFound;
        if (row['is_used'] == true) return RegistrationTokenCheck.alreadyUsed;

        if (!_localDataSource.registrationTokens.contains(clean)) {
          _localDataSource.registrationTokens.add(clean);
          await _localDataSource.saveToStorage();
          notifyListeners();
        }
        return RegistrationTokenCheck.valid;
      } catch (e) {
        // تعذر الوصول للسحابة: لا نحكم بأن الكود خاطئ، بل نجرّب النسخة المحلية
        debugPrint('⚠️ تعذر التحقق من الكود عبر السحابة: $e');
      }
    }

    // احتياطي دون اتصال: ينجح فقط إذا وُلّد الكود على هذا الجهاز نفسه
    if (_localDataSource.registrationTokens.contains(clean)) {
      return RegistrationTokenCheck.valid;
    }
    return RegistrationTokenCheck.unreachable;
  }

  /// غلاف منطقي مبسّط للاستدعاءات التي تحتاج نعم/لا فقط.
  Future<bool> verifyRegistrationToken(String token) async =>
      await checkRegistrationToken(token) == RegistrationTokenCheck.valid;

  Future<void> consumeRegistrationToken({
    required String token,
    required String mosqueName,
    required String mosqueAddress,
    required String mosqueAccessCode,
  }) async {
    final clean = token.trim().toUpperCase();
    final usedAt = DateTime.now().toIso8601String();

    _localDataSource.registrationTokens.remove(clean);
    _localDataSource.tokenUsageHistory.removeWhere((h) => h['token'] == clean);
    _localDataSource.tokenUsageHistory.add({
      'token': clean,
      'mosqueName': mosqueName,
      'mosqueAddress': mosqueAddress,
      'mosqueAccessCode': mosqueAccessCode,
      'timestamp': usedAt,
    });
    await _localDataSource.saveToStorage();
    notifyListeners();

    final row = {
      'id': clean,
      'is_used': true,
      'mosque_name': mosqueName,
      'mosque_address': mosqueAddress,
      'mosque_access_code': mosqueAccessCode,
      'used_at': usedAt,
    };
    try {
      await _remoteDataSource.upsert(_tokensTable, row);
    } catch (_) {
      _syncQueueManager.queueSync(
        table: _tokensTable,
        action: 'upsert',
        data: row,
        id: clean,
        remoteDataSource: _remoteDataSource,
      );
    }
  }

  List<String> getRegistrationTokens() => _localDataSource.registrationTokens;

  List<Map<String, dynamic>> getTokenUsageHistory() => _localDataSource.tokenUsageHistory;

  Future<void> deleteRegistrationToken(String token) async {
    final clean = token.trim().toUpperCase();
    _localDataSource.registrationTokens.removeWhere((t) => t == token || t == clean);
    await _localDataSource.saveToStorage();
    notifyListeners();

    try {
      await _remoteDataSource.delete(_tokensTable, matchingColumn: 'id', matchingValue: clean);
    } catch (_) {
      _syncQueueManager.queueSync(
        table: _tokensTable,
        action: 'delete',
        data: {'id': clean},
        id: clean,
        remoteDataSource: _remoteDataSource,
      );
    }
  }

  Future<void> deleteHistoryItem(int index) async {
    if (index < 0 || index >= _localDataSource.tokenUsageHistory.length) return;

    final removed = _localDataSource.tokenUsageHistory.removeAt(index);
    await _localDataSource.saveToStorage();
    notifyListeners();

    final id = (removed['token'] ?? '').toString();
    if (id.isEmpty) return;
    try {
      await _remoteDataSource.delete(_tokensTable, matchingColumn: 'id', matchingValue: id);
    } catch (_) {
      _syncQueueManager.queueSync(
        table: _tokensTable,
        action: 'delete',
        data: {'id': id},
        id: id,
        remoteDataSource: _remoteDataSource,
      );
    }
  }

  Future<void> masterResetAllData() async {
    // 1. Clear Local Storage
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear(); // Complete wipe of all keys
    _localDataSource.forgetWrittenValues();

    // 2. Clear In-Memory Cache
    _localDataSource.mosques.clear();
    _localDataSource.sheikhs.clear();
    _localDataSource.halaqat.clear();
    _localDataSource.students.clear();
    _localDataSource.communityEvents.clear();
    _localDataSource.pointsLogs.clear();
    _localDataSource.competitions.clear();
    _localDataSource.memorizationRecords.clear();
    _localDataSource.attendanceRecords.clear();
    _localDataSource.messages.clear();
    _localDataSource.rewards.clear();
    _localDataSource.redemptions.clear();
    _localDataSource.intensiveCourses.clear();
    _localDataSource.trips.clear();
    _localDataSource.recitationTracks.clear();
    _localDataSource.subjectRecitationRecords.clear();
    _localDataSource.initiatives.clear();
    _localDataSource.initiativeAttendanceRecords.clear();
    _localDataSource.registrationTokens.clear();
    _localDataSource.tokenUsageHistory.clear();
    _localDataSource.currentSession = null;
    _localDataSource.savedSessions.clear();

    // 3. Clear Remote Database (Supabase)
    final tables = [
      'mosques', 'sheikhs', 'halaqat', 'students', 'community_events',
      'memorization_records', 'attendance', 'messages', 'rewards',
      'redemptions', 'intensive_courses', 'trips', 'recitation_tracks',
      'subject_recitation_records', 'initiatives', 'initiative_attendance', 'registration_tokens'
    ];

    for (final table in tables) {
      try {
        await _remoteDataSource.client?.from(table).delete().neq('id', '0');
      } catch (_) {}
    }

    notifyListeners();
  }
}

/// حصيلة جلب بالنطاق لدورة مزامنة واحدة.
class _ScaledPull {
  final SyncScope scope;

  /// `null` لنطاق فارغ (زائر أو مشرف عام): لا شيء يُجلب.
  final ScaledSyncResult? result;

  /// تعثّر عابر: تُترك الدورة كاملة.
  final bool skip;

  const _ScaledPull(this.scope, this.result) : skip = false;
  const _ScaledPull.skip(this.scope)
      : result = null,
        skip = true;

  /// بترتيب `DataService._resultTableOrder`: `null` للجدول الذي لم يتغير فيه شيء.
  List<List<Map<String, dynamic>>?> toResultsList() => [
        for (final table in DataService._resultTableOrder) result?.rows[table],
      ];
}
