-- ======================================================
-- التراجع الفوري عن درع إيقاف الجلب الكامل للنسخ القديمة
-- ======================================================
-- يعيد السماح لطلبات الجلب الكامل (Prefer: count=exact) فوراً بلا أي أثر على البيانات.

alter role authenticator reset pgrst.db_pre_request;
drop function if exists public.block_legacy_full_sync();
notify pgrst, 'reload config';
