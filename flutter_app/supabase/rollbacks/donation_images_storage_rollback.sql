-- ======================================================
-- التراجع عن سياسات مخزن صور التبرع
-- ======================================================
-- يزيل السياسات فقط ولا يحذف الصور المرفوعة (لحذف المخزن يدوياً أفرغه أولاً).

drop policy if exists "donation_images_mosque_update" on storage.objects;
drop policy if exists "donation_images_mosque_upload" on storage.objects;
drop policy if exists "donation_images_public_read" on storage.objects;
