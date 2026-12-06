import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_remote_datasource.dart';

/// Manages the persistent FIFO background synchronization queue (`pending_sync_queue`).
/// Queues offline mutations and processes them automatically when connectivity is available.
class OfflineSyncQueueManager {
  static const String queueKey = 'pending_sync_queue';

  /// ما رفضه الخادم نهائياً، يُحفظ للتشخيص (آخر مئة) بدل أن يختفي بلا أثر.
  static const String rejectedKey = 'sync_rejected_log';

  /// مهلة كل عملية رفع: اتصال معلّق لا يُبقي الطابور كله مشغولاً.
  static Duration requestTimeout = const Duration(seconds: 25);

  /// بعد هذا العدد من ردود الخادم بخطأ على سجل واحد، يُتخطّى في الجولة (ولا يُسقط)
  /// كي لا يحجز سجل واحد كل ما بعده.
  static int stuckAfter = 20;

  /// رسائل تقييد الخدمة / تجاوز الحصة / وضع القراءة فقط من بوابة الخادم.
  static bool _isRestrictionMessage(String text) {
    final msg = text.toLowerCase();
    return msg.contains('services restricted') ||
        msg.contains('service restriction') ||
        msg.contains('unable to serve requests') ||
        msg.contains('payment required') ||
        msg.contains('exceeded_egress_quota') ||
        msg.contains('exceeded_db_size_quota') ||
        msg.contains('exceeded_quota') ||
        (msg.contains('quota') && (msg.contains('exceeded') || msg.contains('used up') || msg.contains('restricted'))) ||
        msg.contains('read-only transaction') ||
        msg.contains('read only transaction') ||
        msg.contains('in a read-only');
  }

  /// هل الخطأ عابر (الشبكة مقطوعة، الخادم مشغول، تقييد الحصة المؤقت، مهلة)؟ السجل نفسه
  /// سليم وسيُقبل لاحقاً، فلا يُسقط من الطابور أبداً. غير العابر هو رفض الخادم للسجل ذاته.
  ///
  /// كان كل خطأ يُعدّ ثلاث مرات ثم يُسقط: تعديل أُجري بلا إنترنت يخرج من الطابور بعد
  /// أقل من دقيقة، ثم تحذفه المزامنة من الجهاز حين يعود الاتصال لأنه «غير موجود في
  /// السحابة ولا ينتظر الرفع».
  static bool isTransientError(Object error) {
    if (error is! PostgrestException) return true;
    final code = (error.code ?? '').trim().toUpperCase();
    final text = '${error.message} ${error.details ?? ''}';
    // رمز حالة HTTP (ثلاثة أرقام). رموز PostgreSQL خمسة محارف وقد تكون كلها أرقاماً.
    final status = code.length <= 3 ? int.tryParse(code) : null;
    if (status != null) {
      if (status >= 500 ||
          status == 0 ||
          status == 401 ||
          status == 402 ||
          status == 408 ||
          status == 429) {
        return true;
      }
      if (status == 403 && _isRestrictionMessage(text)) return true;
      return false;
    }
    // PostgREST: تعذّر الاتصال بقاعدة البيانات، انتهاء صلاحية الرمز
    if (const {'PGRST000', 'PGRST001', 'PGRST002', 'PGRST003', 'PGRST301', 'PGRST302'}.contains(code)) {
      return true;
    }
    // PostgreSQL: وضع القراءة فقط (25006)، انقطاع اتصال، موارد غير كافية، تعارض مؤقت،
    // إلغاء بمهلة، إيقاف الخادم
    if (code == '25006' ||
        code.startsWith('08') ||
        code.startsWith('53') ||
        code.startsWith('57') ||
        code.startsWith('40') ||
        code.startsWith('XX')) {
      return true;
    }
    if (code.isEmpty && _isRestrictionMessage(text)) return true;
    return false;
  }

  /// خطأ عام على مستوى الخادم/المشروع كله (تقييد الحصة 402، وضع القراءة فقط 25006،
  /// تحديد المعدل 429، خدمة غير متاحة 503): التخطي إلى العنصر التالي في الطابور مضمون
  /// الفشل ويهدر طلبات الخادم، فتتوقف الجولة فوراً مع إبقاء كل العناصر بترتيبها.
  static bool isServerWideTransientError(Object error) {
    if (error is! PostgrestException) return true;
    final code = (error.code ?? '').trim().toUpperCase();
    final text = '${error.message} ${error.details ?? ''}';
    if (code == '402' || code == '429' || code == '503' || code == '25006') {
      return true;
    }
    return _isRestrictionMessage(text);
  }

  /// هل سُجِّل هذا العنصر في `sync_rejected_log` بالخطأ بسبب تقييد الحصة (402) أو
  /// وضع القراءة فقط (25006) من نسخة أقدم لم تعدّه خطأً عابراً؟
  static bool _isRecoverableQuotaRejection(String errorText) {
    if (RegExp(r'\bcode:\s*(402|25006)\b', caseSensitive: false).hasMatch(errorText)) {
      return true;
    }
    return _isRestrictionMessage(errorText);
  }

  final List<Map<String, dynamic>> _pendingSyncQueue = [];
  bool _isProcessingQueue = false;

  /// Current snapshot of queued offline operations
  List<Map<String, dynamic>> get pendingQueue => List.unmodifiable(_pendingSyncQueue);

  /// Whether the queue is currently dispatching operations
  bool get isProcessingQueue => _isProcessingQueue;

  /// Loads pending sync queue from local SharedPreferences and automatically
  /// rescues any items mistakenly dropped into `sync_rejected_log` by older app
  /// builds during temporary Supabase quota/read-only restrictions (HTTP 402 / 25006).
  Future<void> loadQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString(queueKey);
      if (str != null) {
        final List list = jsonDecode(str);
        _pendingSyncQueue.clear();
        for (var item in list) {
          if (item is Map) {
            _pendingSyncQueue.add(Map<String, dynamic>.from(item));
          }
        }
      }
      await _rescueQuotaRejectedItems(prefs);
    } catch (_) {}
  }

  /// يعيد إلى الطابور أي سجل أُسقط سابقاً في `sync_rejected_log` فقط لأن الخادم كان
  /// مقيَّداً (402) أو للقراءة فقط (25006)، دون إحياء صف حُذف لاحقاً ودون استبدال
  /// تعديل أحدث ينتظر في الطابور.
  Future<void> _rescueQuotaRejectedItems(SharedPreferences prefs) async {
    final raw = prefs.getString(rejectedKey);
    if (raw == null || raw.isEmpty) return;
    final decoded = jsonDecode(raw);
    if (decoded is! List || decoded.isEmpty) return;

    final remaining = <dynamic>[];
    final rescued = <Map<String, dynamic>>[];

    for (final entry in decoded) {
      if (entry is! Map) {
        remaining.add(entry);
        continue;
      }
      final err = '${entry['error'] ?? ''}';
      final table = entry['table'];
      final action = entry['action'];
      final data = entry['data'];
      if (!_isRecoverableQuotaRejection(err) ||
          table is! String ||
          action is! String ||
          data is! Map) {
        remaining.add(entry);
        continue;
      }
      final id = entry['id']?.toString() ?? data['id']?.toString();
      // لا تُحيِ صفاً له أمر حذف أحدث في الطابور، ولا تكتب فوق تعديل أحدث منتظر
      if (id != null && id.isNotEmpty) {
        if (isPendingDelete(table, id)) continue;
        if (action != 'delete' && isPendingUpsert(table, id)) continue;
      }
      rescued.add({
        'table': table,
        'action': action,
        'data': Map<String, dynamic>.from(data),
        'id': id,
        'queued_at': entry['at']?.toString() ?? DateTime.now().toIso8601String(),
      });
    }

    if (rescued.isEmpty && remaining.length == decoded.length) return;

    if (rescued.isNotEmpty) {
      // العناصر المستعادة أقدم زمنياً من المنتظرة حالياً، فتُوضع قبلها بترتيبها الأصلي
      _pendingSyncQueue.insertAll(0, rescued);
      await prefs.setString(queueKey, jsonEncode(_pendingSyncQueue));
      debugPrint(
        '🔄 SyncQueue rescued ${rescued.length} item(s) previously dropped during quota/read-only restriction.',
      );
    }
    if (remaining.isEmpty) {
      await prefs.remove(rejectedKey);
    } else {
      await prefs.setString(rejectedKey, jsonEncode(remaining));
    }
  }

  /// Persists current sync queue to SharedPreferences
  Future<void> saveQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(queueKey, jsonEncode(_pendingSyncQueue));
    } catch (_) {}
  }

  /// رفض لأن السجل يشير إلى سجل غير موجود في الخادم (قيد المفتاح الأجنبي).
  static bool _isMissingParent(Object error) =>
      error is PostgrestException && (error.code ?? '').trim() == '23503';

  /// Enqueue an upsert or delete operation into the persistent FIFO queue
  void queueSync({
    required String table,
    // 'upsert' (whole row), 'patch' (listed columns only, row must exist), 'delete'
    required String action,
    required Map<String, dynamic> data,
    String? id,
    SupabaseRemoteDataSource? remoteDataSource,
  }) {
    // تطهير أي عمليات سابقة متعلقة بنفس المعرف عند ورود أمر حذف لمنع تضارب العمليات
    if (action == 'delete' && id != null) {
      _pendingSyncQueue.removeWhere(
        (item) => item['table'] == table && (item['id'] == id || item['data']?['id'] == id),
      );
      // تنفيذ الحذف الفوري المباشر سحابياً عند توفر الاتصال
      if (remoteDataSource != null) {
        remoteDataSource.delete(table, matchingColumn: 'id', matchingValue: id).catchError((e) {
          debugPrint('⚠️ Immediate delete failed ($table.$id): $e');
        });
      }
    }

    _pendingSyncQueue.add({
      'table': table,
      'action': action,
      'data': data,
      'id': id,
      'queued_at': DateTime.now().toIso8601String(),
    });
    saveQueue();

    // Trigger non-blocking background dispatch if remote data source provided
    if (remoteDataSource != null) {
      processQueue(remoteDataSource);
    }
  }

  /// فحص ما إذا كان العنصر يحمل أمر حذف معلق في طابور المزامنة
  bool isPendingDelete(String table, String id) {
    return _pendingSyncQueue.any(
      (item) => item['table'] == table && item['action'] == 'delete' && item['id'] == id,
    );
  }

  /// فحص ما إذا كان العنصر يحمل أمر إضافة أو تعديل معلق في طابور المزامنة
  bool isPendingUpsert(String table, String id) {
    return _pendingSyncQueue.any(
      (item) =>
          item['table'] == table &&
          (item['action'] == 'upsert' || item['action'] == 'patch') &&
          (item['id'] == id || item['data']?['id'] == id),
    );
  }

  /// Clears the entire in-memory queue
  void clearQueue() {
    _pendingSyncQueue.clear();
  }

  /// Process queue sequentially. A transient failure (no network, busy server,
  /// timeout) stops the loop and keeps every item, in order, for the next attempt.
  /// Only a row the server itself rejects is removed, and it is logged.
  Future<void> processQueue(SupabaseRemoteDataSource remoteDataSource) async {
    final client = remoteDataSource.client;
    if (client == null || _isProcessingQueue || _pendingSyncQueue.isEmpty) {
      return;
    }
    _isProcessingQueue = true;

    try {
      final toRemove = <Map<String, dynamic>>[];
      // صفوف تُخطّيت في هذه الجولة: ما بعدها لنفس الصف ينتظرها كي لا ينقلب الترتيب
      final heldRows = <String>{};
      for (final item in List.from(_pendingSyncQueue)) {
        final rowKey = '${item['table']}|${item['id'] ?? item['data']?['id']}';
        if (heldRows.contains(rowKey)) continue;
        try {
          final table = item['table'] as String;
          final action = item['action'] as String;
          final data = item['data'] as Map<String, dynamic>;
          final id = item['id'] as String?;

          if (action == 'upsert') {
            await remoteDataSource.upsert(table, data).timeout(requestTimeout);
          } else if (action == 'patch' && id != null) {
            // تحديث الأعمدة المرسلة فقط: الحفظ الكامل للصف كان يسمح لجهاز
            // بنسخة قديمة أن يعيد كتابة حقول غيّرها جهاز آخر (مثل ربط الفرع).
            await remoteDataSource
                .update(
                  table,
                  data,
                  matchingColumn: 'id',
                  matchingValue: id,
                )
                .timeout(requestTimeout);
          } else if (action == 'delete' && id != null) {
            await remoteDataSource
                .delete(table, matchingColumn: 'id', matchingValue: id)
                .timeout(requestTimeout);
          }
          toRemove.add(item);
        } catch (e) {
          debugPrint('⚠️ SyncQueue error processing table ${item['table']}: $e');
          if (isTransientError(e)) {
            // لا إنترنت أو الخادم مشغول/مقيَّد: يبقى العنصر وما بعده بترتيبهم للمحاولة التالية
            final retries = (item['retry_count'] as int? ?? 0) + 1;
            item['retry_count'] = retries;
            if (!isServerWideTransientError(e) &&
                e is PostgrestException &&
                retries >= stuckAfter) {
              // الخادم يردّ بخطأ على هذا السجل وحده منذ مدة: يبقى في الطابور ولا يحجز غيره
              heldRows.add(rowKey);
              continue;
            }
            break;
          }
          if (heldRows.isNotEmpty && _isMissingParent(e)) {
            // سجل يتبع سجلاً عالقاً تُخطّي في هذه الجولة (حركة نقاط لطالب لم يُرفع بعد):
            // رفضه سببه غياب أصله مؤقتاً لا عيب فيه، فيبقى معه ولا يُسقط.
            item['retry_count'] = (item['retry_count'] as int? ?? 0) + 1;
            heldRows.add(rowKey);
            continue;
          }
          // الخادم رفض السجل نفسه (بيانات لا يقبلها): إبقاؤه يحجز كل ما بعده.
          debugPrint('⚠️ SyncQueue dropping item rejected by the server for table ${item['table']} ($e)');
          await _logRejected(item, e);
          toRemove.add(item);
          continue;
        }
      }
      if (toRemove.isNotEmpty) {
        _pendingSyncQueue.removeWhere((i) => toRemove.contains(i));
      }
      // حفظ الطابور لحفظ عدادات المحاولات وعدم ضياعها
      await saveQueue();
    } catch (e) {
      debugPrint('⚠️ SyncQueue outer exception: $e');
    } finally {
      _isProcessingQueue = false;
    }
  }

  Future<void> _logRejected(Map<String, dynamic> item, Object error) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(rejectedKey);
      final log = raw == null ? <dynamic>[] : (jsonDecode(raw) as List);
      log.add({
        'table': item['table'],
        'action': item['action'],
        'id': item['id'] ?? item['data']?['id'],
        'error': error.toString(),
        'at': DateTime.now().toIso8601String(),
        'data': item['data'],
      });
      while (log.length > 100) {
        log.removeAt(0);
      }
      await prefs.setString(rejectedKey, jsonEncode(log));
    } catch (_) {}
  }

  /// ما رفضه الخادم من عمليات (للتشخيص).
  static Future<List<Map<String, dynamic>>> rejectedLog() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(rejectedKey);
      if (raw == null) return const [];
      return [for (final e in jsonDecode(raw) as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      return const [];
    }
  }
}

