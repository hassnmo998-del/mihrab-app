-- ======================================================
-- درع حماية الخطة المجانية: إيقاف الجلب الكامل للنسخ القديمة (< 1.0.20)
-- ======================================================
-- النسخ الأقدم من 1.0.20 تسحب جداول المساجد الـ 17 كاملةً كل 15 ثانية عبر
-- fetchTable() التي ترسل ترويسة (Prefer: count=exact) على طلب GET.
-- النسخ الحديثة (1.0.20 فما فوق) تعمل بالمزامنة التزايدية بالنطاق
-- (sync_changes) ولا ترسل count=exact إطلاقاً على هذه الجداول.
--
-- الضمانات:
--  1. لا يمسّ النسخ 1.0.20 – 1.0.23+ ولا المشرف العام ولا لوحة Supabase.
--  2. لا يمنع الكتابة (POST/PATCH/DELETE) ولا تسجيل الدخول ولا عدّ الأجهزة.
--  3. لا يحذف أي بيانات محلية على هواتف النسخ القديمة (fetchTable يعيد null
--     عند الخطأ فيُبقي الكاش المحلي كما هو).
--  4. التراجع الفوري في: supabase/rollbacks/block_legacy_full_sync_rollback.sql

create or replace function public.block_legacy_full_sync()
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_method  text := '';
  v_path    text := '';
  v_prefer  text := '';
  v_headers jsonb;
begin
  -- نستهدف مستخدمي التطبيق العاديين (anon) فقط؛ المشرف العام (authenticated)
  -- ولوحة Supabase (service_role) غير مشمولين إطلاقاً.
  if current_user <> 'anon' then
    return;
  end if;

  v_method := upper(coalesce(current_setting('request.method', true), ''));
  if v_method <> 'GET' then
    return;
  end if;

  v_path := lower(trim(both '/' from coalesce(current_setting('request.path', true), '')));
  v_path := regexp_replace(v_path, '^rest/v1/', '');

  if v_path not in (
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
    'event_questions'
  ) then
    return;
  end if;

  begin
    v_headers := nullif(current_setting('request.headers', true), '')::jsonb;
  exception when others then
    return;
  end;

  v_prefer := lower(coalesce(v_headers ->> 'prefer', ''));
  if position('count=exact' in v_prefer) > 0 then
    -- رمز 426 (Upgrade Required): يمنع إرسال مئات الكيلوبايتات كل 15 ثانية
    -- ويُبقي البيانات المحلية سليمة على النسخ القديمة حتى تثبّت التحديث.
    raise exception 'يرجى تحديث تطبيق محراب إلى آخر إصدار للاستمرار في المزامنة'
      using errcode = 'PT426',
            hint = 'Update Mihrab app to 1.0.23 or newer.';
  end if;
end;
$$;

grant execute on function public.block_legacy_full_sync() to anon, authenticated, service_role;

alter role authenticator set pgrst.db_pre_request = 'public.block_legacy_full_sync';
notify pgrst, 'reload config';
