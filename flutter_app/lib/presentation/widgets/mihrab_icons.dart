import 'dart:math' as math;

import 'package:flutter/material.dart';

/// أنواع الأيقونات المتجهة الملوّنة الاحترافية لمنصة محراب.
/// مرسومة برمجياً بدقة عالية (بلا إيموجي وبلا اعتماد على صور خارجية) فتعمل
/// بوضوح تام على أندرويد وويندوز والويب وبكل مقاسات الشاشة.
enum MihrabIconType {
  events,
  quran,
  athkar,
  library,
  adhan,
  mosqueAdmin,
  sheikh,
  student,
  champions,
  cashier,
  portal,
  donationHeart,
  search,
  filter,
  announceLesson,
  manageLessons,
  settingsGear,
  sunMode,
  moonMode,
  attendees,
  distancePin,
  scheduleRepeat,
  askQuestion,
  willAttend,
  audioWave,
}

/// أيقونة متجهة أحادية اللون (بلون الثيم) لامرأة محجّبة تدل على القسم النسائي بأناقة
/// دون ألوان متعددة أو إيموجي، ومتجانسة مع بقية أيقونات ترويسة الإدارة.
class MihrabHijabIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const MihrabHijabIcon({
    super.key,
    this.size = 20,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HijabWomanIconPainter(tint),
      ),
    );
  }
}

class _HijabWomanIconPainter extends CustomPainter {
  final Color color;

  const _HijabWomanIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.088).clamp(1.4, 2.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final softFill = Paint()
      ..color = color.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    // الخمار / الحجاب الخارجي (قوس الرأس ينساب بنعومة على الكتفين)
    final hijabOuter = Path()
      ..moveTo(s * 0.16, s * 0.88)
      ..cubicTo(s * 0.16, s * 0.70, s * 0.23, s * 0.62, s * 0.27, s * 0.44)
      ..cubicTo(s * 0.26, s * 0.21, s * 0.36, s * 0.10, s * 0.50, s * 0.10)
      ..cubicTo(s * 0.64, s * 0.10, s * 0.74, s * 0.21, s * 0.73, s * 0.44)
      ..cubicTo(s * 0.77, s * 0.62, s * 0.84, s * 0.70, s * 0.84, s * 0.88)
      ..quadraticBezierTo(s * 0.50, s * 0.94, s * 0.16, s * 0.88)
      ..close();

    // فتحة الوجه البيضوية البسيطة داخل الحجاب (بلا ملامح كرتونية)
    final faceRect = Rect.fromCenter(
      center: Offset(s * 0.50, s * 0.42),
      width: s * 0.31,
      height: s * 0.36,
    );
    final facePath = Path()..addOval(faceRect);

    // تظليل ناعم للخمار فقط (طرح فتحة الوجه ليبقى الحجاب واضحاً ومميزاً)
    final scarfFillPath =
        Path.combine(PathOperation.difference, hijabOuter, facePath);
    canvas.drawPath(scarfFillPath, softFill);
    canvas.drawPath(hijabOuter, stroke);
    canvas.drawPath(facePath, stroke);

    // ثنية لطيفة للخمار تحت الذقن نحو الكتف
    final drape = Path()
      ..moveTo(s * 0.36, s * 0.61)
      ..quadraticBezierTo(s * 0.50, s * 0.72, s * 0.68, s * 0.64);
    canvas.drawPath(drape, stroke..strokeWidth = (s * 0.072).clamp(1.2, 1.7));
  }

  @override
  bool shouldRepaint(covariant _HijabWomanIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// أيقونة متجهة ملوّنة احترافية متعددة الطبقات والظلال.
class MihrabColorIcon extends StatelessWidget {
  final MihrabIconType type;
  final double size;
  final bool active;

  const MihrabColorIcon(
    this.type, {
    super.key,
    this.size = 22,
    this.active = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MihrabIconPainter(type: type, isDark: isDark, active: active),
      ),
    );
  }
}

class _MihrabIconPainter extends CustomPainter {
  final MihrabIconType type;
  final bool isDark;
  final bool active;

  const _MihrabIconPainter({
    required this.type,
    required this.isDark,
    required this.active,
  });

  Color _tone(Color c) => active ? c : c.withValues(alpha: isDark ? 0.72 : 0.78);

  LinearGradient _grad(Color a, Color b) => LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [_tone(a), _tone(b)],
      );

  Paint _fillGrad(Rect rect, Color a, Color b) =>
      Paint()..shader = _grad(a, b).createShader(rect);

  Paint _fill(Color c) => Paint()..color = _tone(c);

  Paint _stroke(Color c, double w, {StrokeCap cap = StrokeCap.round}) => Paint()
    ..color = _tone(c)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = cap
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Offset.zero & size;

    switch (type) {
      case MihrabIconType.events:
        _paintEvents(canvas, s, rect);
      case MihrabIconType.quran:
        _paintQuran(canvas, s, rect);
      case MihrabIconType.athkar:
        _paintAthkar(canvas, s, rect);
      case MihrabIconType.library:
        _paintLibrary(canvas, s, rect);
      case MihrabIconType.adhan:
        _paintAdhan(canvas, s, rect);
      case MihrabIconType.mosqueAdmin:
        _paintMosqueAdmin(canvas, s, rect);
      case MihrabIconType.sheikh:
        _paintSheikh(canvas, s, rect);
      case MihrabIconType.student:
        _paintStudent(canvas, s, rect);
      case MihrabIconType.champions:
        _paintChampions(canvas, s, rect);
      case MihrabIconType.cashier:
        _paintCashier(canvas, s, rect);
      case MihrabIconType.portal:
        _paintPortal(canvas, s, rect);
      case MihrabIconType.donationHeart:
        _paintDonationHeart(canvas, s, rect);
      case MihrabIconType.search:
        _paintSearch(canvas, s, rect);
      case MihrabIconType.filter:
        _paintFilter(canvas, s, rect);
      case MihrabIconType.announceLesson:
        _paintAnnounceLesson(canvas, s, rect);
      case MihrabIconType.manageLessons:
        _paintManageLessons(canvas, s, rect);
      case MihrabIconType.settingsGear:
        _paintSettingsGear(canvas, s, rect);
      case MihrabIconType.sunMode:
        _paintSunMode(canvas, s, rect);
      case MihrabIconType.moonMode:
        _paintMoonMode(canvas, s, rect);
      case MihrabIconType.attendees:
        _paintAttendees(canvas, s, rect);
      case MihrabIconType.distancePin:
        _paintDistancePin(canvas, s, rect);
      case MihrabIconType.scheduleRepeat:
        _paintScheduleRepeat(canvas, s, rect);
      case MihrabIconType.askQuestion:
        _paintAskQuestion(canvas, s, rect);
      case MihrabIconType.willAttend:
        _paintWillAttend(canvas, s, rect);
      case MihrabIconType.audioWave:
        _paintAudioWave(canvas, s, rect);
    }
  }

  /// الفعاليات ومجالس العلم: بوق/مئذنة صوتية دافئة بأمواج ذهبية ومرجانية
  void _paintEvents(Canvas canvas, double s, Rect rect) {
    final horn = Path()
      ..moveTo(s * 0.24, s * 0.40)
      ..lineTo(s * 0.68, s * 0.18)
      ..quadraticBezierTo(s * 0.74, s * 0.16, s * 0.74, s * 0.24)
      ..lineTo(s * 0.74, s * 0.74)
      ..quadraticBezierTo(s * 0.74, s * 0.82, s * 0.68, s * 0.80)
      ..lineTo(s * 0.24, s * 0.60)
      ..close();
    canvas.drawPath(horn, _fillGrad(rect, const Color(0xFFF97316), const Color(0xFFEA580C)));

    // مقبض سفلي كحلي دافئ
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.27, s * 0.56, s * 0.13, s * 0.28), Radius.circular(s * 0.06)),
      _fill(const Color(0xFF7C2D12)),
    );
    // فوهة ذهبية أمامية
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.16, s * 0.37, s * 0.13, s * 0.26), Radius.circular(s * 0.06)),
      _fillGrad(rect, const Color(0xFFFDE047), const Color(0xFFD97706)),
    );
    // أمواج صوتية ذهبية
    canvas.drawArc(
      Rect.fromCenter(center: Offset(s * 0.76, s * 0.49), width: s * 0.26, height: s * 0.34),
      -0.75,
      1.5,
      false,
      _stroke(const Color(0xFFF59E0B), s * 0.08),
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(s * 0.77, s * 0.49), width: s * 0.42, height: s * 0.52),
      -0.65,
      1.3,
      false,
      _stroke(const Color(0xFFFBBF24), s * 0.07),
    );
  }

  /// القرآن الكريم: مصحف مفتوح بلون زمردي فاخر وإطار ذهبي وفاصل قرمزي
  void _paintQuran(Canvas canvas, double s, Rect rect) {
    // الغلاف الخلفي الزمردي
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.08, s * 0.20, s * 0.84, s * 0.64), Radius.circular(s * 0.12)),
      _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF047857)),
    );
    // الصفحتان الكريمتان
    final leftPage = Path()
      ..moveTo(s * 0.50, s * 0.25)
      ..quadraticBezierTo(s * 0.33, s * 0.18, s * 0.15, s * 0.24)
      ..lineTo(s * 0.15, s * 0.75)
      ..quadraticBezierTo(s * 0.33, s * 0.70, s * 0.50, s * 0.78)
      ..close();
    final rightPage = Path()
      ..moveTo(s * 0.50, s * 0.25)
      ..quadraticBezierTo(s * 0.67, s * 0.18, s * 0.85, s * 0.24)
      ..lineTo(s * 0.85, s * 0.75)
      ..quadraticBezierTo(s * 0.67, s * 0.70, s * 0.50, s * 0.78)
      ..close();
    canvas.drawPath(leftPage, _fill(const Color(0xFFFEF9E7)));
    canvas.drawPath(rightPage, _fill(const Color(0xFFFFFDF5)));

    // أسطر ذهبية دقيقة
    final linePaint = _stroke(const Color(0xFFD97706), s * 0.055);
    canvas.drawLine(Offset(s * 0.23, s * 0.38), Offset(s * 0.42, s * 0.40), linePaint);
    canvas.drawLine(Offset(s * 0.23, s * 0.52), Offset(s * 0.42, s * 0.54), linePaint);
    canvas.drawLine(Offset(s * 0.58, s * 0.40), Offset(s * 0.77, s * 0.38), linePaint);
    canvas.drawLine(Offset(s * 0.58, s * 0.54), Offset(s * 0.77, s * 0.52), linePaint);

    // شريط العلامة الذهبي/الأحمر في الوسط
    final ribbon = Path()
      ..moveTo(s * 0.46, s * 0.22)
      ..lineTo(s * 0.54, s * 0.22)
      ..lineTo(s * 0.54, s * 0.88)
      ..lineTo(s * 0.50, s * 0.81)
      ..lineTo(s * 0.46, s * 0.88)
      ..close();
    canvas.drawPath(ribbon, _fill(const Color(0xFFF59E0B)));
  }

  /// الأذكار: سبحة مضيئة فيروزية مع حبة إمام ذهبية وهالة سكينة
  void _paintAthkar(Canvas canvas, double s, Rect rect) {
    final center = Offset(s * 0.50, s * 0.46);
    final radius = s * 0.31;
    // خيط السبحة
    canvas.drawCircle(center, radius, _stroke(const Color(0xFF14B8A6).withValues(alpha: 0.45), s * 0.05));
    // حبات السبحة الملوّنة
    const count = 8;
    for (int i = 0; i < count; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / count);
      if (i == 4) continue; // موضع الشاهد السفلي
      final bx = center.dx + radius * math.cos(angle);
      final by = center.dy + radius * math.sin(angle);
      final beadColor = i.isEven ? const Color(0xFF0D9488) : const Color(0xFF2DD4BF);
      canvas.drawCircle(Offset(bx, by), s * 0.095, _fill(beadColor));
      canvas.drawCircle(Offset(bx - s * 0.025, by - s * 0.025), s * 0.028, _fill(Colors.white.withValues(alpha: 0.65)));
    }
    // الشاهد الذهبي والشرابة
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s * 0.50, s * 0.78), width: s * 0.14, height: s * 0.18), Radius.circular(s * 0.07)),
      _fillGrad(rect, const Color(0xFFFBBF24), const Color(0xFFD97706)),
    );
    canvas.drawLine(Offset(s * 0.50, s * 0.86), Offset(s * 0.50, s * 0.94), _stroke(const Color(0xFFF59E0B), s * 0.07));
    // نجمة قلبية في المنتصف
    canvas.drawCircle(center, s * 0.09, _fill(const Color(0xFFF59E0B)));
  }

  /// المكتبة: ثلاثة مجلدات تراثية ملوّنة (أزرق ملكي + زمردي + عنابي) بزخارف ذهبية
  void _paintLibrary(Canvas canvas, double s, Rect rect) {
    // كتاب 1 (يسار - أزرق ملكي)
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.12, s * 0.18, s * 0.23, s * 0.68), Radius.circular(s * 0.05)),
      _fillGrad(rect, const Color(0xFF3B82F6), const Color(0xFF1D4ED8)),
    );
    // كتاب 2 (وسط - زمردي)
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.39, s * 0.12, s * 0.23, s * 0.74), Radius.circular(s * 0.05)),
      _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF047857)),
    );
    // كتاب 3 (يمين - مائل بلون عنابي دافئ)
    canvas.save();
    canvas.translate(s * 0.75, s * 0.52);
    canvas.rotate(-0.16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * 0.22, height: s * 0.66), Radius.circular(s * 0.05)),
      _fillGrad(rect, const Color(0xFFF43F5E), const Color(0xFFBE123C)),
    );
    canvas.restore();

    // أشرطة ذهبية على كعوب الكتب
    final gold = _stroke(const Color(0xFFFDE047), s * 0.055);
    canvas.drawLine(Offset(s * 0.16, s * 0.34), Offset(s * 0.31, s * 0.34), gold);
    canvas.drawLine(Offset(s * 0.43, s * 0.28), Offset(s * 0.58, s * 0.28), gold);
    canvas.drawLine(Offset(s * 0.43, s * 0.72), Offset(s * 0.58, s * 0.72), gold);
    // رف سفلي دافئ
    canvas.drawLine(Offset(s * 0.08, s * 0.89), Offset(s * 0.92, s * 0.89), _stroke(const Color(0xFFD97706), s * 0.07));
  }

  /// الأذان: قبة ومئذنة ذهبية مع هلال وسماء غروب بنفسجية/كهرمانية
  void _paintAdhan(Canvas canvas, double s, Rect rect) {
    // قرص سماء الغروب خلف القبة
    canvas.drawCircle(
      Offset(s * 0.50, s * 0.48),
      s * 0.38,
      _fillGrad(rect, const Color(0xFF6366F1).withValues(alpha: 0.24), const Color(0xFFF59E0B).withValues(alpha: 0.28)),
    );
    // القبة الذهبية
    final dome = Path()
      ..moveTo(s * 0.22, s * 0.64)
      ..quadraticBezierTo(s * 0.22, s * 0.32, s * 0.50, s * 0.24)
      ..quadraticBezierTo(s * 0.78, s * 0.32, s * 0.78, s * 0.64)
      ..close();
    canvas.drawPath(dome, _fillGrad(rect, const Color(0xFFFBBF24), const Color(0xFFD97706)));
    // القاعدة الزمردية/الزرقاء الداكنة
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.16, s * 0.62, s * 0.68, s * 0.24), Radius.circular(s * 0.06)),
      _fillGrad(rect, const Color(0xFF0EA5E9), const Color(0xFF0369A1)),
    );
    // باب المحراب المضيء
    final door = Path()
      ..moveTo(s * 0.42, s * 0.86)
      ..lineTo(s * 0.42, s * 0.73)
      ..quadraticBezierTo(s * 0.50, s * 0.65, s * 0.58, s * 0.73)
      ..lineTo(s * 0.58, s * 0.86)
      ..close();
    canvas.drawPath(door, _fill(const Color(0xFFFEF08A)));
    // هلال صغير فوق القبة
    canvas.drawCircle(Offset(s * 0.50, s * 0.14), s * 0.075, _fill(const Color(0xFFF59E0B)));
    canvas.drawCircle(Offset(s * 0.47, s * 0.12), s * 0.06, _fill(isDark ? const Color(0xFF1C131A) : Colors.white));
  }

  /// إدارة المسجد: مسجد بقبّة زمردية وهلال ذهبي
  void _paintMosqueAdmin(Canvas canvas, double s, Rect rect) {
    final dome = Path()
      ..moveTo(s * 0.24, s * 0.56)
      ..quadraticBezierTo(s * 0.24, s * 0.26, s * 0.50, s * 0.20)
      ..quadraticBezierTo(s * 0.76, s * 0.26, s * 0.76, s * 0.56)
      ..close();
    canvas.drawPath(dome, _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF047857)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.16, s * 0.54, s * 0.68, s * 0.32), Radius.circular(s * 0.07)),
      _fillGrad(rect, const Color(0xFF34D399), const Color(0xFF059669)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.42, s * 0.65, s * 0.16, s * 0.21), Radius.circular(s * 0.08)),
      _fill(const Color(0xFFFDE047)),
    );
    canvas.drawCircle(Offset(s * 0.50, s * 0.13), s * 0.065, _fill(const Color(0xFFF59E0B)));
  }

  /// الحلقة (الشيخ): كتاب وقلم بنفسجي-ذهبي
  void _paintSheikh(Canvas canvas, double s, Rect rect) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.14, s * 0.18, s * 0.62, s * 0.68), Radius.circular(s * 0.10)),
      _fillGrad(rect, const Color(0xFF8B5CF6), const Color(0xFF6D28D9)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.22, s * 0.26, s * 0.46, s * 0.52), Radius.circular(s * 0.05)),
      _fill(const Color(0xFFF5F3FF)),
    );
    // قلم ذهبي مائل
    canvas.drawLine(Offset(s * 0.54, s * 0.72), Offset(s * 0.86, s * 0.30), _stroke(const Color(0xFFF59E0B), s * 0.11));
    canvas.drawCircle(Offset(s * 0.52, s * 0.74), s * 0.05, _fill(const Color(0xFFB45309)));
  }

  /// الطالب / الأبناء: قبعة تفوق سماوية وذهبية
  void _paintStudent(Canvas canvas, double s, Rect rect) {
    final cap = Path()
      ..moveTo(s * 0.50, s * 0.18)
      ..lineTo(s * 0.90, s * 0.38)
      ..lineTo(s * 0.50, s * 0.58)
      ..lineTo(s * 0.10, s * 0.38)
      ..close();
    canvas.drawPath(cap, _fillGrad(rect, const Color(0xFF38BDF8), const Color(0xFF0284C7)));
    final base = Path()
      ..moveTo(s * 0.26, s * 0.48)
      ..lineTo(s * 0.26, s * 0.70)
      ..quadraticBezierTo(s * 0.50, s * 0.84, s * 0.74, s * 0.70)
      ..lineTo(s * 0.74, s * 0.48)
      ..lineTo(s * 0.50, s * 0.60)
      ..close();
    canvas.drawPath(base, _fillGrad(rect, const Color(0xFF0369A1), const Color(0xFF1E3A8A)));
    canvas.drawLine(Offset(s * 0.84, s * 0.41), Offset(s * 0.84, s * 0.70), _stroke(const Color(0xFFF59E0B), s * 0.07));
    canvas.drawCircle(Offset(s * 0.84, s * 0.74), s * 0.065, _fill(const Color(0xFFFBBF24)));
  }

  /// الأبطال: كأس ذهبي لامع بقاعدة عنابية ونجمة
  void _paintChampions(Canvas canvas, double s, Rect rect) {
    // المقابض
    canvas.drawArc(
      Rect.fromLTWH(s * 0.11, s * 0.24, s * 0.22, s * 0.28),
      math.pi / 2,
      math.pi,
      false,
      _stroke(const Color(0xFFF59E0B), s * 0.08),
    );
    canvas.drawArc(
      Rect.fromLTWH(s * 0.67, s * 0.24, s * 0.22, s * 0.28),
      -math.pi / 2,
      math.pi,
      false,
      _stroke(const Color(0xFFF59E0B), s * 0.08),
    );
    // جسم الكأس الذهبي
    final cup = Path()
      ..moveTo(s * 0.24, s * 0.18)
      ..lineTo(s * 0.76, s * 0.18)
      ..lineTo(s * 0.72, s * 0.46)
      ..quadraticBezierTo(s * 0.70, s * 0.65, s * 0.50, s * 0.66)
      ..quadraticBezierTo(s * 0.30, s * 0.65, s * 0.28, s * 0.46)
      ..close();
    canvas.drawPath(cup, _fillGrad(rect, const Color(0xFFFDE047), const Color(0xFFD97706)));
    // الساق والقاعدة
    canvas.drawRect(Rect.fromLTWH(s * 0.44, s * 0.64, s * 0.12, s * 0.14), _fill(const Color(0xFFB45309)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.28, s * 0.76, s * 0.44, s * 0.12), Radius.circular(s * 0.05)),
      _fillGrad(rect, const Color(0xFFBE123C), const Color(0xFF881337)),
    );
    // لمعة بيضاء
    canvas.drawCircle(Offset(s * 0.42, s * 0.34), s * 0.055, _fill(Colors.white.withValues(alpha: 0.7)));
  }

  /// الصراف: قسيمة/هدية ذهبية بفيونكة زمردية
  void _paintCashier(Canvas canvas, double s, Rect rect) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.14, s * 0.34, s * 0.72, s * 0.52), Radius.circular(s * 0.10)),
      _fillGrad(rect, const Color(0xFFFBBF24), const Color(0xFFD97706)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.10, s * 0.24, s * 0.80, s * 0.16), Radius.circular(s * 0.06)),
      _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF047857)),
    );
    canvas.drawRect(Rect.fromLTWH(s * 0.44, s * 0.24, s * 0.12, s * 0.62), _fill(const Color(0xFF059669)));
    canvas.drawCircle(Offset(s * 0.40, s * 0.19), s * 0.08, _stroke(const Color(0xFF10B981), s * 0.07));
    canvas.drawCircle(Offset(s * 0.60, s * 0.19), s * 0.08, _stroke(const Color(0xFF10B981), s * 0.07));
  }

  /// بوابة الإدارة: درع ياقوتي فاخر بنجمة/مفتاح ذهبي
  void _paintPortal(Canvas canvas, double s, Rect rect) {
    final shield = Path()
      ..moveTo(s * 0.50, s * 0.10)
      ..lineTo(s * 0.84, s * 0.24)
      ..lineTo(s * 0.84, s * 0.52)
      ..quadraticBezierTo(s * 0.84, s * 0.78, s * 0.50, s * 0.90)
      ..quadraticBezierTo(s * 0.16, s * 0.78, s * 0.16, s * 0.52)
      ..lineTo(s * 0.16, s * 0.24)
      ..close();
    canvas.drawPath(shield, _fillGrad(rect, const Color(0xFF6366F1), const Color(0xFF3730A3)));
    // ثقب مفتاح ذهبي
    canvas.drawCircle(Offset(s * 0.50, s * 0.44), s * 0.11, _fill(const Color(0xFFFDE047)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.45, s * 0.48, s * 0.10, s * 0.20), Radius.circular(s * 0.04)),
      _fill(const Color(0xFFF59E0B)),
    );
  }

  /// قلب التبرع الأحمر اللامع
  void _paintDonationHeart(Canvas canvas, double s, Rect rect) {
    final heart = Path()
      ..moveTo(s * 0.50, s * 0.84)
      ..cubicTo(s * 0.16, s * 0.62, s * 0.10, s * 0.36, s * 0.26, s * 0.22)
      ..cubicTo(s * 0.36, s * 0.14, s * 0.46, s * 0.20, s * 0.50, s * 0.30)
      ..cubicTo(s * 0.54, s * 0.20, s * 0.64, s * 0.14, s * 0.74, s * 0.22)
      ..cubicTo(s * 0.90, s * 0.36, s * 0.84, s * 0.62, s * 0.50, s * 0.84)
      ..close();
    canvas.drawPath(heart, _fillGrad(rect, const Color(0xFFFF4D6D), const Color(0xFFDC2626)));
    // لمعة زجاجية أنيقة
    canvas.drawCircle(Offset(s * 0.35, s * 0.34), s * 0.075, _fill(Colors.white.withValues(alpha: 0.48)));
  }

  /// عدسة بحث فيروزية-زرقاء مضيئة
  void _paintSearch(Canvas canvas, double s, Rect rect) {
    canvas.drawLine(Offset(s * 0.66, s * 0.66), Offset(s * 0.88, s * 0.88), _stroke(const Color(0xFFF59E0B), s * 0.13));
    canvas.drawCircle(Offset(s * 0.44, s * 0.44), s * 0.29, _fillGrad(rect, const Color(0xFF38BDF8).withValues(alpha: 0.28), const Color(0xFF0284C7).withValues(alpha: 0.18)));
    canvas.drawCircle(Offset(s * 0.44, s * 0.44), s * 0.29, _stroke(const Color(0xFF0284C7), s * 0.10));
    canvas.drawCircle(Offset(s * 0.35, s * 0.35), s * 0.055, _fill(Colors.white.withValues(alpha: 0.85)));
  }

  /// فرز/تصفية بمؤشرات ملوّنة
  void _paintFilter(Canvas canvas, double s, Rect rect) {
    canvas.drawLine(Offset(s * 0.14, s * 0.26), Offset(s * 0.86, s * 0.26), _stroke(const Color(0xFF6366F1), s * 0.09));
    canvas.drawLine(Offset(s * 0.14, s * 0.50), Offset(s * 0.86, s * 0.50), _stroke(const Color(0xFF14B8A6), s * 0.09));
    canvas.drawLine(Offset(s * 0.14, s * 0.74), Offset(s * 0.86, s * 0.74), _stroke(const Color(0xFFF59E0B), s * 0.09));
    canvas.drawCircle(Offset(s * 0.34, s * 0.26), s * 0.10, _fill(const Color(0xFF4F46E5)));
    canvas.drawCircle(Offset(s * 0.66, s * 0.50), s * 0.10, _fill(const Color(0xFF0D9488)));
    canvas.drawCircle(Offset(s * 0.42, s * 0.74), s * 0.10, _fill(const Color(0xFFD97706)));
  }

  /// إعلان درس: دائرة زمردية بعلامة + ذهبية مشرقة
  void _paintAnnounceLesson(Canvas canvas, double s, Rect rect) {
    canvas.drawCircle(Offset(s * 0.50, s * 0.50), s * 0.40, _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF059669)));
    final plus = _stroke(const Color(0xFFFEF08A), s * 0.12);
    canvas.drawLine(Offset(s * 0.50, s * 0.28), Offset(s * 0.50, s * 0.72), plus);
    canvas.drawLine(Offset(s * 0.28, s * 0.50), Offset(s * 0.72, s * 0.50), plus);
  }

  /// إدارة دروسي: لوحة تحكم بنفسجية بأسطر ذهبية
  void _paintManageLessons(Canvas canvas, double s, Rect rect) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.16, s * 0.16, s * 0.68, s * 0.72), Radius.circular(s * 0.14)),
      _fillGrad(rect, const Color(0xFF8B5CF6), const Color(0xFF6D28D9)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.34, s * 0.09, s * 0.32, s * 0.14), Radius.circular(s * 0.06)),
      _fill(const Color(0xFFF59E0B)),
    );
    final line = _stroke(Colors.white, s * 0.075);
    canvas.drawLine(Offset(s * 0.30, s * 0.44), Offset(s * 0.70, s * 0.44), line);
    canvas.drawLine(Offset(s * 0.30, s * 0.60), Offset(s * 0.70, s * 0.60), line);
    canvas.drawLine(Offset(s * 0.30, s * 0.74), Offset(s * 0.56, s * 0.74), line);
  }

  /// ترس الإعدادات الملوّن الاحترافي
  void _paintSettingsGear(Canvas canvas, double s, Rect rect) {
    final c = Offset(s * 0.50, s * 0.50);
    final teethPaint = _stroke(const Color(0xFF64748B), s * 0.13);
    for (int i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(
        Offset(c.dx + s * 0.26 * math.cos(a), c.dy + s * 0.26 * math.sin(a)),
        Offset(c.dx + s * 0.40 * math.cos(a), c.dy + s * 0.40 * math.sin(a)),
        teethPaint,
      );
    }
    canvas.drawCircle(c, s * 0.30, _fillGrad(rect, const Color(0xFF94A3B8), const Color(0xFF475569)));
    canvas.drawCircle(c, s * 0.14, _fillGrad(rect, const Color(0xFFFBBF24), const Color(0xFFD97706)));
    canvas.drawCircle(c, s * 0.065, _fill(isDark ? const Color(0xFF1C131A) : Colors.white));
  }

  /// الشمس (الوضع النهاري)
  void _paintSunMode(Canvas canvas, double s, Rect rect) {
    final c = Offset(s * 0.50, s * 0.50);
    final ray = _stroke(const Color(0xFFF59E0B), s * 0.09);
    for (int i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(
        Offset(c.dx + s * 0.30 * math.cos(a), c.dy + s * 0.30 * math.sin(a)),
        Offset(c.dx + s * 0.43 * math.cos(a), c.dy + s * 0.43 * math.sin(a)),
        ray,
      );
    }
    canvas.drawCircle(c, s * 0.22, _fillGrad(rect, const Color(0xFFFDE047), const Color(0xFFEA580C)));
  }

  /// القمر (الوضع الليلي)
  void _paintMoonMode(Canvas canvas, double s, Rect rect) {
    canvas.saveLayer(rect, Paint());
    canvas.drawCircle(Offset(s * 0.52, s * 0.50), s * 0.34, _fillGrad(rect, const Color(0xFF818CF8), const Color(0xFF4F46E5)));
    canvas.drawCircle(
      Offset(s * 0.36, s * 0.40),
      s * 0.28,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();
    // نجمة ذهبية صغيرة
    canvas.drawCircle(Offset(s * 0.26, s * 0.26), s * 0.06, _fill(const Color(0xFFFBBF24)));
  }

  /// عدد الحضور (أيقونة شخصين زمردية صغيرة بلا كلام)
  void _paintAttendees(Canvas canvas, double s, Rect rect) {
    canvas.drawCircle(Offset(s * 0.64, s * 0.34), s * 0.14, _fill(const Color(0xFF34D399)));
    canvas.drawArc(
      Rect.fromCenter(center: Offset(s * 0.64, s * 0.78), width: s * 0.44, height: s * 0.44),
      math.pi,
      math.pi,
      true,
      _fill(const Color(0xFF34D399)),
    );
    canvas.drawCircle(Offset(s * 0.38, s * 0.30), s * 0.16, _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF047857)));
    canvas.drawArc(
      Rect.fromCenter(center: Offset(s * 0.38, s * 0.80), width: s * 0.52, height: s * 0.48),
      math.pi,
      math.pi,
      true,
      _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF047857)),
    );
  }

  /// المسافة (دبوس موقع أحمر واضح، بينما يبقى النص أخضر)
  void _paintDistancePin(Canvas canvas, double s, Rect rect) {
    final pin = Path()
      ..moveTo(s * 0.50, s * 0.90)
      ..cubicTo(s * 0.22, s * 0.62, s * 0.18, s * 0.42, s * 0.22, s * 0.32)
      ..arcToPoint(Offset(s * 0.78, s * 0.32), radius: Radius.circular(s * 0.30))
      ..cubicTo(s * 0.82, s * 0.42, s * 0.78, s * 0.62, s * 0.50, s * 0.90)
      ..close();
    canvas.drawPath(pin, _fillGrad(rect, const Color(0xFFEF4444), const Color(0xFFDC2626)));
    canvas.drawCircle(Offset(s * 0.50, s * 0.38), s * 0.12, _fill(Colors.white));
  }

  /// التكرار / الموعد الدوري (سهم دائري أزرق ملكي)
  void _paintScheduleRepeat(Canvas canvas, double s, Rect rect) {
    final p = _stroke(const Color(0xFF2563EB), s * 0.11);
    canvas.drawArc(Rect.fromCircle(center: Offset(s * 0.50, s * 0.50), radius: s * 0.34), -0.4, 2.3, false, p);
    canvas.drawArc(Rect.fromCircle(center: Offset(s * 0.50, s * 0.50), radius: s * 0.34), 2.75, 2.3, false, _stroke(const Color(0xFF38BDF8), s * 0.11));
    canvas.drawCircle(Offset(s * 0.50, s * 0.50), s * 0.09, _fill(const Color(0xFF0284C7)));
  }

  /// اسأل: فقاعة سؤال سماوية-نيلي
  void _paintAskQuestion(Canvas canvas, double s, Rect rect) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s * 0.14, s * 0.14, s * 0.72, s * 0.58), Radius.circular(s * 0.18)),
      _fillGrad(rect, const Color(0xFF38BDF8), const Color(0xFF0284C7)),
    );
    final tail = Path()
      ..moveTo(s * 0.32, s * 0.68)
      ..lineTo(s * 0.22, s * 0.88)
      ..lineTo(s * 0.48, s * 0.70)
      ..close();
    canvas.drawPath(tail, _fill(const Color(0xFF0284C7)));
    canvas.drawCircle(Offset(s * 0.50, s * 0.56), s * 0.055, _fill(Colors.white));
    canvas.drawArc(
      Rect.fromCenter(center: Offset(s * 0.50, s * 0.36), width: s * 0.22, height: s * 0.20),
      math.pi,
      math.pi * 1.35,
      false,
      _stroke(Colors.white, s * 0.085),
    );
  }

  /// سأحضر: شارة حضور خضراء لامعة
  void _paintWillAttend(Canvas canvas, double s, Rect rect) {
    canvas.drawCircle(Offset(s * 0.50, s * 0.50), s * 0.40, _fillGrad(rect, const Color(0xFF10B981), const Color(0xFF047857)));
    final check = Path()
      ..moveTo(s * 0.30, s * 0.52)
      ..lineTo(s * 0.45, s * 0.66)
      ..lineTo(s * 0.72, s * 0.36);
    canvas.drawPath(check, _stroke(Colors.white, s * 0.11));
  }

  /// موجة صوتية للدروس المسجلة
  void _paintAudioWave(Canvas canvas, double s, Rect rect) {
    final bars = [
      (0.18, 0.38, 0.62, const Color(0xFF38BDF8)),
      (0.34, 0.22, 0.78, const Color(0xFF6366F1)),
      (0.50, 0.14, 0.86, const Color(0xFFF59E0B)),
      (0.66, 0.26, 0.74, const Color(0xFF10B981)),
      (0.82, 0.40, 0.60, const Color(0xFF14B8A6)),
    ];
    for (final (x, y1, y2, col) in bars) {
      canvas.drawLine(Offset(s * x, s * y1), Offset(s * x, s * y2), _stroke(col, s * 0.10));
    }
  }

  @override
  bool shouldRepaint(covariant _MihrabIconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.isDark != isDark || oldDelegate.active != active;
}
