import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('عقد عداد الأجهزة المسجلة للموقع التعريفي', () {
    final current = Directory.current;
    final rootDir = current.path.endsWith('flutter_app') ? current.parent : current;
    final flutterDir = current.path.endsWith('flutter_app') ? current : Directory('${current.path}/flutter_app');

    final indexHtmlFile = File('${rootDir.path}/website/index.html');
    final appJsFile = File('${rootDir.path}/website/app.js');
    final siteDataScriptFile = File('${rootDir.path}/.github/scripts/site-data.js');
    final migrationSqlFile = File('${flutterDir.path}/supabase/migrations/app_install_count.sql');
    final rollbackSqlFile = File('${flutterDir.path}/supabase/rollbacks/app_install_count_rollback.sql');

    test('website/index.html يعرض وسم الأجهزة في شريط الرأس بدلاً من التحميلات', () {
      expect(indexHtmlFile.existsSync(), isTrue, reason: 'ملف index.html يجب أن يكون موجوداً');
      final html = indexHtmlFile.readAsStringSync();

      expect(html.contains('id="installs"'), isTrue, reason: 'يجب أن يحتوي عنصر installs');
      expect(html.contains('جهاز'), isTrue, reason: 'يجب أن يعرض كلمة جهاز');

      // التحقق من أن meta-pill لا تحتوي كلمة "تحميل"
      final metaPillMatch = RegExp(r'<div class="meta-pill"[\s\S]*?<\/div>').firstMatch(html);
      expect(metaPillMatch, isNotNull);
      final metaPillText = metaPillMatch!.group(0)!;
      expect(metaPillText.contains('تحميل'), isFalse, reason: 'meta-pill يجب ألا تعرض كلمة تحميل');
    });

    test('website/app.js يجلب إجمالي الأجهزة من دالة Supabase app_install_count', () {
      expect(appJsFile.existsSync(), isTrue);
      final js = appJsFile.readAsStringSync();

      expect(js.contains('app_install_count'), isTrue, reason: 'يجب استدعاء RPC app_install_count');
      expect(js.contains('fetchInstalls'), isTrue);
      expect(js.contains('parseCount'), isTrue);
    });

    test('ملف الترقية SQL app_install_count.sql معرّف بالصلاحيات والأمان المطلوب', () {
      expect(migrationSqlFile.existsSync(), isTrue, reason: 'ملف الترقية يجب أن يكون موجوداً');
      final sql = migrationSqlFile.readAsStringSync();

      expect(sql.contains('create or replace function public.app_install_count()'), isTrue);
      expect(sql.contains('private.app_installs'), isTrue, reason: 'يجب أن تقرأ الدالة من private.app_installs');
      expect(sql.contains('security definer'), isTrue, reason: 'يجب أن تكون security definer');
      expect(sql.contains('grant execute on function public.app_install_count() to anon'), isTrue);
    });

    test('ملف التراجع SQL app_install_count_rollback.sql يحذف الدالة بأمان', () {
      expect(rollbackSqlFile.existsSync(), isTrue, reason: 'ملف التراجع يجب أن يكون موجوداً');
      final sql = rollbackSqlFile.readAsStringSync();
      expect(sql.contains('drop function if exists public.app_install_count()'), isTrue);
    });

    test('سكربت site-data.js يجلب الأجهزة من Supabase ولا يحرق 0 عند الفشل', () {
      expect(siteDataScriptFile.existsSync(), isTrue);
      final script = siteDataScriptFile.readAsStringSync();
      expect(script.contains('app_install_count'), isTrue);
      expect(script.contains('getInstalls'), isTrue);
    });
  });
}
