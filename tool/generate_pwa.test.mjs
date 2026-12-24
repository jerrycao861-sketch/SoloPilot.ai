/** node --test tool/generate_pwa.test.mjs：PWA 换新策略覆盖换新策略的关键约束。 */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { generate } from './generate_pwa.mjs';

test('PWA 换新不抢激活，也不在页面上自动刷新；重复执行产物一致', () => {
  const dist = mkdtempSync(join(tmpdir(), 'pwa-flutter-'));
  try {
    mkdirSync(join(dist, 'icons'));
    writeFileSync(join(dist, 'index.html'), '<html><head></head><body><script src="flutter_bootstrap.js"></script></body></html>');
    writeFileSync(join(dist, 'main.dart.js'), 'main()');
    writeFileSync(join(dist, 'icons/Icon-192.png'), 'png');
    const first = generate(dist);
    const html = readFileSync(join(dist, 'index.html'), 'utf8');
    const sw = readFileSync(join(dist, 'sw.js'), 'utf8');
    assert.match(html, /serviceWorker\.register\('\.\/sw\.js'\)/);
    assert.doesNotMatch(html, /location\.reload\(/);
    assert.doesNotMatch(html, /controllerchange/);
    assert.doesNotMatch(sw, /self\.skipWaiting\(/);
    assert.doesNotMatch(sw, /self\.clients\.claim\(/);
    assert.match(sw, /caches\.delete/);
    assert.ok(first.files.includes('main.dart.js'));
    const second = generate(dist);
    assert.equal(second.version, first.version);
    assert.equal(readFileSync(join(dist, 'index.html'), 'utf8'), html, '注册脚本只注入一次');
    writeFileSync(join(dist, 'main.dart.js'), 'main(2)');
    assert.notEqual(generate(dist).version, first.version, '内容变了版本就变');
    const before = generate(dist).version;
    mkdirSync(join(dist, 'assets/assets/a2ui'), { recursive: true });
    writeFileSync(join(dist, 'assets/assets/a2ui/catalog.json'), '{}');
    assert.notEqual(generate(dist).version, before, '资产变了版本也要变（静态资源先给缓存）');
  } finally {
    rmSync(dist, { recursive: true, force: true });
  }
});
