import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حالة زر «؟» ونافذة التعريف الأولى وعدّادات رسائل التواصل غير المقروءة، محفوظة على الجهاز.
///
/// - [opened]: فتح المستخدم شاشة التعلّم مرة على الأقل (قبلها يومض الزر ليلفت النظر).
/// - [coachSeen]: ظهرت له نافذة التعريف (أو تخطّاها)، فلا تظهر ثانية.
/// - [unreadReplyCount]: عدد ردود المطوّر الجديدة التي لم يقرأها المستخدم بعد
///   (تُظهر شارة حمراء مع الرقم فوق أيقونة الإعدادات وداخل تبويب التواصل).
/// - [devInboxUnreadCount]: عدد رسائل المستخدمين غير المقروءة في بريد المطوّر
///   (تُظهر شارة حمراء مع الرقم فوق عنوان «منصة محراب» على جهاز المطوّر وحده).
class HelpState extends ChangeNotifier {
  HelpState._();

  static final HelpState instance = HelpState._();

  static const String openedKey = 'help_opened_v1';
  static const String coachKey = 'help_coach_seen_v1';

  bool loaded = false;
  bool opened = false;
  bool coachSeen = false;
  int unreadReplyCount = 0;
  int devInboxUnreadCount = 0;

  bool get unreadReply => unreadReplyCount > 0;

  /// لا يومض قبل أن تُقرأ الحالة من الجهاز (فلا وميض كاذب عند الإقلاع)، ولا يتأثر بردّ المطوّر لأن تنبيه الرد فوق الإعدادات وحدها.
  bool get shouldPulse => loaded && !opened;

  /// نافذة التعريف: بعد الإقلاع فقط ولمرة واحدة.
  bool get shouldShowCoach => loaded && !coachSeen;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      opened = prefs.getBool(openedKey) ?? false;
      coachSeen = prefs.getBool(coachKey) ?? false;
    } catch (_) {
      // بلا تخزين: نعدّه رآها كي لا نزعجه في كل فتحة
      opened = true;
      coachSeen = true;
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> markOpened() async {
    if (opened) return;
    opened = true;
    notifyListeners();
    await _save(openedKey);
  }

  Future<void> markCoachSeen() async {
    if (coachSeen) return;
    coachSeen = true;
    notifyListeners();
    await _save(coachKey);
  }

  void setUnreadReply(bool value) {
    setUnreadReplyCount(value ? (unreadReplyCount > 0 ? unreadReplyCount : 1) : 0);
  }

  void setUnreadReplyCount(int count) {
    final safe = count < 0 ? 0 : count;
    if (unreadReplyCount == safe) return;
    unreadReplyCount = safe;
    notifyListeners();
  }

  void setDevInboxUnreadCount(int count) {
    final safe = count < 0 ? 0 : count;
    if (devInboxUnreadCount == safe) return;
    devInboxUnreadCount = safe;
    notifyListeners();
  }

  Future<void> _save(String key) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(key, true);
    } catch (_) {}
  }

  @visibleForTesting
  void resetForTest({
    bool loaded = false,
    bool opened = false,
    bool coachSeen = false,
    bool unreadReply = false,
    int? unreadReplyCount,
    int devInboxUnreadCount = 0,
  }) {
    this.loaded = loaded;
    this.opened = opened;
    this.coachSeen = coachSeen;
    this.unreadReplyCount = unreadReplyCount ?? (unreadReply ? 1 : 0);
    this.devInboxUnreadCount = devInboxUnreadCount;
    notifyListeners();
  }
}
