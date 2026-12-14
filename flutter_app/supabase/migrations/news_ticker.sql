-- ======================================================
-- الشريط الإخباري عن بُعد: شريط إعلانات/أخبار يظهر أسفل الهيدر الرئيسي
-- ======================================================
-- القواعد:
--   - الجدول في المخطط private (لا تصل إليه واجهة REST بالمفتاح العام).
--   - المستخدمون يقرأون الشريط النشط حالياً فقط عبر public.news_ticker_active().
--   - المطوّر يقرأ ويعدّل الإعدادات الكاملة (النص، التفعيل، عدد مرات الظهور،
--     تاريخ ووقت البداية والنهاية، ولون الخط) بكلمة سر أرقام التطبيق
--     (private.dev_check_secret) عبر news_ticker_admin_get / news_ticker_admin_save.
--   - يزداد رقم المراجعة revision تلقائياً عند تغيير النص أو طلب إعادة العدّ،
--     فيُحتسب عدد مرات الظهور من جديد لكل إعلان جديد على أجهزة المستخدمين.
-- يُطبَّق مرة من SQL Editor في Supabase (لا يمسّ أي جدول موجود).

create table if not exists private.news_ticker (
  id              int primary key default 1 check (id = 1),
  revision        int not null default 1,
  enabled         boolean not null default false,
  body            text not null default '' check (char_length(body) <= 500),
  starts_at       timestamptz,
  ends_at         timestamptz,
  max_impressions int not null default 0 check (max_impressions >= 0 and max_impressions <= 1000),
  text_color      text not null default 'theme' check (
                    text_color ~ '^(theme|gold|emerald|red|white|#[0-9A-Fa-f]{6})$'
                  ),
  updated_at      timestamptz not null default now()
);

alter table private.news_ticker enable row level security;

insert into private.news_ticker (id)
values (1)
on conflict (id) do nothing;

-- ------------------------------------------------------
-- المستخدمون: جلب الشريط الإخباري النشط الآن (إن وُجد وضمن وقته المجدول)
-- ------------------------------------------------------
create or replace function public.news_ticker_active()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_row private.news_ticker%rowtype;
  v_now timestamptz := now();
begin
  select * into v_row from private.news_ticker where id = 1;
  if not found or not v_row.enabled or btrim(coalesce(v_row.body, '')) = '' then
    return jsonb_build_object('active', false, 'server_now', v_now);
  end if;

  if v_row.starts_at is not null and v_now < v_row.starts_at then
    return jsonb_build_object('active', false, 'server_now', v_now);
  end if;

  if v_row.ends_at is not null and v_now > v_row.ends_at then
    return jsonb_build_object('active', false, 'server_now', v_now);
  end if;

  return jsonb_build_object(
    'active', true,
    'revision', v_row.revision,
    'enabled', v_row.enabled,
    'text', v_row.body,
    'starts_at', v_row.starts_at,
    'ends_at', v_row.ends_at,
    'max_impressions', v_row.max_impressions,
    'text_color', v_row.text_color,
    'updated_at', v_row.updated_at,
    'server_now', v_now
  );
end;
$$;

-- ------------------------------------------------------
-- المطوّر: قراءة الإعدادات الحالية الكاملة (حتى لو متوقف أو مجدول)
-- ------------------------------------------------------
create or replace function public.news_ticker_admin_get(p_secret text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_ok  text := private.dev_check_secret(p_secret);
  v_row private.news_ticker%rowtype;
begin
  if v_ok <> 'ok' then
    return jsonb_build_object('error', v_ok);
  end if;

  insert into private.news_ticker (id) values (1) on conflict (id) do nothing;
  select * into v_row from private.news_ticker where id = 1;

  return jsonb_build_object(
    'ok', true,
    'revision', v_row.revision,
    'enabled', v_row.enabled,
    'text', v_row.body,
    'starts_at', v_row.starts_at,
    'ends_at', v_row.ends_at,
    'max_impressions', v_row.max_impressions,
    'text_color', v_row.text_color,
    'updated_at', v_row.updated_at,
    'server_now', now()
  );
end;
$$;

-- ------------------------------------------------------
-- المطوّر: حفظ وتحديث الشريط الإخباري
-- ------------------------------------------------------
create or replace function public.news_ticker_admin_save(
  p_secret            text,
  p_enabled           boolean,
  p_body              text,
  p_starts_at         timestamptz default null,
  p_ends_at           timestamptz default null,
  p_max_impressions   int default 0,
  p_text_color        text default 'theme',
  p_reset_impressions boolean default false
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_ok    text := private.dev_check_secret(p_secret);
  v_body  text := btrim(coalesce(p_body, ''));
  v_color text := coalesce(nullif(btrim(p_text_color), ''), 'theme');
  v_max   int  := coalesce(p_max_impressions, 0);
  v_prev  private.news_ticker%rowtype;
  v_rev   int;
  v_saved private.news_ticker%rowtype;
begin
  if v_ok <> 'ok' then
    return jsonb_build_object('error', v_ok);
  end if;

  if char_length(v_body) > 500 then
    return jsonb_build_object('error', 'too_long');
  end if;

  if coalesce(p_enabled, false) and v_body = '' then
    return jsonb_build_object('error', 'empty');
  end if;

  if p_starts_at is not null and p_ends_at is not null and p_ends_at <= p_starts_at then
    return jsonb_build_object('error', 'invalid_range');
  end if;

  if v_max < 0 or v_max > 1000 then
    return jsonb_build_object('error', 'invalid_impressions');
  end if;

  if v_color !~ '^(theme|gold|emerald|red|white|#[0-9A-Fa-f]{6})$' then
    return jsonb_build_object('error', 'invalid_color');
  end if;

  insert into private.news_ticker (id) values (1) on conflict (id) do nothing;
  select * into v_prev from private.news_ticker where id = 1;

  v_rev := v_prev.revision;
  if coalesce(p_reset_impressions, false) or v_prev.body <> v_body then
    v_rev := v_prev.revision + 1;
  end if;

  update private.news_ticker
     set revision        = v_rev,
         enabled         = coalesce(p_enabled, false),
         body            = v_body,
         starts_at       = p_starts_at,
         ends_at         = p_ends_at,
         max_impressions = v_max,
         text_color      = v_color,
         updated_at      = now()
   where id = 1
   returning * into v_saved;

  return jsonb_build_object(
    'ok', true,
    'revision', v_saved.revision,
    'enabled', v_saved.enabled,
    'text', v_saved.body,
    'starts_at', v_saved.starts_at,
    'ends_at', v_saved.ends_at,
    'max_impressions', v_saved.max_impressions,
    'text_color', v_saved.text_color,
    'updated_at', v_saved.updated_at,
    'server_now', now()
  );
end;
$$;

revoke all on function public.news_ticker_active() from public;
revoke all on function public.news_ticker_admin_get(text) from public;
revoke all on function public.news_ticker_admin_save(text, boolean, text, timestamptz, timestamptz, int, text, boolean) from public;

grant execute on function public.news_ticker_active() to anon, authenticated;
grant execute on function public.news_ticker_admin_get(text) to anon, authenticated;
grant execute on function public.news_ticker_admin_save(text, boolean, text, timestamptz, timestamptz, int, text, boolean) to anon, authenticated;
