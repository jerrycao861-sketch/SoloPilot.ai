#!/usr/bin/env node
/**
 * GitHub Pages 站点组装：
 *   build/web  -> build/site/app/   （原移动端 H5，hash 路由不变）
 *   landing/   -> build/site/       （PC 官网 + 双端分流入口）
 *
 * 用法：flutter build web --target lib/main_web.dart --no-web-resources-cdn \
 *         --base-href "./" --dart-define=LLM_PROXY_URL=...
 *       node tool/generate_pwa.mjs
 *       node tool/assemble_site.mjs
 */
import {
  cpSync,
  existsSync,
  mkdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const WEB = resolve(ROOT, 'build/web');
const LANDING = resolve(ROOT, 'landing');
const SITE = resolve(ROOT, 'build/site');

if (!existsSync(resolve(WEB, 'index.html'))) {
  throw new Error('找不到 build/web/index.html，请先运行 flutter build web。');
}
if (!existsSync(resolve(LANDING, 'index.html'))) {
  throw new Error('找不到 landing/index.html。');
}

rmSync(SITE, { recursive: true, force: true });
mkdirSync(resolve(SITE, 'app'), { recursive: true });
cpSync(WEB, resolve(SITE, 'app'), { recursive: true });
cpSync(LANDING, SITE, { recursive: true });

const versionPath = resolve(WEB, 'version.json');
if (!existsSync(versionPath)) {
  throw new Error('找不到 build/web/version.json，请先运行 node tool/generate_pwa.mjs。');
}
const version = JSON.parse(readFileSync(versionPath, 'utf8')).v;
if (!version) throw new Error('build/web/version.json 缺少 v。');

// Landing gets the same build id; its version-check.js compares this meta
// against /version.json. The app copy is already stamped by generate_pwa.
const landingHtmlPath = resolve(SITE, 'index.html');
let landingHtml = readFileSync(landingHtmlPath, 'utf8');
if (/<meta\s+name="solopilot-version"\s+content="[^"]*"/.test(landingHtml)) {
  landingHtml = landingHtml.replace(
    /(<meta\s+name="solopilot-version"\s+content=")[^"]*(")/,
    `$1${version}$2`,
  );
} else {
  landingHtml = landingHtml.replace(
    '</head>',
    `  <meta name="solopilot-version" content="${version}">\n</head>`,
  );
}
landingHtml = landingHtml.replaceAll('__SOLOPILOT_VERSION__', version);
writeFileSync(landingHtmlPath, landingHtml);
writeFileSync(resolve(SITE, 'version.json'), JSON.stringify({ v: version }));

console.log(
  `[site] assembled build/site: / (landing) + /app/ (mobile H5) · v${version}`,
);
