-- ======================================================
-- التراجع عن initiatives.sql — لا يُطبَّق إلا للتراجع عنه
-- ======================================================
-- يحذف جدولي initiatives و initiative_attendance فقط ويعيد sync_changes إن وُجدت،
-- ولا يمسّ أي جدول أو بيانات أخرى في المنصة.

do $$
declare t text;
begin
  foreach t in array array['initiative_attendance', 'initiatives'] loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists sync_touch on public.%I', t);
      execute format('drop trigger if exists sync_log_delete on public.%I', t);
    end if;
  end loop;
end $$;

drop table if exists public.initiative_attendance;
drop table if exists public.initiatives;

do $$
begin
  if to_regclass('public.sync_tombstones') is not null then
    delete from public.sync_tombstones
     where table_name in ('initiatives', 'initiative_attendance');
  end if;
end $$;

notify pgrst, 'reload schema';
