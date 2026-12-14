// site-data.json للموقع: رقم آخر إصدار رسمي، وإجمالي الأجهزة المسجلة في قاعدة البيانات.
// usage: node site-data.js <releases.json من GitHub API>
const fs = require('fs');
const releases = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));

const parts = tag => String(tag).replace(/^v/i, '').split(/[+-]/)[0].split('.').map(n => parseInt(n, 10) || 0);
const newer = (a, b) => {
  const [x, y] = [parts(a), parts(b)];
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) > (y[i] || 0);
  }
  return false;
};

let version = null;
for (const r of releases) {
  if (!r.draft && !r.prerelease && (!version || newer(r.tag_name, version))) version = r.tag_name;
}

const SUPABASE_URL = process.env.SUPABASE_URL || 'https://mltxsmonudbtnrloqawf.supabase.co';
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY || 'sb_publishable_yr45qpkrG5Fp20pAbS7NJg_DCIYQHuf';

const path = require('path');

async function getInstalls() {
  try {
    let res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/app_install_count`, {
      method: 'POST',
      headers: {
        'apikey': SUPABASE_ANON_KEY,
        'Authorization': `Bearer ${SUPABASE_ANON_KEY}`,
        'Content-Type': 'application/json',
      },
      body: '{}',
      signal: AbortSignal.timeout(10000),
    });
    if (!res.ok) {
      res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/app_install_count`, {
        method: 'GET',
        headers: {
          'apikey': SUPABASE_ANON_KEY,
          'Authorization': `Bearer ${SUPABASE_ANON_KEY}`,
        },
        signal: AbortSignal.timeout(10000),
      });
    }
    if (res.ok) {
      const data = await res.json();
      if (typeof data === 'number' && !isNaN(data) && data > 0) return data;
      if (Array.isArray(data) && data.length > 0) {
        const first = data[0];
        if (typeof first === 'number' && !isNaN(first) && first > 0) return first;
        if (typeof first === 'string') {
          const p = parseInt(first, 10);
          if (!isNaN(p) && p > 0 && String(p) === first.trim()) return p;
        }
        if (first && typeof first === 'object') {
          for (const k of ['count', 'total', 'installs', 'app_install_count', 'app_installs', 'devices', 'installed_devices', 'result', 'value']) {
            if (typeof first[k] === 'number' && !isNaN(first[k]) && first[k] > 0) return first[k];
            if (typeof first[k] === 'string') {
              const p = parseInt(first[k], 10);
              if (!isNaN(p) && p > 0 && String(p) === first[k].trim()) return p;
            }
          }
        }
      }
      if (data && typeof data === 'object') {
        const countKeys = ['count', 'total', 'installs', 'app_install_count', 'app_installs', 'devices', 'installed_devices', 'result', 'value'];
        const blockedKeys = new Set(['downloads', 'status', 'code', 'statusCode', 'error', 'err', 'message', 'version', 'port', 'id']);
        for (const k of countKeys) {
          if (typeof data[k] === 'number' && !isNaN(data[k]) && data[k] > 0) return data[k];
          if (typeof data[k] === 'string') {
            const p = parseInt(data[k], 10);
            if (!isNaN(p) && p > 0 && String(p) === data[k].trim()) return p;
          }
        }
        const keys = Object.keys(data);
        if (keys.length === 1) {
          const singleKey = keys[0];
          if (!blockedKeys.has(singleKey) && countKeys.includes(singleKey)) {
            const sVal = data[singleKey];
            if (typeof sVal === 'number' && !isNaN(sVal) && sVal > 0) return sVal;
            if (typeof sVal === 'string') {
              const p = parseInt(sVal, 10);
              if (!isNaN(p) && p > 0 && String(p) === sVal.trim()) return p;
            }
          }
        }
      }
    }
  } catch (_) {}

  // محاولة قراءة الرقم من ملف site-data.json السابق إن كان صالحاً
  try {
    const prevPath = path.resolve(__dirname, '../../website/site-data.json');
    if (fs.existsSync(prevPath)) {
      const prev = JSON.parse(fs.readFileSync(prevPath, 'utf8'));
      if (typeof prev.installs === 'number' && prev.installs > 0) return prev.installs;
    }
  } catch (_) {}

  return null;
}

async function main() {
  const installs = await getInstalls();
  process.stdout.write(JSON.stringify({ version, installs, downloads: installs }) + '\n');
}

main();
