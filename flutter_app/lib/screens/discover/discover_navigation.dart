import 'package:flutter/foundation.dart';

/// إشارة خفيفة للتنقل المباشر بين الصفحات الثلاث داخل شاشة الفعاليات:
/// 0 = مجالس العلم، 1 = الدروس المسجلة، 2 = التبرع للمساجد.
class DiscoverNavigation {
  DiscoverNavigation._();

  static const int lessonsPage = 0;
  static const int archivePage = 1;
  static const int donationsPage = 2;

  /// يضبطها الشريط العلوي (مثلاً زر «التبرع») فتنتقل شاشة الفعاليات فوراً إليها.
  static final ValueNotifier<int?> requestedPage = ValueNotifier<int?>(null);

  /// الصفحة النشطة حالياً داخل شاشة الفعاليات (ليعرف زر «التبرع» إن كان مفتوحاً).
  static final ValueNotifier<int> currentPage = ValueNotifier<int>(lessonsPage);
}
