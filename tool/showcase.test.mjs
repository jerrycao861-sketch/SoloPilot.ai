/** node --test tool/showcase.test.mjs：移动端根路径轻量产品图解 + /app/ 首屏字体急救。 */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, statSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const read = (...parts) => readFileSync(join(ROOT, ...parts), 'utf8');
const size = (...parts) => statSync(join(ROOT, ...parts)).size;

const showcase = read('landing/index.html');

function inlineScripts(html) {
  return [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
}

function migrationScriptOf(html) {
  const script = inlineScripts(html).find((body) =>
    body.includes("location.hostname.endsWith('github.io')"),
  );
  assert.ok(script, 'head migration script should exist');
  return script;
}

function routerOf(html) {
  const script = inlineScripts(html).find((body) =>
    body.includes("window.location.replace('./home.html'"),
  );
  assert.ok(script, 'root inline router should exist');
  return script;
}

function runMigration(file, href) {
  const html = read(file);
  const parsed = new URL(href);
  const calls = [];
  const location = {
    hostname: parsed.hostname,
    pathname: parsed.pathname,
    search: parsed.search,
    hash: parsed.hash,
    replace: (target) => calls.push(target),
  };
  vm.runInNewContext(migrationScriptOf(html), { location });
  return calls;
}

function runRouter({ href, mobile = true, embedded = false, standalone = false, ua }) {
  const calls = [];
  const parsed = new URL(href);
  const location = {
    href,
    hostname: parsed.hostname,
    search: parsed.search,
    hash: parsed.hash,
    replace: (target) => calls.push(target),
  };
  const window = {
    location,
    matchMedia: (query) => ({
      matches:
        (standalone && /display-mode:\s*standalone/.test(query)) ||
        (mobile && /max-width:\s*767px/.test(query)),
    }),
    self: null,
    top: null,
  };
  window.self = window;
  window.top = embedded ? {} : window;
  const context = {
    window,
    navigator: {
      userAgent: ua ?? (mobile ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) Mobile/15E148' : 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)'),
      standalone,
    },
    location,
    URL,
    URLSearchParams,
  };
  vm.runInNewContext(routerOf(showcase), context);
  return calls;
}

test('mobile root stays on the lightweight showcase; only an explicit view=landing/embed leaves it', () => {
  const base = 'https://example.test/SoloPilot.ai/';
  assert.deepEqual(runRouter({ href: base, mobile: true }), []);
  assert.deepEqual(
    runRouter({ href: base, mobile: true, standalone: true }),
    ['./app/?guest=1#/pages/splash/splash'],
  );
  assert.deepEqual(runRouter({ href: base + '?guest=1', mobile: true }), []);
  assert.deepEqual(runRouter({ href: base + '?view=showcase', mobile: true }), []);
  assert.deepEqual(runRouter({ href: base + '?view=showcase', mobile: false }), []);
  const forcePc = runRouter({ href: base + '?view=landing', mobile: true });
  assert.equal(forcePc.length, 1);
  assert.ok(forcePc[0].startsWith('./home.html?view=landing'));
  const desktop = runRouter({ href: base, mobile: false });
  assert.equal(desktop.length, 1);
  assert.ok(desktop[0].startsWith('./home.html'));
  const embedded = runRouter({ href: base + '?embed=1', mobile: true, embedded: true });
  assert.equal(embedded.length, 1);
  assert.match(embedded[0], /\/SoloPilot\.ai\/app\/\?embed=1#\/pages\/splash\/splash$/);
});

test('github.io entry heads migrate to solopilot-ai.top before any link/script; target never loops', () => {
  for (const file of ['landing/index.html', 'landing/home.html', 'web/index.html']) {
    const html = read(file);
    const marker = html.indexOf("location.hostname.endsWith('github.io')");
    assert.ok(marker > 0, `${file} should contain the migration script`);
    const scriptStart = html.lastIndexOf('<script>', marker);
    const before = html.slice(0, scriptStart);
    assert.equal(
      /<(?:link|script)\b/i.test(before),
      false,
      `${file}: migration script must precede every <link>/<script>`,
    );
    assert.ok(html.slice(html.indexOf('</script>', marker)).includes('<link'), `${file}: resources follow migration`);
    assert.ok(migrationScriptOf(html).includes("var prefix = '/SoloPilot.' + 'ai';"));
    assert.ok(migrationScriptOf(html).includes("location.replace('https://solopilot-ai.top' + p + location.search + location.hash);"));

    const origin = 'https://jerrycao861-sketch.github.io';
    assert.deepEqual(runMigration(file, origin + '/SoloPilot.ai/'), ['https://solopilot-ai.top/']);
    assert.deepEqual(runMigration(file, origin + '/SoloPilot.ai'), ['https://solopilot-ai.top/']);
    assert.deepEqual(
      runMigration(file, origin + '/SoloPilot.ai/home.html?view=landing#mobile'),
      ['https://solopilot-ai.top/home.html?view=landing#mobile'],
    );
    assert.deepEqual(
      runMigration(file, origin + '/SoloPilot.ai/app/?guest=1&flow=login#/pages/splash/splash'),
      ['https://solopilot-ai.top/app/?guest=1&flow=login#/pages/splash/splash'],
    );
    assert.deepEqual(runMigration(file, 'https://solopilot-ai.top/app/'), []);
    assert.deepEqual(runMigration(file, 'https://www.solopilot-ai.top/home.html'), []);
    assert.deepEqual(runMigration(file, 'http://127.0.0.1:8790/SoloPilot.ai/'), []);
  }
  // Root router must also bail out on github.io so it cannot overwrite the
  // cross-origin migration with a relative ./home.html redirect.
  assert.ok(routerOf(showcase).includes("if (location.hostname.endsWith('github.io')) return;"));
  assert.deepEqual(
    runRouter({ href: 'https://jerrycao861-sketch.github.io/SoloPilot.ai/', mobile: false }),
    [],
  );
  // On the target domain the normal showcase/PC router still works.
  assert.equal(
    runRouter({ href: 'https://solopilot-ai.top/?view=landing', mobile: false }).length,
    1,
  );
});

test('app shell covers iOS safe areas with a white canvas and re-samples Safari chrome', () => {
  const app = read('web/index.html');
  assert.ok(
    app.includes(
      '<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=5.0, viewport-fit=cover">',
    ),
  );
  assert.ok(app.includes('<meta name="theme-color" content="#ffffff">'));
  assert.ok(app.includes('<meta name="apple-mobile-web-app-capable" content="yes">'));
  assert.ok(
    app.includes('html, body { margin: 0; min-height: 100%; background: #ffffff; }'),
  );
  const removeAt = app.indexOf('boot.parentNode.removeChild(boot)');
  const htmlBgAt = app.indexOf("document.documentElement.style.background = '#ffffff';");
  const bodyBgAt = app.indexOf("document.body.style.background = '#ffffff';");
  assert.ok(removeAt > 0 && htmlBgAt > removeAt && bodyBgAt > htmlBgAt);
  assert.ok(app.includes("tc.setAttribute('content', '#fefefe');"));
  assert.ok(
    app.includes(
      'linear-gradient(180deg, rgba(255,255,255,0) 0%, rgba(255,255,255,0) 62%, #ffffff 88%, #ffffff 100%)',
    ),
    'boot must end white for Safari bottom-toolbar sampling',
  );
  assert.ok(app.includes("tc.setAttribute('content', '#ffffff');"));
  assert.ok(app.includes("requestAnimationFrame(function () { tc.setAttribute('content', '#ffffff'); });"));
  const manifest = JSON.parse(read('web/manifest.json'));
  assert.equal(manifest.background_color, '#ffffff');
  assert.equal(manifest.theme_color, '#ffffff');
});

test('root showcase can be added to Home Screen and launches the app full-screen', () => {
  assert.ok(showcase.includes('<link rel="manifest" href="./manifest.json">'));
  assert.ok(showcase.includes('<meta name="apple-mobile-web-app-capable" content="yes">'));
  assert.ok(showcase.includes('<meta name="apple-mobile-web-app-title" content="SoloPilot 有余">'));
  assert.ok(
    showcase.includes('<link rel="apple-touch-icon" href="./assets/apple-touch-icon.png">'),
  );
  assert.equal(existsSync(join(ROOT, 'landing/assets/apple-touch-icon.png')), true);
  const manifest = JSON.parse(read('landing/manifest.json'));
  assert.equal(manifest.start_url, './app/?guest=1');
  assert.equal(manifest.scope, './');
  assert.equal(manifest.display, 'standalone');
  assert.equal(manifest.background_color, '#ffffff');
  assert.equal(manifest.theme_color, '#ffffff');
  for (const icon of manifest.icons) {
    const src = icon.src.replace(/^\.\/app\//, '');
    assert.equal(existsSync(join(ROOT, 'web', src)), true, `missing icon ${src}`);
  }
});

test('mobile root showcase has the brand hero, CTA and 3 previews within 200 KB', () => {
  assert.ok(showcase.includes('href="./app/?guest=1#/pages/splash/splash"'));
  assert.ok(showcase.includes('class="hero-art"'));
  const heroStart = showcase.indexOf('<section class="hero"');
  const heroEnd = showcase.indexOf('</section>', heroStart);
  const hero = showcase.slice(heroStart, heroEnd);
  const heroText = hero.replace(/<[^>]+>/g, '').replace(/\s+/g, ' ').trim();
  for (const copy of [
    '个人经营 Agent',
    'SoloPilot · 有余',
    '时间归自己，收入更有余',
    'AI 替你全网筛出高时薪好单，自动核对市场行情与空闲档期 ——少花时间刷单算账，把每一份空闲变成高回报。',
    'AI 委托筛单',
    '实时行情核价',
    '真实有效时薪',
    '可控人机审批',
    '进入在线交互体验 →',
    '首次加载约 3–4 MB',
  ]) {
    assert.ok(heroText.includes(copy), `hero should contain new copy: ${copy}`);
  }
  const values = [...hero.matchAll(/<li>([^<]+)<\/li>/g)].map((m) => m[1]);
  assert.deepEqual(values, ['AI 委托筛单', '实时行情核价', '真实有效时薪', '可控人机审批']);
  assert.equal(
    showcase.includes('进入在线交互体验（首次加载约 3–4 MB）'),
    false,
    'old long CTA label must be replaced everywhere',
  );
  assert.equal(heroText.includes('独立第三方 AI 个人经营副驾'), false);
  assert.equal(heroText.includes('黄金空闲档期'), false);
  for (const label of ['建档', '真实时薪护栏', '博查核价', '动态记忆']) {
    assert.ok(showcase.includes(label), `showcase should mention ${label}`);
  }
  for (const preview of ['onboarding.webp', 'guardrail.webp', 'bocha-memory.webp']) {
    assert.ok(showcase.includes(`./assets/showcase/${preview}`));
    assert.equal(existsSync(join(ROOT, 'landing/assets/showcase', preview)), true);
    const buf = readFileSync(join(ROOT, 'landing/assets/showcase', preview));
    assert.equal(buf.subarray(0, 4).toString(), 'RIFF');
    assert.equal(buf.subarray(8, 12).toString(), 'WEBP');
  }
  // The root page must be a standalone light document: no PC CSS/JS, no iframe,
  // no app bundle, and no external asset origins.
  assert.doesNotMatch(showcase, /styles\.css/);
  assert.doesNotMatch(showcase, /app\.js/);
  assert.doesNotMatch(showcase, /qrcode\.js/);
  assert.doesNotMatch(showcase, /<iframe/i);
  assert.doesNotMatch(showcase.replaceAll('https://solopilot-ai.top', ''), /https?:\/\//);
  assert.doesNotMatch(showcase, /mascot\.png/);

  // Real resource budget (unique local files referenced by the page + runtime
  // version file + a 64 B allowance for its JSON wrapper).
  const files = new Set(['landing/index.html']);
  for (const match of showcase.matchAll(/(?:src|href)="(\.\/[^"#?]+)"/g)) {
    const rel = match[1].replace(/^\.\//, '');
    if (/\.(?:html)$/.test(rel)) continue; // navigation links, not loaded here
    const full = join(ROOT, 'landing', rel);
    if (existsSync(full) && statSync(full).isFile()) files.add(full);
  }
  const total = [...files].reduce((sum, file) => sum + statSync(file).size, 0) + 64;
  assert.ok(total < 200 * 1024, `showcase budget is ${(total / 1024).toFixed(1)} KB`);
  const mascot = 'landing/assets/mascot.webp';
  assert.equal(existsSync(join(ROOT, mascot)), true);
  assert.ok(size(mascot) < 40 * 1024, `mascot.webp is ${(size(mascot) / 1024).toFixed(1)} KB`);
  assert.equal(readFileSync(join(ROOT, mascot)).subarray(8, 12).toString(), 'WEBP');
});

test('/app/ entry removes the Noto preload, adds the showcase fallback link and local-only fallback base', () => {
  const app = read('web/index.html');
  assert.doesNotMatch(app, /<link[^>]+rel=["']preload["'][^>]+NotoSansCJKsc-Regular\.otf/i);
  assert.doesNotMatch(app, /fonts\.gstatic\.com/);
  assert.ok(app.includes('或返回查看产品图解演示'));
  assert.ok(app.includes('href="../?view=showcase"'));
  assert.ok(app.includes('id="boot-fallback"'));
  assert.ok(app.includes('加载较慢 · <a href="">点此刷新重试</a>'));

  const bootstrap = read('web/flutter_bootstrap.js');
  assert.doesNotMatch(bootstrap, /fonts\.gstatic\.com/i);
  assert.ok(bootstrap.includes('fontFallbackBaseUrl'));
  assert.ok(bootstrap.includes("new URL('fonts/fallback/', document.baseURI)"));
  assert.ok(bootstrap.includes('window.paMobile'));

  const main = read('lib/main_web.dart');
  assert.ok(main.includes('NotoSansCJKsc-Mobile.otf'));
  assert.ok(main.includes('NotoSansCJKsc-Regular.otf'));
  assert.ok(main.includes("addEventListener(\n    'flutter-first-frame'") || main.includes("flutter-first-frame"));
  assert.ok(main.includes('_warmFullFontAfterFirstFrame'));
  // Background full font must be a separate fallback family — loading two
  // same-weight fonts under the same family does not create a glyph union.
  assert.ok(main.includes('_fullFallbackFamily'));
  assert.ok(main.includes('fontFamilyFallback'));
  assert.ok(read('lib/app.dart').includes('fontFamilyFallback: widget.fontFamilyFallback'));
  assert.ok(read('lib/bootstrap.dart').includes('fontFamilyFallback'));
  assert.ok(read('lib/bootstrap.dart').includes('fontFamilyFallback: fontFamilyFallback'));

  const mobileFont = size('web/fonts/NotoSansCJKsc-Mobile.otf');
  const fullFont = size('web/fonts/NotoSansCJKsc-Regular.otf');
  assert.ok(mobileFont > 80 * 1024 && mobileFont < 220 * 1024, `mobile font is ${(mobileFont / 1024).toFixed(1)} KB`);
  assert.ok(mobileFont < fullFont * 0.35, 'mobile first-frame subset should be far smaller than the full font');
  assert.ok(existsSync(join(ROOT, 'web/fonts/fallback/README.md')), 'local fallback folder should exist');
});

test('PC landing still exists at home.html with its own version stamp and iframe demo', () => {
  const home = read('landing/home.html');
  assert.ok(home.includes('name="solopilot-version" content="__SOLOPILOT_VERSION__"'));
  assert.ok(home.includes('version-check.js'));
  assert.ok(home.includes('id="appFrame"'));
  assert.ok(home.includes('./app/?embed=1&guest=0&flow=login'));
  assert.ok(home.includes('mascot.webp'));
  assert.doesNotMatch(home, /双端分流/);
  assert.doesNotMatch(home, /window\.location\.replace\(target/);
});

test('PC live demo starts from the full login flow while mobile CTA stays quick guest', () => {
  const home = read('landing/home.html');
  const appJs = read('landing/app.js');
  const app = read('lib/app.dart');
  const vm = read('lib/ui/features/session/view_models/pa_view_model.dart');
  // PC iframe + fullscreen + reset reload all use guest=0&flow=login.
  assert.ok(appJs.includes("const APP_QUERY = './app/?embed=1&guest=0&flow=login';"));
  assert.ok(home.includes('href="./app/?embed=1&guest=0&flow=login#/pages/splash/splash"'));
  assert.ok(home.includes('src="./app/?embed=1&guest=0&flow=login#/pages/splash/splash"'));
  assert.ok(home.includes('真机完整登录可体验'));
  assert.ok(!home.includes('真机免登录可体验'));
  // App clears a stale demo session for flow=login, so every demo visit shows
  // 欢迎开屏 -> 登录 -> 对话 even after a previous login persists.
  assert.ok(app.includes("Uri.base.queryParameters['flow'] == 'login'"));
  assert.ok(app.includes('clearStoredSession'));
  assert.ok(vm.includes('Future<void> clearStoredSession()'));
  // Mobile showcase CTA / QR remain the light guest entry.
  assert.ok(read('landing/index.html').includes('./app/?guest=1#/pages/splash/splash'));
  assert.ok(appJs.includes("url.search = '?guest=1'"));
});
