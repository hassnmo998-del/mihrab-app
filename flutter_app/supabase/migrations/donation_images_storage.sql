-- ======================================================
-- مخزن صور باركود التبرع الإلكتروني (Supabase Storage)
-- ======================================================
-- ينقل صور باركود التبرع (شام كاش وغيرها) من نص base64 ضخم (~81 KB مكرّر
-- مرتين في mosques و community_events) إلى ملفات صور خفيفة مخدَّمة عبر
-- Supabase Storage CDN، ليصبح حقل donation_image_url رابطاً قصيراً (~95 بايت).
--
-- الضمانات:
--  1. إضافي 100% ولا يمسّ أي جدول أو صف حالي.
--  2. النسخ الحالية والقديمة (1.0.20 – 1.0.23+) تدعم أصلاً عرض روابط https://
--     عبر Image.network، وتبقى داعمة لـ data:image للخلفية.
--  3. الرفع محصور بمسار <mosque_id>/qr-<12hex>.(jpg|jpeg|png|webp) لمسجد حقيقي
--     موجود في public.mosques وبحد أقصى 512 KB للصور فقط.
--  4. التراجع الفوري: supabase/rollbacks/donation_images_storage_rollback.sql

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'donation_images',
  'donation_images',
  true,
  524288,
  array['image/png', 'image/jpeg', 'image/webp']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "donation_images_public_read" on storage.objects;
create policy "donation_images_public_read"
  on storage.objects for select
  to anon, authenticated
  using (bucket_id = 'donation_images');

drop policy if exists "donation_images_mosque_upload" on storage.objects;
create policy "donation_images_mosque_upload"
  on storage.objects for insert
  to anon, authenticated
  with check (
    bucket_id = 'donation_images'
    and lower(storage.objects.name) ~ '^[^/]+/qr-[0-9a-f]{12}\.(jpg|jpeg|png|webp)$'
    and exists (
      select 1 from public.mosques m
      where m.id = split_part(storage.objects.name, '/', 1)
    )
  );

drop policy if exists "donation_images_mosque_update" on storage.objects;
create policy "donation_images_mosque_update"
  on storage.objects for update
  to anon, authenticated
  using (
    bucket_id = 'donation_images'
    and lower(storage.objects.name) ~ '^[^/]+/qr-[0-9a-f]{12}\.(jpg|jpeg|png|webp)$'
    and exists (
      select 1 from public.mosques m
      where m.id = split_part(storage.objects.name, '/', 1)
    )
  )
  with check (
    bucket_id = 'donation_images'
    and lower(storage.objects.name) ~ '^[^/]+/qr-[0-9a-f]{12}\.(jpg|jpeg|png|webp)$'
    and exists (
      select 1 from public.mosques m
      where m.id = split_part(storage.objects.name, '/', 1)
    )
  );
