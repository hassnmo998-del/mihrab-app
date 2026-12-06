-- ======================================================
-- المبادرات وسجل حضورها المستقل (مثل مبادرة صلاة الفجر وغيرها)
-- ======================================================
-- إضافي وآمن بالكامل 100%:
-- - لا يمسّ جدول attendance القديم ولا أي جدول أو صف موجود حالياً.
-- - النسخ القديمة من التطبيق تكمل عملها بلا أي تعارض ولا تختلط فيها السجلات.
-- - النقاط (عند تفعيلها) تُسجَّل في points_logs بمعرّف ثابت لكل (مبادرة، طالب، يوم).
-- - يرتبط تلقائياً بمشغّلات المزامنة بالنطاق (scale_sync.sql) إن كانت مطبّقة.
-- - التراجع الآمن في: supabase/rollbacks/initiatives_rollback.sql

-- 1. جدول المبادرات
create table if not exists public.initiatives (
  id text primary key,
  mosque_id text not null references public.mosques(id) on delete cascade,
  name text not null,
  description text,
  is_open_ended boolean not null default true,
  start_date timestamptz,
  end_date timestamptz,
  days_of_week jsonb not null default '[6,7,1,2,3,4,5]'::jsonb,
  timing_type text not null default 'prayer_linked',
  prayer_name text,
  prayer_relation text not null default 'at',
  custom_start_time text,
  custom_end_time text,
  sheikh_ids jsonb not null default '[]'::jsonb,
  halaqa_ids jsonb not null default '[]'::jsonb,
  student_ids jsonb not null default '[]'::jsonb,
  enable_attendance_points boolean not null default false,
  present_points int not null default 5,
  late_points int not null default 2,
  absent_points int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default clock_timestamp()
);

-- 2. جدول حضور المبادرات (معزول تماماً عن جدول attendance)
create table if not exists public.initiative_attendance (
  id text primary key,
  mosque_id text not null references public.mosques(id) on delete cascade,
  initiative_id text not null references public.initiatives(id) on delete cascade,
  student_id text not null references public.students(id) on delete cascade,
  halaqa_id text,
  session_date text not null,
  status text not null default 'present',
  points_earned int not null default 0,
  notes text,
  recorded_by text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default clock_timestamp()
);

-- 3. الفهارس (أداء المزامنة بالنطاق + كشوفات وترتيب المبادرة + حذف الطالب/المبادرة)
create index if not exists initiatives_sync_idx
  on public.initiatives (mosque_id, updated_at, id);
create index if not exists initiative_attendance_sync_idx
  on public.initiative_attendance (mosque_id, updated_at, id);
create index if not exists initiative_attendance_init_date_idx
  on public.initiative_attendance (initiative_id, session_date);
create index if not exists initiative_attendance_student_idx
  on public.initiative_attendance (student_id, session_date);

-- 4. سياسات الأمان (RLS) مطابقة لبقية جداول التطبيق
alter table public.initiatives enable row level security;
alter table public.initiative_attendance enable row level security;

drop policy if exists "Allow all operations for anon" on public.initiatives;
create policy "Allow all operations for anon"
  on public.initiatives for all using (true) with check (true);

drop policy if exists "Allow all operations for anon" on public.initiative_attendance;
create policy "Allow all operations for anon"
  on public.initiative_attendance for all using (true) with check (true);

-- 5. تفعيل البث اللحظي (Realtime)
do $$
begin
  alter publication supabase_realtime add table public.initiatives;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.initiative_attendance;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;

-- 6. ربط مشغّلات المزامنة بالنطاق (scale_sync.sql) إن كانت مطبّقة بالفعل
do $$
declare t text;
begin
  if to_regprocedure('public.sync_touch()') is not null then
    foreach t in array array['initiatives', 'initiative_attendance'] loop
      execute format('drop trigger if exists sync_touch on public.%I', t);
      execute format('create trigger sync_touch before insert or update on public.%I
                      for each row execute function public.sync_touch()', t);
    end loop;
  end if;

  if to_regprocedure('public.sync_log_delete()') is not null then
    foreach t in array array['initiatives', 'initiative_attendance'] loop
      execute format('drop trigger if exists sync_log_delete on public.%I', t);
      execute format('create trigger sync_log_delete after delete on public.%I
                      for each row execute function public.sync_log_delete()', t);
    end loop;
  end if;
end $$;

-- 7. تحديث دالة sync_changes (فقط إن كانت موجودة أصلاً من scale_sync.sql)
--    لتشمل initiatives و initiative_attendance في المزامنة بالتزايد.
do $$
begin
  if to_regprocedure('public.sync_changes(text[], timestamp with time zone)') is not null then
    execute $fn$
      create or replace function public.sync_changes(
        p_mosque_ids text[],
        p_since timestamptz default null
      ) returns jsonb
      language plpgsql security invoker set search_path = public as $body$
      declare
        v_now     timestamptz := clock_timestamp();
        v_since   timestamptz;
        v_changed jsonb := '{}'::jsonb;
        v_t       text;
        v_has     boolean;
        v_tombs   jsonb := '[]'::jsonb;
        v_n       int := 0;
        c_tomb_limit constant int := 2000;
      begin
        if p_mosque_ids is null or cardinality(p_mosque_ids) = 0 then
          return jsonb_build_object('server_now', v_now, 'changed', v_changed,
                                    'tombstones', v_tombs, 'tombstones_more', false);
        end if;
        if cardinality(p_mosque_ids) > 100 then
          raise exception 'too many mosques in one sync scope' using errcode = '22023';
        end if;

        v_since := case when p_since is null then null else p_since - interval '2 minutes' end;

        select exists (select 1 from public.mosques m
                        where m.id = any (p_mosque_ids)
                          and (v_since is null or m.updated_at >= v_since)) into v_has;
        v_changed := v_changed || jsonb_build_object('mosques', v_has);

        foreach v_t in array array['sheikhs','halaqat','students','community_events',
            'memorization_records','attendance','messages','competitions','intensive_courses',
            'trips','rewards','reward_redemptions','recitation_tracks',
            'subject_recitation_records','points_logs','event_questions',
            'initiatives','initiative_attendance'] loop
          if to_regclass('public.' || v_t) is null then
            continue;
          end if;
          execute format('select exists (select 1 from public.%I
                           where mosque_id = any ($1) and ($2 is null or updated_at >= $2))', v_t)
            into v_has using p_mosque_ids, v_since;
          v_changed := v_changed || jsonb_build_object(v_t, v_has);
        end loop;

        if v_since is not null then
          select coalesce(jsonb_agg(jsonb_build_object('t', x.table_name, 'id', x.row_id)), '[]'::jsonb),
                 count(*)
            into v_tombs, v_n
            from (select s.table_name, s.row_id
                    from public.sync_tombstones s
                   where s.mosque_id = any (p_mosque_ids) and s.deleted_at >= v_since
                   order by s.deleted_at
                   limit c_tomb_limit) x;
        end if;

        return jsonb_build_object('server_now', v_now, 'changed', v_changed,
                                  'tombstones', v_tombs, 'tombstones_more', v_n >= c_tomb_limit);
      end $body$;
    $fn$;
  end if;
end $$;

notify pgrst, 'reload schema';
