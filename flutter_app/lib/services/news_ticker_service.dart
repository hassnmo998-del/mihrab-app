import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_colors.dart';
import '../data/datasources/supabase_remote_datasource.dart';
import 'install_presence.dart';

typedef NewsTickerRpc = Future<dynamic> Function(
  String function,
  Map<String, dynamic> body,
);

enum NewsTickerError {
  empty,
  tooLong,
  invalidRange,
  invalidImpressions,
  invalidColor,
  wrongSecret,
  tooManyAttempts,
  unavailable,
}

class NewsTickerException implements Exception {
  final NewsTickerError error;
  const NewsTickerException(this.error);

  @override
  String toString() => 'NewsTickerException($error)';
}

/// إعدادات الشريط الإخباري عن بُعد (تُضبط من لوحة المالك بكلمة سر الخادم).
@immutable
class NewsTickerConfig {
  final int revision;
  final bool enabled;
  final String text;
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// 0 يعني بلا حدّ (يظهر دائماً طوال المدة)، وأي رقم موجب يحدّد عدد مرات الظهور للجهاز.
  final int maxImpressions;

  /// `'theme'`, `'gold'`, `'emerald'`, `'red'`, `'white'` أو كود سداسي `#RRGGBB`.
  final String textColor;
  final DateTime? updatedAt;

  const NewsTickerConfig({
    required this.revision,
    required this.enabled,
    required this.text,
    this.startsAt,
    this.endsAt,
    this.maxImpressions = 0,
    this.textColor = 'theme',
    this.updatedAt,
  });

  factory NewsTickerConfig.empty() => const NewsTickerConfig(
        revision: 1,
        enabled: false,
        text: '',
      );

  factory NewsTickerConfig.fromJson(Map<String, dynamic> j) => NewsTickerConfig(
        revision: (j['revision'] as num?)?.toInt() ?? 1,
        enabled: j['enabled'] == true || j['active'] == true,
        text: (j['text'] ?? j['body'] ?? '').toString(),
        startsAt: _parseDate(j['starts_at']),
        endsAt: _parseDate(j['ends_at']),
        maxImpressions: (j['max_impressions'] as num?)?.toInt() ?? 0,
        textColor: (j['text_color'] ?? 'theme').toString(),
        updatedAt: _parseDate(j['updated_at']),
      );

  Map<String, dynamic> toJson() => {
        'revision': revision,
        'enabled': enabled,
        'text': text,
        'starts_at': startsAt?.toUtc().toIso8601String(),
        'ends_at': endsAt?.toUtc().toIso8601String(),
        'max_impressions': maxImpressions,
        'text_color': textColor,
        'updated_at': updatedAt?.toUtc().toIso8601String(),
      };

  static DateTime? _parseDate(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    return DateTime.tryParse(s)?.toLocal();
  }

  bool isWithinSchedule(DateTime now) {
    if (!enabled || text.trim().isEmpty) return false;
    if (startsAt != null && now.isBefore(startsAt!)) return false;
    if (endsAt != null && now.isAfter(endsAt!)) return false;
    return true;
  }

  /// يحوّل رمز اللون المحفوظ إلى لون فعلي واضح القراءة في الوضعين الفاتح والداكن.
  Color resolveTextColor(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    switch (textColor.toLowerCase()) {
      case 'theme':
        return isDark ? Colors.white : primary;
      case 'gold':
        return isDark ? const Color(0xFFF6D378) : const Color(0xFF9A6700);
      case 'emerald':
        return isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
      case 'red':
        return isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
      case 'white':
        return isDark ? Colors.white : AppColors.lightTextPrimary;
      default:
        final parsed = parseHexColor(textColor);
        if (parsed != null) return parsed;
        return isDark ? Colors.white : primary;
    }
  }

  static Color? parseHexColor(String value) {
    final clean = value.trim();
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(clean)) return null;
    final hex = int.tryParse(clean.substring(1), radix: 16);
    if (hex == null) return null;
    return Color(0xFF000000 | hex);
  }
}

/// خيارات الألوان الجاهزة للمطوّر في لوحة التحكم بالشريط الإخباري.
@immutable
class NewsTickerColorPreset {
  final String code;
  final String label;
  final Color swatch;

  const NewsTickerColorPreset({
    required this.code,
    required this.label,
    required this.swatch,
  });

  static const List<NewsTickerColorPreset> presets = [
    NewsTickerColorPreset(code: 'theme', label: 'لون الثيم', swatch: Color(0xFFDE935E)),
    NewsTickerColorPreset(code: 'gold', label: 'ذهبي', swatch: Color(0xFFE9BF5B)),
    NewsTickerColorPreset(code: 'white', label: 'أبيض/تلقائي', swatch: Color(0xFFF8FAFC)),
    NewsTickerColorPreset(code: 'emerald', label: 'زمردي', swatch: Color(0xFF10B981)),
    NewsTickerColorPreset(code: 'red', label: 'تنبيه أحمر', swatch: Color(0xFFEF4444)),
    NewsTickerColorPreset(code: '#38BDF8', label: 'سماوي', swatch: Color(0xFF38BDF8)),
    NewsTickerColorPreset(code: '#C084FC', label: 'بنفسجي', swatch: Color(0xFFC084FC)),
  ];
}

/// خدمة الشريط الإخباري عن بُعد:
/// - تجلب الشريط النشط من Supabase بصمت عند الإقلاع وعند العودة للتطبيق.
/// - تحفظ عدد مرات الظهور لكل مراجعة (`revision`) محلياً كي لا يتجاوز `maxImpressions`.
/// - توفّر أدوات قراءة وحفظ للمطوّر عبر كلمة السر نفسها لشاشة أرقام التطبيق.
class NewsTickerService extends ChangeNotifier {
  NewsTickerService._();

  static final NewsTickerService instance = NewsTickerService._();

  static const int maxLength = 500;
  static const String cacheKey = 'news_ticker_cache_v1';
  static const String seenRevisionKey = 'news_ticker_seen_rev_v1';
  static const String seenCountKey = 'news_ticker_seen_count_v1';

  @visibleForTesting
  static NewsTickerRpc rpc = _callRpc;

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  NewsTickerConfig? _config;
  bool _dismissedThisSession = false;
  int? _countedRevisionThisSession;

  NewsTickerConfig? get activeConfig {
    final cfg = _config;
    if (cfg == null || _dismissedThisSession) return null;
    if (!cfg.isWithinSchedule(clock())) return null;
    return cfg;
  }

  bool get isVisible => activeConfig != null;

  static Future<dynamic> _callRpc(String function, Map<String, dynamic> body) async {
    const key = SupabaseRemoteDataSource.defaultSupabaseAnonKey;
    final res = await http
        .post(
          Uri.parse('${SupabaseRemoteDataSource.defaultSupabaseUrl}/rest/v1/rpc/$function'),
          headers: {
            'apikey': key,
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw http.ClientException('HTTP ${res.statusCode}');
    }
    return jsonDecode(res.body);
  }

  static Future<dynamic> _call(String function, Map<String, dynamic> body) async {
    try {
      return await rpc(function, body);
    } on NewsTickerException {
      rethrow;
    } catch (_) {
      throw const NewsTickerException(NewsTickerError.unavailable);
    }
  }

  static void _throwIfError(dynamic res) {
    if (res is! Map || res['error'] == null) return;
    throw NewsTickerException(switch (res['error']) {
      'empty' => NewsTickerError.empty,
      'too_long' => NewsTickerError.tooLong,
      'invalid_range' => NewsTickerError.invalidRange,
      'invalid_impressions' => NewsTickerError.invalidImpressions,
      'invalid_color' => NewsTickerError.invalidColor,
      'wrong_secret' => NewsTickerError.wrongSecret,
      'too_many_attempts' => NewsTickerError.tooManyAttempts,
      _ => NewsTickerError.unavailable,
    });
  }

  /// يُنادى بصمت عند الإقلاع والعودة للتطبيق.
  Future<void> refresh({bool countImpression = true}) async {
    try {
      final res = await _call('news_ticker_active', const {});
      if (res is Map) {
        final active = res['active'] == true;
        if (!active) {
          await _clearCache();
          if (_config != null) {
            _config = null;
            notifyListeners();
          }
          return;
        }
        final cfg = NewsTickerConfig.fromJson(Map<String, dynamic>.from(res));
        await _saveCache(cfg);
        await _applyConfig(cfg, countImpression: countImpression);
      }
    } catch (_) {
      // عند انقطاع الإنترنت نعرض آخر نسخة مخزنة إن كانت لا تزال ضمن مدتها وعددها
      if (_config == null) {
        final cached = await _readCache();
        if (cached != null) {
          await _applyConfig(cached, countImpression: countImpression);
        }
      } else {
        // إعادة فحص انتهاء المدة محلياً
        if (!_config!.isWithinSchedule(clock())) {
          _config = null;
          notifyListeners();
        }
      }
    }
  }

  Future<void> _applyConfig(
    NewsTickerConfig cfg, {
    required bool countImpression,
  }) async {
    final now = clock();
    if (!cfg.isWithinSchedule(now)) {
      if (_config != null) {
        _config = null;
        notifyListeners();
      }
      return;
    }

    // إذا وصلت مراجعة جديدة نسمح بظهورها مجدداً حتى لو أغلق المستخدم المراجعة السابقة
    if (_config != null && _config!.revision != cfg.revision) {
      _dismissedThisSession = false;
      _countedRevisionThisSession = null;
    }

    if (cfg.maxImpressions > 0) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedRev = prefs.getInt(seenRevisionKey);
        int seen = savedRev == cfg.revision ? (prefs.getInt(seenCountKey) ?? 0) : 0;

        if (_countedRevisionThisSession != cfg.revision) {
          if (seen >= cfg.maxImpressions) {
            if (_config != null) {
              _config = null;
              notifyListeners();
            }
            return;
          }
          if (countImpression) {
            seen += 1;
            _countedRevisionThisSession = cfg.revision;
            await prefs.setInt(seenRevisionKey, cfg.revision);
            await prefs.setInt(seenCountKey, seen);
          }
        }
      } catch (_) {}
    }

    _config = cfg;
    notifyListeners();
  }

  /// إخفاء الشريط للجلسة الحالية فقط.
  void dismissForSession() {
    if (_dismissedThisSession) return;
    _dismissedThisSession = true;
    notifyListeners();
  }

  /// يُنادى من مؤقّت أو عند استئناف التطبيق لإخفاء الشريط فور انتهاء وقته.
  void revalidateSchedule() {
    final cfg = _config;
    if (cfg != null && !cfg.isWithinSchedule(clock())) {
      _config = null;
      notifyListeners();
    }
  }

  Future<void> _saveCache(NewsTickerConfig cfg) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cacheKey, jsonEncode(cfg.toJson()));
    } catch (_) {}
  }

  Future<void> _clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(cacheKey);
    } catch (_) {}
  }

  Future<NewsTickerConfig?> _readCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return NewsTickerConfig.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  // ───────────── إدارة المطوّر ─────────────

  static Future<NewsTickerConfig> adminGet(String secret) async {
    final res = await _call('news_ticker_admin_get', {
      'p_secret': InstallPresence.normalizeSecret(secret),
    });
    _throwIfError(res);
    if (res is! Map) throw const NewsTickerException(NewsTickerError.unavailable);
    return NewsTickerConfig.fromJson(Map<String, dynamic>.from(res));
  }

  static Future<NewsTickerConfig> adminSave({
    required String secret,
    required bool enabled,
    required String text,
    DateTime? startsAt,
    DateTime? endsAt,
    int maxImpressions = 0,
    String textColor = 'theme',
    bool resetImpressions = false,
  }) async {
    final trimmed = text.trim();
    if (enabled && trimmed.isEmpty) {
      throw const NewsTickerException(NewsTickerError.empty);
    }
    if (trimmed.length > maxLength) {
      throw const NewsTickerException(NewsTickerError.tooLong);
    }
    if (startsAt != null && endsAt != null && !endsAt.isAfter(startsAt)) {
      throw const NewsTickerException(NewsTickerError.invalidRange);
    }
    final res = await _call('news_ticker_admin_save', {
      'p_secret': InstallPresence.normalizeSecret(secret),
      'p_enabled': enabled,
      'p_body': trimmed,
      'p_starts_at': startsAt?.toUtc().toIso8601String(),
      'p_ends_at': endsAt?.toUtc().toIso8601String(),
      'p_max_impressions': maxImpressions.clamp(0, 1000),
      'p_text_color': textColor,
      'p_reset_impressions': resetImpressions,
    });
    _throwIfError(res);
    if (res is! Map) throw const NewsTickerException(NewsTickerError.unavailable);
    final saved = NewsTickerConfig.fromJson(Map<String, dynamic>.from(res));
    // تحديث فوري على جهاز المطوّر نفسه لمعاينة الشريط مباشرة
    instance._dismissedThisSession = false;
    instance._countedRevisionThisSession = null;
    if (saved.isWithinSchedule(clock())) {
      await instance._saveCache(saved);
      await instance._applyConfig(saved, countImpression: false);
    } else {
      await instance._clearCache();
      instance._config = null;
      instance.notifyListeners();
    }
    return saved;
  }

  @visibleForTesting
  void resetForTest({NewsTickerConfig? config, bool dismissed = false}) {
    _config = config;
    _dismissedThisSession = dismissed;
    _countedRevisionThisSession = null;
    notifyListeners();
  }
}
