// ignore_for_file: invalid_use_of_visible_for_testing_member
// يصوّر شاشات محراب v2 الحقيقية لدليل الإدارة والرتب، رتبةً رتبة، بالتسلسل الذي يمرّ به المستخدم فعلاً.
// التشغيل:
//   flutter test tool/guide/capture_test.dart                (كل الرتب)
//   GUIDE_ONLY=portal,admin flutter test tool/guide/capture_test.dart
// الأجزاء: portal, superadmin, admin, women, sheikh, student, cashier
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_app/core/di/injection.dart';
import 'package:flutter_app/core/navigation/navigator_key.dart';
import 'package:flutter_app/main.dart' show MainShell;
import 'package:flutter_app/models/models.dart';
import 'package:flutter_app/presentation/blocs/theme/theme_cubit.dart';
import 'package:flutter_app/screens/discover/sheikh_live_lesson_screen.dart';
import 'package:flutter_app/screens/super_admin_screen.dart';
import 'package:flutter_app/services/data_service.dart';
import 'package:flutter_app/services/help_state.dart';

import 'demo_story.dart';
import 'harness.dart';

final _only = (Platform.environment['GUIDE_ONLY'] ?? '')
    .split(',')
    .where((e) => e.isNotEmpty)
    .toSet();
bool _want(String part) => _only.isEmpty || _only.contains(part);

void main() {
  testWidgets('guide captures', (tester) async {
    GuideNetworkPolicy.install();
    // حواف الـ Row التي تفيض في شاشات حقيقية تُسجَّل ولا تُفشل التصوير
    final oldOnError = FlutterError.onError;
    FlutterError.onError = (d) {
      final msg = d.exceptionAsString();
      if (msg.contains("deactivated widget's ancestor")) return;
      if (msg.contains('overflowed')) {
        stdout.writeln('! overflow: ${msg.split("\n").first}');
        return;
      }
      oldOnError?.call(d);
    };
    addTearDown(() => FlutterError.onError = oldOnError);

    // ثيم الإصدار الثاني الافتراضي: داكن + تيراكوتا، وبلا نوافذ ترحيب أو شارات مساعدة تغطي اللقطات
    SharedPreferences.setMockInitialValues({
      'v2_welcome_seen_v1': true,
      ThemeCubit.v2DefaultThemeAppliedKey: true,
      'is_dark_mode': true,
      'palette_id': 'terracotta',
    });
    HelpState.instance.resetForTest(loaded: true, opened: true, coachSeen: true);

    await loadAppFonts(tester);
    await initInjection();
    final data = sl<DataService>();
    await data.completeOnboarding('personal');
    if (!data.isDarkMode) data.toggleTheme();
    final story = seedDemoStory(data);

    final s = Shooter(tester, size: const Size(412, 892));
    await s.setUpView();
    addTearDown(tester.view.reset);
    await tester.pumpWidget(s.wrap(const GuideApp()));
    await s.settle(8);

    Future<void> step(String name, Future<void> Function() body) async {
      try {
        await body();
        stdout.writeln('✓ $name');
      } catch (e, st) {
        stdout.writeln(
          '✗ $name failed: $e\n${st.toString().split("\n").take(3).join("\n")}',
        );
        await s.closeAll();
      }
    }

    ActiveSession adminSession() => ActiveSession(
          role: 'mosque_admin',
          name: 'مدير جامع النور',
          code: story.mosque.accessCode,
          mosqueId: story.mosque.id,
          mosqueName: story.mosque.name,
        );
    ActiveSession sheikhSession() => ActiveSession(
          role: 'sheikh',
          name: story.ahmad.fullName,
          code: story.ahmad.code,
          mosqueId: story.mosque.id,
          mosqueName: story.mosque.name,
          sheikhId: story.ahmad.id,
        );
    ActiveSession studentSession(Student st, Mosque m) => ActiveSession(
          role: 'student',
          name: st.fullName,
          code: st.code,
          mosqueId: m.id,
          mosqueName: m.name,
          studentId: st.id,
          halaqaId: st.halaqaId,
        );
    ActiveSession cashierSession() => ActiveSession(
          role: 'cashier',
          name: 'أبو أحمد',
          code: story.mosque.effectiveCashierCode,
          mosqueId: story.mosque.id,
          mosqueName: story.mosque.name,
        );
    Future<void> lockAll() async {
      for (final r in ['mosque_admin', 'sheikh', 'student', 'cashier']) {
        data.disconnectRole(r);
      }
      await s.settle(4);
    }

    Future<void> go(String tab) async {
      MainShell.targetTabNotifier.value = tab;
      await s.settle(8);
      await s.scrollToTop();
    }

    Future<void> closeAll() => s.closeAll();

    /// ينقر زراً نصه [button] أقرب ما يكون تحت العنوان [title].
    Future<void> tapBelow(String title, String button) async {
      final t = s.rectOf(s.textFinder(title))!;
      final all = s.textFinder(button).evaluate().toList();
      int? best;
      double bestDy = 1e9;
      for (var i = 0; i < all.length; i++) {
        final ro = all[i].renderObject as RenderBox;
        final dy = ro.localToGlobal(Offset.zero).dy - t.bottom;
        if (dy > -10 && dy < bestDy) {
          bestDy = dy;
          best = i;
        }
      }
      await s.tapFinder(s.textFinder(button), index: best ?? 0);
    }

    // ═════════ بوابة الإدارة والتفويض ═════════
    if (_want('portal')) {
      await step('home_01_public', () async {
        // الهاتف كما يصل إلى المستخدم العادي: خدمات عامة فقط وبلا أي لوحة إدارة
        await go('events');
        await s.snap('home_01_public');
      });
      await step('portal_01_one_role', () async {
        data.setRoleSession(studentSession(story.omar, story.mosque));
        await go('portal');
        await s.snap('portal_01_one_role');
        await s.scrollBy(-480);
        await s.snap('portal_01b_cards');
        await s.scrollToTop();
      });
      await step('portal scanner', () async {
        await tapBelow('إدارة المسجد ولجان الإشراف', 'مسح رمز QR أو إدخال الكود');
        await s.snap('portal_02_scanner');
        await s.typeInto('أدخل كود الاعتماد الممنوح لك', story.mosque.accessCode);
        await s.snap('portal_03_scanner_typed');
        await s.closeTop();
        await s.scrollToTop();
      });
      await step('portal many roles', () async {
        data.setRoleSession(adminSession());
        data.setRoleSession(sheikhSession());
        data.setRoleSession(cashierSession());
        await go('portal');
        await s.snap('portal_04_many_roles');
        await s.scrollBy(-440);
        await s.snap('portal_05_many_roles_cards');
        await s.scrollToTop();
        await lockAll();
      });
    }

    // ═════════ المشرف العام وتأسيس المسجد ═════════
    if (_want('superadmin')) {
      await step('superadmin screen', () async {
        data.setRoleSession(studentSession(story.omar, story.mosque));
        await go('portal');
        appNavigatorKey.currentState!
            .push(MaterialPageRoute(builder: (_) => const SuperAdminScreen()));
        await s.settle(8);
        await s.snap('sa_01_panel');
        await s.tapText('توليد باركود جديد الآن');
        await s.snap('sa_02_generated');
        await s.scrollBy(-420);
        await s.snap('sa_03_tokens_and_mosques');
        await s.closeTop();
      });
      await step('registration flow', () async {
        await go('portal');
        await tapBelow('إدارة المسجد ولجان الإشراف', 'مسح رمز QR أو إدخال الكود');
        final token = data.getRegistrationTokens().last;
        await s.typeInto('أدخل كود الاعتماد الممنوح لك', token);
        await s.snap('sa_04_scan_reg_code');
        await s.tapText('تأكيد الدخول المعتمد');
        await s.settle(6);
        await s.snap('sa_05_registration_form');
        await s.typeInto('اسم المسجد *', 'جامع الرحمة');
        await s.typeInto('الحي / العنوان التفصيلي *', 'حي الشعلان، شارع بغداد');
        await s.typeInto('هاتف التواصل مع إدارة المسجد', '0933456789');
        await s.snap('sa_06_registration_form_filled');
        await s.closeTop();
      });
      await closeAll();
      await lockAll();
    }

    // ═════════ مدير المسجد (الشاشة الرئيسية الجديدة: الترويسة + 12 بطاقة) ═════════
    if (_want('admin')) {
      data.setRoleSession(adminSession());
      await go('mosque_admin');
      await step('admin_00_header', () async {
        await s.snap('admin_00_header');
        await s.scrollBy(-480);
        await s.snap('admin_00b_hub_scrolled');
        await s.scrollToTop();
      });
      // أزرار الترويسة الخمسة
      await step('admin_01e_donation', () async {
        await s.tapKey('adminDonationSettingsButton');
        await s.typeInto('اسم الحساب', 'صندوق جامع النور - شام كاش');
        await s.typeInto('رقم حساب شام كاش أو الآيبان', '987654321');
        await s.typeInto('مصرف التبرع', 'صيانة المسجد وحلقات القرآن');
        await s.snap('admin_01e_donation');
        await s.closeTop();
      });
      for (final (key, name) in [
        ('adminEditMosqueButton', 'admin_01a_edit_mosque'),
        ('adminDirectorQrButton', 'admin_01b_manager_card'),
        ('adminCashierQrButton', 'admin_01d_cashier_qr'),
      ]) {
        await step(name, () async {
          await s.tapKey(key);
          await s.snap(name);
          await s.closeTop();
        });
      }

      // 1. مشايخ المسجد
      await step('admin sheikhs', () async {
        await s.openSection('adminSectionCard_sheikhs');
        await s.snap('admin_02_sheikhs');
        await s.tapTooltip('باركود');
        await s.snap('admin_02c_sheikh_card');
        await s.closeTop();
        await s.tapKey('adminAddSheikhButton');
        await s.snap('admin_02a_add_sheikh');
        await s.typeInto('الاسم الكامل *', 'الشيخ إبراهيم الدمشقي');
        await s.typeInto('رقم الهاتف *', '0933777888');
        await s.snap('admin_02b_add_sheikh_filled');
        await s.closeTop();
        await s.closeSection();
      });

      // 2. حلقات المسجد
      await step('admin halaqat', () async {
        await s.openSection('adminSectionCard_halaqat');
        await s.snap('admin_03_halaqat');
        await s.tapKey('adminAddHalaqaButton');
        await s.typeInto('اسم الحلقة *', 'حلقة التبيان');
        await s.snap('admin_03a_add_halaqa');
        await s.scrollBy(-280, at: const Offset(206, 560));
        await s.snap('admin_03b_add_halaqa_schedule');
        await s.closeTop();
        await s.closeSection();
      });

      // 3. طلاب المسجد
      await step('admin students', () async {
        await s.openSection('adminSectionCard_students');
        await s.snap('admin_04_students');
        await s.tapKey('adminAddStudentButton');
        await s.typeInto('الاسم الكامل للطالب *', 'أحمد سامر الخطيب');
        await s.typeInto('رقم هاتف التواصل (ولي الأمر) *', '0944321654');
        await s.typeInto('العمر (بالسنوات)', '9');
        await s.snap('admin_04a_add_student');
        await s.closeTop();
        await s.tapTooltip('باركود الطالب');
        await s.snap('admin_04b_student_card');
        await s.closeTop();
        await s.tapTooltip('وضع نقاط يدوي (إضافة / خصم)');
        await s.snap('admin_04c_manual_points');
        await s.closeTop();
        await s.closeSection();
      });

      // 4. الدورات
      await step('admin courses', () async {
        await s.openSection('adminSectionCard_courses');
        await s.snap('admin_06_courses');
        await s.tapKey('adminAddCourseButton');
        await s.snap('admin_06a_add_course');
        await s.closeTop();
        await s.closeSection();
      });

      // 5. رسائل الطلاب
      await step('admin messages', () async {
        await s.openSection('adminSectionCard_messages');
        await s.snap('admin_05_messages');
        await s.closeSection();
      });

      // 6. المتون والمناهج
      await step('admin tracks', () async {
        await s.openSection('adminSectionCard_tracks');
        await s.snap('admin_08_tracks');
        await s.tapKey('adminAddTrackButton');
        await s.typeInto('اسم المنهج أو المتن *', 'متن تحفة الأطفال');
        await s.snap('admin_08a_add_track');
        await s.closeTop();
        await s.closeSection();
      });

      // 7. المبادرات (الجديدة!)
      await step('admin initiatives', () async {
        await s.openSection('adminSectionCard_initiatives');
        await s.snap('admin_13_initiatives');
        await s.tapText('رصد الحضور والترتيب');
        await s.snap('admin_13b_initiatives_board');
        await s.tapKey('adminAddInitiativeButton');
        await s.snap('admin_13a_add_initiative');
        await s.closeTop();
        await s.closeSection();
      });

      // 8. الرحلات
      await step('admin trips', () async {
        await s.openSection('adminSectionCard_trips');
        await s.snap('admin_07_trips');
        await s.tapKey('adminAddTripButton');
        await s.snap('admin_07a_add_trip');
        await s.closeTop();
        await s.closeSection();
      });

      // 9. الجوائز
      await step('admin rewards', () async {
        await s.openSection('adminSectionCard_rewards');
        await s.snap('admin_09_rewards');
        await s.tapKey('adminAddRewardButton');
        await s.typeInto('اسم الجائزة *', 'مصحف مفسَّر');
        await s.typeInto('السعر بالنقاط *', '200');
        await s.snap('admin_09a_add_reward');
        await s.closeTop();
        await s.closeSection();
      });

      // 10. الفعاليات العامة
      await step('admin events', () async {
        await s.openSection('adminSectionCard_events');
        await s.snap('admin_11_events');
        await s.tapKey('adminAddPublicEventButton');
        await s.snap('admin_11a_add_event');
        await s.closeTop();
        await s.closeSection();
      });

      // 11. جدول المتابعة الشاملة
      await step('admin overview', () async {
        await s.openSection('adminSectionCard_overview');
        await s.snap('admin_10_overview');
        await s.scrollBy(-320);
        await s.snap('admin_10b_overview_scrolled');
        await s.closeSection();
      });

      // 12. تصميم البطاقات
      await step('admin studio', () async {
        await s.openSection('adminSectionCard_designStudio');
        await s.snap('admin_12_studio_cards');
        await s.scrollBy(-420);
        await s.snap('admin_12b_studio_cards_scrolled');
        await s.scrollToTop();
        await s.tapText('لوحات الشرف');
        await s.snap('admin_12c_studio_honor');
        await s.scrollBy(-420);
        await s.snap('admin_12d_studio_honor_scrolled');
        await s.closeSection();
      });

      await lockAll();
    }

    // ═════════ القسم النسائي ═════════
    if (_want('women')) {
      await step('women provision', () async {
        data.setRoleSession(adminSession());
        await go('mosque_admin');
        await s.tapKey('adminWomenBranchButton');
        await s.snap('women_01_provision_dialog');
        await s.tapText('إصدار رمز إنشاء القسم النسائي');
        await s.snap('women_02_provision_qr');
        await closeAll();
        await lockAll();
      });
      await step('women scan', () async {
        data.setRoleSession(studentSession(story.omar, story.mosque));
        await go('portal');
        await s.scrollBy(-700);
        await s.snap('women_03_portal_card');
        await tapBelow(
          'القسم النسائي (إدارة النساء)',
          'مسح رمز QR أو إدخال الكود',
        );
        final token = data.issueWomenProvisionToken(story.mosque.id) ?? '';
        await s.typeInto('أدخلي رمز القسم النسائي', token);
        await s.snap('women_04_scan_wmv');
        await s.tapText('تأكيد الدخول المعتمد');
        await s.settle(6);
        await s.snap('women_05_setup_dialog');
        await s.typeInto('الحي / العنوان', 'حي الميدان، دمشق');
        await s.typeInto('هاتف التواصل (اختياري)', '0933555777');
        await s.snap('women_05b_setup_filled');
        await s.tapText('إنشاء الإدارة النسائية');
        await s.settle(10);
      });
      await step('women dashboard', () async {
        await closeAll();
        await go('mosque_admin');
        await s.snap('women_06_dashboard');
        await s.openSection('adminSectionCard_sheikhs');
        await s.tapKey('adminAddSheikhButton');
        await s.snap('women_07_add_teacher');
        await closeAll();
      });
      await closeAll();
      await lockAll();
      // التأكد من استعادة لوحة الألوان الأصلية بعد الخروج من القسم النسائي
      await go('events');
      await s.settle(6);
    }

    // ═════════ الشيخ المحفظ ومعلمة الحلقة (الترويسة + 9 بطاقات) ═════════
    if (_want('sheikh')) {
      data.setRoleSession(sheikhSession());
      await go('sheikh');
      await step('sheikh_00_header', () async {
        await s.snap('sheikh_00_header');
        await s.scrollBy(-420);
        await s.snap('sheikh_00b_hub_scrolled');
        await s.scrollToTop();
      });

      // 1. رصد الحضور
      await step('sheikh attendance', () async {
        await s.openSection('sheikhSectionCard_attendance');
        await s.snap('sheikh_01_attendance');
        await s.tapKey('sheikhAttendancePointsButton');
        await s.snap('sheikh_01a_attendance_points');
        await s.closeTop();
        await s.tapText('حاضر', index: 0);
        await s.snap('sheikh_01b_attendance_marked');
        await s.scrollBy(-300);
        await s.snap('sheikh_01c_attendance_list');
        await s.closeSection();
      });

      // 2. التسميع
      await step('sheikh recitation', () async {
        await s.openSection('sheikhSectionCard_memorization');
        await s.snap('sheikh_02_recitation');
        await s.scrollBy(-420);
        await s.snap('sheikh_02b_recitation_form');
        await s.scrollBy(-420);
        await s.snap('sheikh_02c_recitation_points');
        await s.scrollToTop();
        await s.tapText('سور كاملة');
        await s.snap('sheikh_02d_recitation_surahs');
        await s.tapText('أجزاء كاملة');
        await s.snap('sheikh_02e_recitation_juz');
        await s.closeSection();
      });

      // 3. المبادرات (الجديدة!)
      await step('sheikh initiatives', () async {
        await s.openSection('sheikhSectionCard_initiatives');
        await s.snap('sheikh_09_initiatives');
        await s.closeSection();
      });

      // 4. المناهج الخاصة بالحلقة
      await step('sheikh tracks', () async {
        await s.openSection('sheikhSectionCard_tracks');
        await s.snap('sheikh_03_tracks');
        await s.closeSection();
      });

      // 5. رحلات وأنشطة الحلقة
      await step('sheikh trips', () async {
        await s.openSection('sheikhSectionCard_trips');
        await s.snap('sheikh_04_trips');
        await s.closeSection();
      });

      // 6. جدول المتابعة الشاملة
      await step('sheikh overview', () async {
        await s.openSection('sheikhSectionCard_overview');
        await s.snap('sheikh_05_overview');
        await s.closeSection();
      });

      // 7. إدارة مجالسي العامة + نافذة بدء الدرس / رفع ملف صوتي + استوديو البث
      await step('sheikh events', () async {
        await s.openSection('sheikhSectionCard_events');
        await s.snap('sheikh_06_events');
        await s.tapText('إعلان درس جديد');
        await s.snap('sheikh_06a_announce');
        await s.closeTop();
        await s.closeSection();
      });
      await step('sheikh lesson split button', () async {
        await go('events');
        await s.tapText('درس في تفسير جزء عمّ');
        await s.snap('sheikh_06d_lesson_split_btn');
        await s.closeTop();
      });
      await step('sheikh live studio', () async {
        final lesson =
            data.getCommunityEvents(mosqueId: story.mosque.id).first;
        appNavigatorKey.currentState!.push(
          MaterialPageRoute(builder: (_) => SheikhLiveLessonScreen(event: lesson)),
        );
        await s.settle(10);
        await s.snap('sheikh_06b_live_studio');
        await s.scrollBy(-300);
        await s.snap('sheikh_06c_live_studio_2');
        await closeAll();
      });

      // 8. طلاب الحلقة
      await step('sheikh students', () async {
        await go('sheikh');
        await s.openSection('sheikhSectionCard_students');
        await s.snap('sheikh_07_students');
        await s.tapKey('sheikhAddStudentButton');
        await s.snap('sheikh_07a_add_student');
        await s.closeTop();
        await s.tapTooltip('بطاقة الطالب الرقمية / QR');
        await s.snap('sheikh_07b_student_card');
        await s.closeTop();
        await s.closeSection();
      });

      // 9. التواصل
      await step('sheikh messages', () async {
        await s.openSection('sheikhSectionCard_messages');
        await s.snap('sheikh_08_messages');
        await s.tapText('عمر خالد');
        await s.snap('sheikh_08a_thread');
        await s.closeSection();
      });

      await lockAll();
    }

    // ═════════ الطالب وولي الأمر (الترويسة + 6 بطاقات + الأبطال) ═════════
    if (_want('student')) {
      data.setRoleSession(studentSession(story.omar, story.mosque));
      await go('student');
      await step('student_00_header', () => s.snap('student_00_header'));
      await step('student add child flow', () async {
        await s.snap('student_00a_add_child_button');
        await s.tapKey('studentAddChildButton');
        await s.typeInto('أدخل كود الاعتماد الممنوح لك', story.saeed.code);
        await s.snap('student_00b_add_child_scan');
        await s.tapText('تأكيد الدخول المعتمد');
        await s.settle(6);
        data.addStudentSession(studentSession(story.abdullah, story.otherMosque));
        await s.settle(6);
        await s.scrollToTop();
        await s.snap('student_00c_three_children');
        data.setActiveStudent(story.omar.id);
        await s.settle(6);
      });

      // 1. الحفظ والمناهج
      await step('student progress', () async {
        await s.openSection('studentSectionCard_progress');
        await s.snap('student_01_progress');
        await s.scrollBy(-380);
        await s.snap('student_01b_juz_map');
        await s.scrollBy(-900);
        await s.snap('student_01d_tracks_and_log');
        await s.scrollToTop();
        await s.tapKey('studentJuzTile_30');
        await s.snap('student_01e_juz_modal');
        await s.closeTop();
        await s.closeSection();
      });

      // 2..6 بقية بطاقات الطالب
      const sections = [
        ('studentSectionCard_attendance', 'student_02_attendance'),
        ('studentSectionCard_trips', 'student_03_trips'),
        ('studentSectionCard_rewards', 'student_04_rewards'),
        ('studentSectionCard_points', 'student_05_points'),
        ('studentSectionCard_contact', 'student_06_contact'),
      ];
      for (final (cardKey, name) in sections) {
        await step(name, () async {
          await s.openSection(cardKey);
          await s.snap(name);
          await s.closeSection();
        });
      }

      // تبويب الأبطال المستقل
      await step('rankings tab', () async {
        await go('rankings');
        await s.snap('rank_01_board');
      });

      await lockAll();
    }

    // ═════════ أمين الصندوق وصراف الجوائز ═════════
    if (_want('cashier')) {
      data.setRoleSession(cashierSession());
      await go('cashier');
      await step('cashier_00_home', () => s.snap('cashier_00_home'));
      await step('cashier add mosque', () async {
        await s.tapText('إضافة جامع');
        await s.snap('cashier_01_add_mosque');
        await closeAll();
      });
      await step('cashier second mosque', () async {
        data.setRoleSession(ActiveSession(
          role: 'cashier',
          name: 'أبو أحمد',
          code: story.otherMosque.effectiveCashierCode,
          mosqueId: story.otherMosque.id,
          mosqueName: story.otherMosque.name,
        ));
        await go('cashier');
        await s.snap('cashier_02_two_mosques');
      });
      await step('cashier scan student', () async {
        await s.tapText('مسح باركود الطالب');
        await s.snap('cashier_03_scan_student');
        await closeAll();
      });
      await step('cashier dispense', () async {
        await s.typeInto('كود الطالب أو القسيمة', story.omar.code);
        await s.snap('cashier_04_code_typed');
        await s.tapText('صرف');
        await s.snap('cashier_05_dispense_dialog');
        await s.tapText('صرف وتسليم', index: 0);
        await s.snap('cashier_06_dispensed');
        await closeAll();
      });
      await step('cashier records', () async {
        await go('cashier');
        await s.tapText('السجلات والكشوف');
        await s.snap('cashier_07_records');
        await s.scrollBy(-400);
        await s.snap('cashier_07b_records_scrolled');
        await s.scrollToTop();
        await s.tapText('السجل الكامل للإدارة');
        await s.snap('cashier_08_full_ledger');
        await closeAll();
      });
      await lockAll();
    }
  });
}
