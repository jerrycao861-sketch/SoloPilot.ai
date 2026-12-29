/** node --test tool/generate_pwa.test.mjs：静态资源缓存 SW + 版本检测 + 入口约束。 */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { generate, versionFor } from './generate_pwa.mjs';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');

test('build version uses the 20261229-01 shape', () => {
  const at = new Date('2026-12-29T00:30:00Z'); // 08:30 in Asia/Shanghai
  assert.equal(versionFor(at, { GITHUB_RUN_NUMBER: '1' }), '20261229-01');
  assert.equal(versionFor(at, { BUILD_VERSION: '20261229-07' }), '20261229-07');
  assert.match(versionFor(at, {}), /^20261229-\d{4}$/);
});

test('build ships an asset-only cache SW and stamps version for foreground checks', () => {
  const dist = mkdtempSync(join(tmpdir(), 'pwa-off-'));
  try {
    mkdirSync(join(dist, 'assets'));
    writeFileSync(
      join(dist, 'index.html'),
      '<html><head><meta name="solopilot-version" content="__SOLOPILOT_VERSION__"></head>' +
        '<body><script src="flutter_bootstrap.js"></script><!-- pwa:sw:start -->' +
        '<script>navigator.serviceWorker.register("./sw.js")</script>' +
        '<!-- pwa:sw:end --></body></html>',
    );
    writeFileSync(join(dist, 'version.json'), '{"app_name":"old"}');
    writeFileSync(
      join(dist, 'flutter_bootstrap.js'),
      'console.log("main.dart.abc123.js")',
    );
    const first = generate(dist, { version: '20261229-01' });
    assert.equal(first.version, '20261229-01');

    const html = readFileSync(join(dist, 'index.html'), 'utf8');
    assert.match(html, /name="solopilot-version" content="20261229-01"/);
    assert.doesNotMatch(html, /pwa:sw:start/);
    assert.equal(
      readFileSync(join(dist, 'version.json'), 'utf8'),
      '{"v":"20261229-01"}',
    );
    const hashedBootstrap = html.match(/flutter_bootstrap\.[a-f0-9]{8}\.js/)?.[0];
    assert.ok(hashedBootstrap, 'bootstrap entry should be content-hashed in index');
    assert.ok(readFileSync(join(dist, hashedBootstrap), 'utf8').includes('main.dart.abc123.js'));

    for (const name of ['sw.js', 'flutter_service_worker.js']) {
      const sw = readFileSync(join(dist, name), 'utf8');
      assert.match(sw, /addEventListener\('fetch'/);
      assert.match(sw, /caches\.open\(CACHE\)/);
      assert.match(sw, /self\.skipWaiting\(\)/);
      assert.match(sw, /cache: 'no-store'/);
      assert.match(sw, /request\.mode === 'navigate'/);
      assert.match(sw, /version\.json/);
      assert.doesNotMatch(sw, /unregister\(\)/);
      assert.match(sw, /rel\.startsWith\('assets\/'\)/);
    }

    generate(dist, { version: '20261229-01' });
    assert.equal(readFileSync(join(dist, 'index.html'), 'utf8'), html);
    generate(dist, { version: '20261230-02' });
    assert.match(
      readFileSync(join(dist, 'index.html'), 'utf8'),
      /content="20261230-02"/,
    );
    assert.equal(
      readFileSync(join(dist, 'version.json'), 'utf8'),
      '{"v":"20261230-02"}',
    );
  } finally {
    rmSync(dist, { recursive: true, force: true });
  }
});

test('entry URLs are clean and foreground check watches visibilitychange', () => {
  const landing = readFileSync(join(ROOT, 'landing/index.html'), 'utf8');
  const app = readFileSync(join(ROOT, 'web/index.html'), 'utf8');
  const appJs = readFileSync(join(ROOT, 'landing/app.js'), 'utf8');
  const manifest = JSON.parse(readFileSync(join(ROOT, 'web/manifest.json'), 'utf8'));
  assert.equal(manifest.start_url, '.');
  assert.doesNotMatch(landing + app + appJs, /\?v=/);
  assert.match(appJs, /url\.search = '\?guest=1'/);
  for (const html of [landing, app]) {
    assert.match(html, /name="solopilot-version" content="__SOLOPILOT_VERSION__"/);
    assert.match(html, /version-check\.js/);
  }
  for (const path of ['landing/version-check.js', 'web/version-check.js']) {
    const js = readFileSync(join(ROOT, path), 'utf8');
    assert.match(js, /visibilitychange/);
    assert.match(js, /version\.json\?t=' \+ Date\.now\(\)/);
    assert.match(js, /发现新版本，点此立即生效/);
    assert.match(js, /location\.reload\(\)/);
    assert.doesNotMatch(js, /getRegistrations\(\)/);
    assert.doesNotMatch(js, /caches\.delete\(/);
  }
  assert.match(app, /serviceWorker[\s\S]*register\('sw\.js'/);
  assert.match(app, /updateViaCache: 'none'/);
  assert.doesNotMatch(landing, /serviceWorker/);
});

test('plain mobile entry defaults to guest demo; guest=0 keeps the login flow', () => {
  const app = readFileSync(join(ROOT, 'lib/app.dart'), 'utf8');
  assert.match(app, /kIsWeb[\s\S]*queryParameters\['guest'\] != '0'/);
  assert.match(app, /initialLocation: _guestMode \? homePath : splashPath/);
  const sw = readFileSync(join(ROOT, 'tool/pwa/sw.cache.js'), 'utf8');
  assert.match(sw, /solopilot-static-v1/);
  assert.match(sw, /request\.mode === 'navigate'/);
  assert.match(sw, /cache: 'no-store'/);
  assert.match(sw, /event\.waitUntil\(cache\.put/);
});
