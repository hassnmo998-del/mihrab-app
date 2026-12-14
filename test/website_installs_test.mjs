import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');
const INDEX_HTML_PATH = path.join(ROOT, 'website', 'index.html');
const APP_JS_PATH = path.join(ROOT, 'website', 'app.js');
const MIGRATION_SQL_PATH = path.join(ROOT, 'flutter_app', 'supabase', 'migrations', 'app_install_count.sql');

test('HTML: شريط الرأس في website/index.html يعرض إجمالي الأجهزة بالصيغة الصحيحة', () => {
  const html = fs.readFileSync(INDEX_HTML_PATH, 'utf8');

  // التحقق من وجود حاوية meta-pill
  assert.match(html, /<div class="meta-pill" id="meta-pill" hidden>/, 'يجب أن تحتوي الصفحة على عنصر meta-pill');

  // التحقق من وجود عنصر installs بكلمة جهاز
  assert.match(html, /<span id="installs"><\/span>\s*جهاز/, 'شريط الرأس يجب أن يعرض العداد باسم جهاز');

  // التحقق من عدم بقاء كلمة "تحميل" في شريط الرأس meta-pill
  const pillSnippet = html.match(/<div class="meta-pill"[\s\S]*?<\/div>/)?.[0] || '';
  assert.doesNotMatch(pillSnippet, /تحميل/, 'شريط الرأس يجب ألا يعرض كلمة تحميل');
});

test('SQL: ملف الترقية app_install_count.sql يعيد count(*) من private.app_installs بصلاحية anon', () => {
  assert.ok(fs.existsSync(MIGRATION_SQL_PATH), 'ملف الترقية يجب أن يكون موجوداً');
  const sql = fs.readFileSync(MIGRATION_SQL_PATH, 'utf8');

  assert.match(sql, /create or replace function public\.app_install_count\(\)/i, 'يجب تعريف دالة public.app_install_count');
  assert.match(sql, /from private\.app_installs/i, 'الدالة يجب أن تقرأ من جدول private.app_installs');
  assert.match(sql, /grant execute on function public\.app_install_count\(\) to anon/i, 'الدالة يجب أن تمنح صلاحية التنفيذ لـ anon');
});

test('تكامل العداد: جلب الأجهزة من قاعدة البيانات وانعكاس تسجيل الأجهزة الجديدة (محاكاة app_install_ping)', async () => {
  // قاعدة بيانات تجريبية تحاكي private.app_installs
  const privateAppInstalls = new Map();
  // تسجيل 3 أجهزة أولية فريدة
  privateAppInstalls.set('11111111111111111111111111111111', { platform: 'android', version: '1.0.21' });
  privateAppInstalls.set('22222222222222222222222222222222', { platform: 'windows', version: '1.0.21' });
  privateAppInstalls.set('33333333333333333333333333333333', { platform: 'ios', version: '1.0.21' });

  let pingCalls = 0;
  let countCalls = 0;

  // خادم HTTP تجريبي يحاكي خادم Supabase و GitHub API
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, `http://${req.headers.host}`);

    // إعداد ترويسات CORS
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, apikey, Authorization');

    if (req.method === 'OPTIONS') {
      res.writeHead(200);
      return res.end();
    }

    if (url.pathname === '/site-data.json') {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ version: '1.0.21', installs: privateAppInstalls.size }));
    }

    // محاكاة GitHub Releases: مجموع تحميلات ضخم (50,000) للتأكد من عدم استخدامه في عداد الأجهزة
    if (url.pathname.includes('/releases')) {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify([
        {
          tag_name: 'v1.0.21',
          draft: false,
          prerelease: false,
          assets: [
            { name: 'mihrab-android.apk', download_count: 35000 },
            { name: 'mihrab-windows.exe', download_count: 15000 }
          ]
        }
      ]));
    }

    // قراءة إجمالي الأجهزة الفريدة من private.app_installs
    if (url.pathname === '/rest/v1/rpc/app_install_count') {
      countCalls++;
      // التحقق من وصول المفتاح العام
      assert.ok(req.headers.apikey, 'يجب إرسال apikey');
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(privateAppInstalls.size));
    }

    // محاكاة إشارة الحضور app_install_ping لتسجيل جهاز جديد
    if (url.pathname === '/rest/v1/rpc/app_install_ping') {
      let bodyStr = '';
      req.on('data', chunk => { bodyStr += chunk; });
      req.on('end', () => {
        pingCalls++;
        const body = JSON.parse(bodyStr || '{}');
        const id = body.p_install_id;
        assert.ok(id, 'يجب توفير معرّف الجهاز');
        privateAppInstalls.set(id, { platform: body.p_platform, version: body.p_version });
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ day: '2026-11-02', seconds_left: 30000 }));
      });
      return;
    }

    res.writeHead(404);
    res.end();
  });

  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const serverPort = server.address().port;
  const serverUrl = `http://127.0.0.1:${serverPort}`;

  try {
    // بناء بيئة DOM افتراضية تحاكي صفحة website/index.html
    const elements = new Map();
    function createMockElement(id) {
      const el = {
        id,
        textContent: '',
        attributes: new Map(),
        hidden: true,
        classList: {
          add(c) { el._classes = el._classes || new Set(); el._classes.add(c); },
          contains(c) { return Boolean(el._classes && el._classes.has(c)); }
        },
        setAttribute(k, v) { el.attributes.set(k, v); },
        getAttribute(k) { return el.attributes.get(k) || null; },
        addEventListener() {},
        querySelectorAll() { return []; },
        querySelector() { return null; },
        focus() {}
      };
      elements.set(id, el);
      return el;
    }

    createMockElement('meta-pill');
    createMockElement('version');
    createMockElement('installs');
    createMockElement('downloads-box');
    createMockElement('other-devices');
    createMockElement('btn-android');
    createMockElement('btn-ios');
    createMockElement('btn-windows');
    createMockElement('apk-link');
    createMockElement('ios-steps');
    createMockElement('ios-next');
    createMockElement('ios-copy');

    const listeners = new Map();
    const mockDocument = {
      getElementById(id) {
        return elements.get(id) || createMockElement(id);
      },
      querySelectorAll() { return []; },
      addEventListener(event, fn) {
        const arr = listeners.get(event) || [];
        arr.push(fn);
        listeners.set(event, arr);
      },
      body: { style: {} }
    };

    const mockSessionStorage = {
      _data: new Map(),
      getItem(k) { return this._data.get(k) || null; },
      setItem(k, v) { this._data.set(k, String(v)); }
    };

    const context = {
      window: {
        MIHRAB_CONFIG: {
          supabaseUrl: serverUrl,
          supabaseAnonKey: 'test-anon-key'
        }
      },
      document: mockDocument,
      navigator: { userAgent: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' },
      location: { replace() {} },
      sessionStorage: mockSessionStorage,
      fetch: (url, opts) => {
        const fullUrl = url.startsWith('http') ? url : `${serverUrl}/${url.replace(/^\/+/, '')}`;
        return fetch(fullUrl, opts);
      },
      setTimeout,
      clearTimeout,
      setInterval: () => {},
      clearInterval: () => {},
      parseInt,
      String,
      JSON,
      Date,
      Math,
      Array,
      RegExp
    };
    context.window.document = mockDocument;

    vm.createContext(context);
    const code = fs.readFileSync(APP_JS_PATH, 'utf8');

    // تشغيل كود app.js
    vm.runInContext(code, context);

    // انتظار استيفاء طلبات fetch الأولية
    await new Promise(r => setTimeout(r, 100));

    // 1. التحقق من أن الرقم المعروض في شريط الرأس يطابق أجهزة قاعدة البيانات (3 أجهزة)
    const installsEl = elements.get('installs');
    const versionEl = elements.get('version');
    const metaPill = elements.get('meta-pill');

    assert.equal(metaPill.hidden, false, 'يجب إظهار شريط الرأس meta-pill');
    assert.equal(versionEl.textContent, 'الإصدار v1.0.21', 'يجب عرض الإصدار v1.0.21');

    // التحقق من مطابقة عدد الأجهزة لـ private.app_installs
    // ملاحظة: الأرقام تُنسق بالأرقام العربية في متصفحات تدعم toLocaleString('ar')
    const displayedInstalls = installsEl.textContent;
    assert.ok(
      displayedInstalls === '٣' || displayedInstalls === '3',
      `يجب أن يعرض الموقع 3 أجهزة (المعروض: ${displayedInstalls})`
    );

    // التحقق الصارم من عدم استخدام تحميلات GitHub Releases (التي كانت 50,000)
    assert.notEqual(displayedInstalls, '50000');
    assert.notEqual(displayedInstalls, '٥٠٬٠٠٠');
    assert.notEqual(displayedInstalls, '50,000');

    // 2. محاكاة تسجيل جهاز جديد يفتح التطبيق لأول مرة عبر إشارة app_install_ping
    const newInstallId = '44444444444444444444444444444444';
    const pingRes = await fetch(`${serverUrl}/rest/v1/rpc/app_install_ping`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', apikey: 'test-key' },
      body: JSON.stringify({
        p_install_id: newInstallId,
        p_platform: 'android',
        p_version: '1.0.21',
        p_opened: true
      })
    });
    assert.equal(pingRes.status, 200, 'يجب نجاح تسجيل الجهاز عبر app_install_ping');
    assert.equal(privateAppInstalls.size, 4, 'جدول private.app_installs يجب أن يحتوي 4 أجهزة الآن');

    // 3. تحديث العداد في الموقع (محاكاة fetchInstalls أو عودة المستخدم إلى التبويب)
    await context.window.MihrabApp.fetchInstalls();

    // التحقق من انعكاس الجهاز الجديد فوراً في الموقع (4 أجهزة)
    const updatedInstalls = installsEl.textContent;
    assert.ok(
      updatedInstalls === '٤' || updatedInstalls === '4',
      `بعد تسجيل جهاز جديد، يجب أن يعكس الموقع 4 أجهزة (المعروض: ${updatedInstalls})`
    );

    // 4. إشارة جديدة من نفس الجهاز القديم لا تزيد العداد (فرادة الأجهزة)
    await fetch(`${serverUrl}/rest/v1/rpc/app_install_ping`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', apikey: 'test-key' },
      body: JSON.stringify({
        p_install_id: newInstallId,
        p_platform: 'android',
        p_version: '1.0.21',
        p_opened: true
      })
    });
    assert.equal(privateAppInstalls.size, 4, 'إشارة حضور جديدة لنفس الجهاز لا تزيد عدد الأجهزة');
    await context.window.MihrabApp.fetchInstalls();
    assert.ok(
      installsEl.textContent === '٤' || installsEl.textContent === '4',
      'العداد يبقى 4 للأجهزة الفريدة'
    );

  } finally {
    await new Promise(resolve => server.close(resolve));
  }
});

test('دوال التحليل parseCount تدعم صيغ الاستجابة المتنوعة للأعداد وترفض الصفر والبيانات الفاسدة', () => {
  // إنشاء سياق بسيط لاختبار parseCount
  const context = {
    window: {},
    document: { getElementById() { return null; }, querySelectorAll() { return []; }, addEventListener() {} },
    navigator: { userAgent: '' },
    location: { replace() {} },
    sessionStorage: { getItem() { return null; }, setItem() {} },
    fetch: () => new Promise(() => {}),
    setInterval: () => {},
    clearInterval: () => {}
  };
  vm.createContext(context);
  const code = fs.readFileSync(APP_JS_PATH, 'utf8');
  vm.runInContext(code, context);

  const { parseCount } = context.window.MihrabApp;

  assert.equal(parseCount(123), 123);
  assert.equal(parseCount({ count: 456 }), 456);
  assert.equal(parseCount({ total: 789 }), 789);
  assert.equal(parseCount({ installs: 1011 }), 1011);
  assert.equal(parseCount({ app_install_count: 55 }), 55, 'يجب دعم خاصية app_install_count');
  assert.equal(parseCount({ result: 77 }), 77, 'يجب دعم الكائنات أحادية الخاصية العددية');
  assert.equal(parseCount([{ count: 2022 }]), 2022);
  assert.equal(parseCount('3033'), 3033);

  // التأكد من رفض الصفر والأرقام السالبة والبيانات الفاسدة لمنع ظهور "0 جهاز"
  assert.equal(parseCount(0), null, 'الصفر يجب ألا يُعتبر عداد أجهزة صالح');
  assert.equal(parseCount(-5), null, 'الأرقام السالبة مرفوضة');
  assert.equal(parseCount('0'), null, 'نص الصفر مرفوض');
  assert.equal(parseCount({ count: 0 }), null);
  assert.equal(parseCount(null), null);
  assert.equal(parseCount(undefined), null);
  assert.equal(parseCount('invalid'), null);

  // رفض تداخل تحميلات الإصدارات القديمة downloads وأكواد أخطاء HTTP (500, 404)
  assert.equal(parseCount({ downloads: 50000 }), null, 'يجب رفض كائن downloads تماماً');
  assert.equal(parseCount({ status: 500 }), null, 'يجب رفض كود حالة HTTP 500');
  assert.equal(parseCount({ code: 404 }), null, 'يجب رفض كود الخطأ 404');
  assert.equal(parseCount({ statusCode: 503 }), null, 'يجب رفض statusCode 503');
  assert.equal(parseCount({ error: 400 }), null, 'يجب رفض كائن error');
  assert.equal(parseCount({ version: 2 }), null, 'يجب رفض حقول الإصدار');
});

test('تجاهل downloads من site-data.json القديم: عدم عرض تحميلات GitHub Release كأجهزة', async () => {
  const elements = new Map();
  function createMockElement(id) {
    const el = {
      id,
      textContent: '',
      attributes: new Map(),
      hidden: true,
      classList: { add() {}, contains() { return false; } },
      setAttribute(k, v) { el.attributes.set(k, v); },
      getAttribute(k) { return el.attributes.get(k) || null; },
      addEventListener() {},
      querySelectorAll() { return []; },
      querySelector() { return null; },
      focus() {}
    };
    elements.set(id, el);
    return el;
  }
  createMockElement('meta-pill');
  createMockElement('version');
  createMockElement('installs');

  const context = {
    window: {
      MIHRAB_CONFIG: {
        supabaseUrl: 'http://127.0.0.1:9999', // غير متاح لمحاكاة انتظار Supabase
        supabaseAnonKey: 'test-key'
      }
    },
    document: {
      getElementById(id) { return elements.get(id) || createMockElement(id); },
      querySelectorAll() { return []; },
      addEventListener() {},
      body: { style: {} }
    },
    navigator: { userAgent: '' },
    location: { replace() {} },
    sessionStorage: { getItem() { return null; }, setItem() {} },
    fetch: async (url) => {
      // محاكاة site-data.json قديم يحتوي downloads: 50000 ولا يحتوي installs
      if (url === 'site-data.json') {
        return {
          ok: true,
          json: async () => ({ version: 'v1.0.21', downloads: 50000 })
        };
      }
      // طلبات أخرى تفشل
      return { ok: false, json: async () => null };
    },
    setTimeout,
    clearTimeout,
    setInterval: () => {},
    clearInterval: () => {},
    parseInt,
    String,
    JSON,
    Date,
    Math,
    Array,
    RegExp
  };
  context.window.document = context.document;
  vm.createContext(context);
  const code = fs.readFileSync(APP_JS_PATH, 'utf8');
  vm.runInContext(code, context);

  await new Promise(r => setTimeout(r, 50));

  const shown = context.window.MihrabApp.getShown();
  assert.equal(shown.version, 'v1.0.21', 'يجب قراءة الإصدار');
  assert.equal(shown.installs, null, 'يجب عدم استخدام downloads كأجهزة أبداً');
  const installsEl = elements.get('installs');
  assert.notEqual(installsEl.textContent, '50000', 'يجب ألا يُعرض 50000 جهاز');
  assert.notEqual(installsEl.textContent, '٥٠٠٠٠');
  assert.equal(elements.get('meta-pill').hidden, true, 'الشريط يبقى مخفياً حتى وصول عدد الأجهزة الفعلي');
});

test('تحديث العداد عند استعادة نشاط التبويب (حدث visibilitychange)', async () => {
  let count = 10;
  const listeners = new Map();
  const elements = new Map();
  function createMockElement(id) {
    const el = {
      id,
      textContent: '',
      hidden: true,
      classList: { add() {}, contains() { return false; } },
      setAttribute() {},
      getAttribute() { return null; },
      addEventListener() {},
      querySelectorAll() { return []; },
      querySelector() { return null; },
      focus() {}
    };
    elements.set(id, el);
    return el;
  }
  createMockElement('meta-pill');
  createMockElement('version');
  createMockElement('installs');

  let fetchCalls = 0;
  const mockDoc = {
    hidden: false,
    getElementById(id) { return elements.get(id) || createMockElement(id); },
    querySelectorAll() { return []; },
    addEventListener(event, fn) {
      const arr = listeners.get(event) || [];
      arr.push(fn);
      listeners.set(event, arr);
    },
    body: { style: {} }
  };

  const context = {
    window: {},
    document: mockDoc,
    navigator: { userAgent: '' },
    location: { replace() {} },
    sessionStorage: { getItem() { return null; }, setItem() {} },
    fetch: async (url) => {
      if (url.includes('app_install_count')) {
        fetchCalls++;
        return {
          ok: true,
          json: async () => count
        };
      }
      return { ok: false };
    },
    setTimeout,
    clearTimeout,
    setInterval: () => {},
    clearInterval: () => {},
    parseInt,
    String,
    JSON,
    Date,
    Math,
    Array,
    RegExp
  };
  context.window.document = mockDoc;
  vm.createContext(context);
  const code = fs.readFileSync(APP_JS_PATH, 'utf8');
  vm.runInContext(code, context);

  await new Promise(r => setTimeout(r, 50));
  assert.equal(fetchCalls, 1, 'الطلب الأول عند التهيئة');

  // زادت الأجهزة في قاعدة البيانات، ثم عاد المستخدم للتبويب
  count = 11;
  const visListeners = listeners.get('visibilitychange') || [];
  assert.ok(visListeners.length > 0, 'يجب تسجيل مستمع لحدث visibilitychange');
  for (const fn of visListeners) fn();

  await new Promise(r => setTimeout(r, 50));
  assert.equal(fetchCalls, 2, 'يجب إعادة الجلب عند عودة التبويب');
  const shown = context.window.MihrabApp.getShown();
  assert.equal(shown.installs, 11, 'يجب تحديث العداد إلى 11');
});

test('site-data.js: يعيد null عند تعذر الاتصال بـ Supabase بدلاً من حرق الرقم 0', async () => {
  const { execFile } = await import('node:child_process');
  const os = await import('node:os');
  const util = await import('node:util');
  const execFileAsync = util.promisify(execFile);

  const SITE_DATA_SCRIPT = path.join(ROOT, '.github', 'scripts', 'site-data.js');

  const tempReleasesPath = path.join(os.tmpdir(), `temp_releases_err_${Date.now()}.json`);
  fs.writeFileSync(tempReleasesPath, JSON.stringify([{ tag_name: 'v1.0.21', draft: false, prerelease: false }]));

  try {
    // توجيه لعنوان غير متاح لمحاكاة تعذر الاتصال
    const { stdout } = await execFileAsync(process.execPath, [SITE_DATA_SCRIPT, tempReleasesPath], {
      env: {
        ...process.env,
        SUPABASE_URL: 'http://127.0.0.1:54321', // خادم مغلق
        SUPABASE_ANON_KEY: 'test-key'
      }
    });

    const parsed = JSON.parse(stdout.trim());
    assert.equal(parsed.version, 'v1.0.21');
    assert.equal(parsed.installs, null, 'عند تعذر الاتصال يجب أن يكون installs قيمة null وليس 0');
  } finally {
    try { fs.unlinkSync(tempReleasesPath); } catch (_) {}
  }
});

test('site-data.js: يولد بيانات الموقع مع عدد الأجهزة من Supabase متجاهلاً تحميلات الإصدارات', async () => {
  const { execFile } = await import('node:child_process');
  const os = await import('node:os');
  const util = await import('node:util');
  const execFileAsync = util.promisify(execFile);

  const SITE_DATA_SCRIPT = path.join(ROOT, '.github', 'scripts', 'site-data.js');

  // خادم تجريبي لـ Supabase يعيد 17 جهازاً
  const server = http.createServer((req, res) => {
    if (req.url === '/rest/v1/rpc/app_install_count') {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      return res.end(JSON.stringify(17));
    }
    res.writeHead(404);
    res.end();
  });

  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const serverPort = server.address().port;
  const serverUrl = `http://127.0.0.1:${serverPort}`;

  const tempReleasesPath = path.join(os.tmpdir(), `temp_releases_${Date.now()}.json`);
  const mockReleases = [
    {
      tag_name: 'v1.0.21',
      draft: false,
      prerelease: false,
      assets: [
        { name: 'mihrab-android.apk', download_count: 8888 },
        { name: 'mihrab-windows.exe', download_count: 1111 }
      ]
    }
  ];
  fs.writeFileSync(tempReleasesPath, JSON.stringify(mockReleases));

  try {
    const { stdout } = await execFileAsync(process.execPath, [SITE_DATA_SCRIPT, tempReleasesPath], {
      env: {
        ...process.env,
        SUPABASE_URL: serverUrl,
        SUPABASE_ANON_KEY: 'test-key'
      }
    });

    const parsed = JSON.parse(stdout.trim());
    assert.equal(parsed.version, 'v1.0.21', 'يجب أن يكون الإصدار v1.0.21');
    assert.equal(parsed.installs, 17, 'يجب أن يكون عدد الأجهزة 17 من Supabase');
    // التحقق الصارم من عدم أخذ مجموع 9999 من GitHub assets
    assert.notEqual(parsed.installs, 9999, 'يجب ألا يجمع عدد التحميلات من assets');
  } finally {
    try { fs.unlinkSync(tempReleasesPath); } catch (_) {}
    await new Promise(resolve => server.close(resolve));
  }
});

test('عدم تراجع العداد (Non-regression): استجابة متأخرة أو قديمة برقم أقل لا تخفض الرقم المعروض', () => {
  const elements = new Map();
  function createMockElement(id) {
    const el = {
      id,
      textContent: '',
      hidden: true,
      classList: { add() {}, contains() { return false; } },
      setAttribute() {},
      getAttribute() { return null; },
      addEventListener() {},
      querySelectorAll() { return []; },
      querySelector() { return null; }
    };
    elements.set(id, el);
    return el;
  }
  createMockElement('meta-pill');
  createMockElement('version');
  createMockElement('installs');

  const context = {
    window: {},
    document: {
      getElementById(id) { return elements.get(id) || createMockElement(id); },
      querySelectorAll() { return []; },
      addEventListener() {},
      body: { style: {} }
    },
    navigator: { userAgent: '' },
    location: { replace() {} },
    sessionStorage: { getItem() { return null; }, setItem() {} },
    fetch: () => new Promise(() => {}),
    setTimeout,
    clearTimeout,
    setInterval: () => {},
    clearInterval: () => {}
  };
  context.window.document = context.document;
  vm.createContext(context);
  const code = fs.readFileSync(APP_JS_PATH, 'utf8');
  vm.runInContext(code, context);

  const { render, getShown } = context.window.MihrabApp;

  // 1. عرض الإصدار مع 50 جهازاً
  render('v1.0.21', 50);
  assert.equal(getShown().installs, 50);

  // 2. وصول استجابة متأخرة أو طلب متزامن برقم أقل (مثلاً 40 جهازاً)
  render(null, 40);
  assert.equal(getShown().installs, 50, 'العداد لا يجب أن ينخفض عند وصول رقم أقل');

  // 3. وصول استجابة برقم أحدث أعلى (مثلاً 55 جهازاً)
  render(null, 55);
  assert.equal(getShown().installs, 55, 'العداد يرتفع عند وصول رقم أكبر');
});

test('تنسيق الأرقام العربية ar-SA: عرض الأرقام الهندية-العربية والفواصل بالشكل الصحيح', () => {
  const elements = new Map();
  function createMockElement(id) {
    const el = {
      id,
      textContent: '',
      hidden: true,
      classList: { add() {}, contains() { return false; } },
      setAttribute() {},
      getAttribute() { return null; },
      addEventListener() {}
    };
    elements.set(id, el);
    return el;
  }
  createMockElement('meta-pill');
  createMockElement('version');
  createMockElement('installs');

  const context = {
    window: {},
    document: {
      getElementById(id) { return elements.get(id) || createMockElement(id); },
      querySelectorAll() { return []; },
      addEventListener() {},
      body: { style: {} }
    },
    navigator: { userAgent: '' },
    location: { replace() {} },
    sessionStorage: { getItem() { return null; }, setItem() {} },
    fetch: () => new Promise(() => {}),
    setTimeout,
    clearTimeout,
    setInterval: () => {},
    clearInterval: () => {}
  };
  context.window.document = context.document;
  vm.createContext(context);
  const code = fs.readFileSync(APP_JS_PATH, 'utf8');
  vm.runInContext(code, context);

  const { render } = context.window.MihrabApp;
  const installsEl = elements.get('installs');

  // رقم 3 يجب أن يُنسق كـ ٣
  render('v1.0.21', 3);
  assert.equal(installsEl.textContent, '٣', 'رقم 3 يجب أن يُعرض كـ ٣');

  // رقم 1234 يجب أن يُنسق بفاصلة الآلاف العربية: ١٬٢٣٤
  render(null, 1234);
  assert.equal(installsEl.textContent, '١٬٢٣٤', 'رقم 1234 يجب أن يُعرض كـ ١٬٢٣٤');

  // رقم 1000000 يجب أن يُنسق كـ ١٬٠٠٠٬٠٠٠
  render(null, 1000000);
  assert.equal(installsEl.textContent, '١٬٠٠٠٬٠٠٠', 'رقم مليون يجب أن يُعرض كـ ١٬٠٠٠٬٠٠٠');
});

test('دعم السلاسل النصية العددية في parseCount ورفض النصوص غير الصالحة', () => {
  const context = {
    window: {},
    document: { getElementById() { return null; }, querySelectorAll() { return []; }, addEventListener() {} },
    navigator: { userAgent: '' },
    location: { replace() {} },
    sessionStorage: { getItem() { return null; }, setItem() {} },
    fetch: () => new Promise(() => {}),
    setInterval: () => {},
    clearInterval: () => {}
  };
  vm.createContext(context);
  const code = fs.readFileSync(APP_JS_PATH, 'utf8');
  vm.runInContext(code, context);

  const { parseCount } = context.window.MihrabApp;

  // سلاسل نصية صريحة داخل كائنات
  assert.equal(parseCount({ app_install_count: '42' }), 42);
  assert.equal(parseCount({ count: '100' }), 100);
  assert.equal(parseCount({ total: '777' }), 777);
  assert.equal(parseCount({ installs: '9999' }), 9999);
  assert.equal(parseCount([{ installs: '55' }]), 55);

  // رفض السلاسل النصية الفاسدة والمختلطة
  assert.equal(parseCount({ count: '42abc' }), null, 'النصوص الملوثة مرفوضة');
  assert.equal(parseCount({ count: '0' }), null, 'الصفر النصي مرفوض');
  assert.equal(parseCount({ count: '-15' }), null, 'الأرقام السالبة النصية مرفوضة');
  assert.equal(parseCount({ count: '   ' }), null, 'الفراغات مرفوضة');
});

test('استجابة الشاشات الصغيرة (CSS): احتواء الشريط العلوي على الشاشات الضيقة بدون فيضان', () => {
  const cssPath = path.join(ROOT, 'website', 'style.css');
  assert.ok(fs.existsSync(cssPath), 'ملف style.css يجب أن يكون موجوداً');
  const css = fs.readFileSync(cssPath, 'utf8');

  // التحقق من وجود قواعد الاستجابة للشاشات الصغيرة
  assert.match(css, /@media\s*\(\s*max-width:\s*380px\s*\)/, 'يجب وجود استعلام وسائط max-width: 380px');
  assert.match(css, /\.meta-pill\s*\{[^}]*font-size:\s*12px/s, 'يجب تصغير الخط في meta-pill للشاشات الصغيرة');
  assert.match(css, /\.site-header\s*\{[^}]*padding:\s*12px\s+14px/s, 'يجب تقليل الهوامش في site-header');
});




