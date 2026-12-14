-- ======================================================
-- إجمالي الأجهزة الفريدة للموقع التعريفي
-- ======================================================
-- يعيد إجمالي عدد الأجهزة الفعلية الفريدة المسجلة في private.app_installs
-- لاستخدامه في شريط الرأس بالموقع التعريفي.
-- متاح للمفتاح العام (anon) بصلاحية security definer.
-- آمن تماماً: لا يعيد أي معرّفات أو تفاصيل خاصة، بل رقماً إجمالياً واحداً فقط.

create or replace function public.app_install_count()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(count(*), 0)::integer from private.app_installs;
$$;

revoke all on function public.app_install_count() from public;
grant execute on function public.app_install_count() to anon, authenticated;
