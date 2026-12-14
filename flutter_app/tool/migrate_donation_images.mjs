#!/usr/bin/env node
/**
 * ينقل صور باركود التبرع القديمة المخزّنة كنص base64 في جدولي `mosques`
 * و `community_events` إلى مخزن Supabase Storage (`donation_images`).
 *
 * المتطلب: تطبيق `flutter_app/supabase/migrations/donation_images_storage.sql` أولاً.
 * التشغيل:
 *   node flutter_app/tool/migrate_donation_images.mjs --dry-run
 *   node flutter_app/tool/migrate_donation_images.mjs
 */

import crypto from 'node:crypto';

const SUPABASE_URL = process.env.SUPABASE_URL || 'https://mltxsmonudbtnrloqawf.supabase.co';
const SUPABASE_KEY = process.env.SUPABASE_KEY || 'sb_publishable_yr45qpkrG5Fp20pAbS7NJg_DCIYQHuf';
const BUCKET = 'donation_images';
const DRY_RUN = process.argv.includes('--dry-run');

function detectFormat(buf) {
  if (buf.length >= 4 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) {
    return { ext: 'png', mime: 'image/png' };
  }
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) {
    return { ext: 'jpg', mime: 'image/jpeg' };
  }
  if (
    buf.length >= 12 &&
    buf.subarray(0, 4).toString('ascii') === 'RIFF' &&
    buf.subarray(8, 12).toString('ascii') === 'WEBP'
  ) {
    return { ext: 'webp', mime: 'image/webp' };
  }
  return { ext: 'jpg', mime: 'image/jpeg' };
}

function decodeDataUri(raw) {
  if (typeof raw !== 'string' || !raw.trimStart().startsWith('data:image')) return null;
  const trimmed = raw.trim();
  const comma = trimmed.indexOf(',');
  const b64 = comma === -1 ? trimmed : trimmed.slice(comma + 1);
  const buf = Buffer.from(b64, 'base64');
  return buf.length > 0 ? buf : null;
}

const headers = {
  apikey: SUPABASE_KEY,
  Authorization: `Bearer ${SUPABASE_KEY}`,
};

async function main() {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/mosques?select=id,name,donation_image_url`, {
    headers,
  });
  if (!res.ok) {
    throw new Error(`Failed to list mosques: HTTP ${res.status} ${await res.text()}`);
  }
  const mosques = await res.json();
  const candidates = mosques.filter(
    (m) => typeof m.donation_image_url === 'string' && m.donation_image_url.trimStart().startsWith('data:image'),
  );

  if (candidates.length === 0) {
    console.log('✅ لا توجد أي صور تبرع مخزّنة بـ base64 في جدول mosques.');
    return;
  }

  console.log(`🔎 وُجد ${candidates.length} مسجد بصورة تبرع base64${DRY_RUN ? ' (وضع المعاينة --dry-run)' : ''}:`);

  for (const m of candidates) {
    const raw = m.donation_image_url;
    const bytes = decodeDataUri(raw);
    if (!bytes) {
      console.warn(`⚠️ تخطّي ${m.id}: تعذّر فك base64.`);
      continue;
    }
    const fmt = detectFormat(bytes);
    const hash12 = crypto.createHash('sha256').update(bytes).digest('hex').slice(0, 12);
    const objectPath = `${m.id}/qr-${hash12}.${fmt.ext}`;
    const publicUrl = `${SUPABASE_URL}/storage/v1/object/public/${BUCKET}/${objectPath}`;

    console.log(
      `• ${m.id} (${m.name}): base64=${raw.length} B -> binary=${bytes.length} B (${fmt.mime}) -> ${objectPath}`,
    );

    if (DRY_RUN) continue;

    // 1. رفع الملف إلى Storage
    const up = await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}/${objectPath}`, {
      method: 'POST',
      headers: {
        ...headers,
        'Content-Type': fmt.mime,
        'cache-control': '31536000',
        'x-upsert': 'true',
      },
      body: bytes,
    });
    if (!up.ok) {
      throw new Error(`Upload failed for ${objectPath}: HTTP ${up.status} ${await up.text()}`);
    }

    // 2. التحقق من أن الرابط العام يفتح فعلاً قبل تعديل الصفوف
    const verify = await fetch(publicUrl, { method: 'HEAD' });
    if (!verify.ok) {
      throw new Error(`Public URL verification failed (${publicUrl}): HTTP ${verify.status}`);
    }

    // 3. تحديث صف المسجد
    const patchMosque = await fetch(
      `${SUPABASE_URL}/rest/v1/mosques?id=eq.${encodeURIComponent(m.id)}`,
      {
        method: 'PATCH',
        headers: {
          ...headers,
          'Content-Type': 'application/json',
          Prefer: 'return=minimal',
        },
        body: JSON.stringify({ donation_image_url: publicUrl }),
      },
    );
    if (!patchMosque.ok) {
      throw new Error(`Patch mosques failed for ${m.id}: HTTP ${patchMosque.status} ${await patchMosque.text()}`);
    }

    // 4. تحديث صف system_donation_config المقابل في community_events إن وُجد
    const cfgId = `donation_cfg_${m.id}`;
    const evRes = await fetch(
      `${SUPABASE_URL}/rest/v1/community_events?id=eq.${encodeURIComponent(cfgId)}&select=id,description`,
      { headers },
    );
    if (evRes.ok) {
      const evs = await evRes.json();
      if (Array.isArray(evs) && evs.length > 0 && typeof evs[0].description === 'string') {
        try {
          const parsed = JSON.parse(evs[0].description);
          parsed.image_url = publicUrl;
          const patchEv = await fetch(
            `${SUPABASE_URL}/rest/v1/community_events?id=eq.${encodeURIComponent(cfgId)}`,
            {
              method: 'PATCH',
              headers: {
                ...headers,
                'Content-Type': 'application/json',
                Prefer: 'return=minimal',
              },
              body: JSON.stringify({ description: JSON.stringify(parsed) }),
            },
          );
          if (!patchEv.ok) {
            throw new Error(`Patch community_events failed: HTTP ${patchEv.status} ${await patchEv.text()}`);
          }
          console.log(`  ↳ تم تحديث ${cfgId} أيضاً (من ${evs[0].description.length} B إلى ${JSON.stringify(parsed).length} B).`);
        } catch (err) {
          console.warn(`  ⚠️ تعذّر تحديث JSON لـ ${cfgId}: ${err.message}`);
        }
      }
    }

    console.log(`  ✅ نُقل بنجاح: ${publicUrl}`);
  }
}

main().catch((err) => {
  console.error('❌ خطأ:', err.message);
  process.exit(1);
});
