-- تراجع عن ترحيل الشريط الإخباري عن بُعد
drop function if exists public.news_ticker_admin_save(text, boolean, text, timestamptz, timestamptz, int, text, boolean);
drop function if exists public.news_ticker_admin_get(text);
drop function if exists public.news_ticker_active();
drop table if exists private.news_ticker;
