#!/usr/bin/env node
/**
 * Flutter H5 构建后处理：注册 service worker（换新策略见 tool/pwa/sw.template.js）。
 *   flutter build web --target lib/main_web.dart --no-web-resources-cdn
 *   node tool/generate_pwa.mjs [build/web]
 * 幂等：重复执行产物一致。manifest 与图标沿用 web/manifest.json、web/icons。
 */
import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { dirname, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const DIST = resolve(process.argv[2] || resolve(HERE, '../build/web'));

/** 首屏必需：入口、引擎加载器、主程序、清单、图标与字体清单。CanvasKit 与中文字体较大，按运行时缓存。 */
const PRECACHE_FILES = [
  'index.html',
  'flutter_bootstrap.js',
  'flutter.js',
  'main.dart.js',
  'manifest.json',
  'favicon.png',
  'assets/AssetManifest.bin.json',
  'assets/FontManifest.json',
];

function collect(dir, base = dir) {
  if (!existsSync(dir)) return [];
  return readdirSync(dir).flatMap((entry) => {
    const abs = resolve(dir, entry);
    return statSync(abs).isDirectory() ? collect(abs, base) : [relative(base, abs).split(sep).join('/')];
  });
}

const START = '<!-- pwa:sw:start -->';
const END = '<!-- pwa:sw:end -->';
const REGISTER = `<script>
      (function () {
        if (!('serviceWorker' in navigator)) return;
        window.addEventListener('load', function () {
          navigator.serviceWorker.register('./sw.js').catch(function () {});
        });
      })();
    </script>`;

export function injectRegistration(html) {
  const stripped = html.replace(new RegExp(`[ \\t]*${START}[\\s\\S]*?${END}[ \\t]*\\n?`, 'g'), '');
  return stripped.replace('</body>', `  ${START}\n    ${REGISTER}\n    ${END}\n</body>`);
}

export function generate(dist = DIST) {
  const htmlPath = resolve(dist, 'index.html');
  if (!existsSync(htmlPath)) throw new Error(`构建产物不存在：${dist}，请先 flutter build web`);
  const html = readFileSync(htmlPath, 'utf8');
  const next = injectRegistration(html);
  if (next !== html) writeFileSync(htmlPath, next);
  const files = [
    ...PRECACHE_FILES,
    ...collect(resolve(dist, 'icons'), dist),
  ].filter((file) => existsSync(resolve(dist, file)));
  // 指纹覆盖整个产物（sw.js 自己除外）：资产（卡片目录、字体等）变了也要换缓存名，
  // 否则「先给缓存、后台更新」的静态资源会先拿到旧版本。
  const hash = createHash('sha256');
  const fingerprinted = collect(dist).filter((file) => file !== 'sw.js').sort();
  for (const file of fingerprinted) hash.update(file + ':').update(readFileSync(resolve(dist, file)));
  const version = hash.digest('hex').slice(0, 10);
  const sw = readFileSync(resolve(HERE, 'pwa/sw.template.js'), 'utf8')
    .replaceAll('__VERSION__', version)
    .replaceAll('__PRECACHE__', JSON.stringify([...new Set(files)], null, 2));
  writeFileSync(resolve(dist, 'sw.js'), sw);
  return { version, files: [...new Set(files)] };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { version, files } = generate();
  console.log(`[pwa] version ${version}，预缓存 ${files.length} 个文件`);
}
