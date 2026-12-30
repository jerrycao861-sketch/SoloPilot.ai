#!/usr/bin/env node
/**
 * GitHub Pages 站点组装：
 *   build/web  -> build/site/app/   （原移动端 H5，hash 路由不变）
 *   landing/   -> build/site/       （移动端轻量产品图解 / 路由 + PC 官网 home.html）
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
  statSync,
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

// Both the mobile showcase router (index.html) and the PC landing (home.html)
// get the same build id; their version-check.js compares this meta against
// /version.json. The app copy is already stamped by generate_pwa.
for (const name of ['index.html', 'home.html']) {
  const pagePath = resolve(SITE, name);
  let pageHtml = readFileSync(pagePath, 'utf8');
  if (/<meta\s+name="solopilot-version"\s+content="[^"]*"/.test(pageHtml)) {
    pageHtml = pageHtml.replace(
      /(<meta\s+name="solopilot-version"\s+content=")[^"]*(")/,
      `$1${version}$2`,
    );
  } else {
    pageHtml = pageHtml.replace(
      '</head>',
      `  <meta name="solopilot-version" content="${version}">\n</head>`,
    );
  }
  pageHtml = pageHtml.replaceAll('__SOLOPILOT_VERSION__', version);
  writeFileSync(pagePath, pageHtml);
}
writeFileSync(resolve(SITE, 'version.json'), JSON.stringify({ v: version }));

// 根路径是移动端「1 秒产品图解」，必须保持极轻：把 HTML 引用的本地静态
// 资源（去重）+ 页面自身 + 运行时 version.json 加起来，硬性卡在 200 KB 内。
const showcasePath = resolve(SITE, 'index.html');
const showcaseHtml = readFileSync(showcasePath, 'utf8');
const showcaseFiles = new Set([showcasePath]);
for (const match of showcaseHtml.matchAll(/(?:src|href)="(\.\/[^"#?]+)"/g)) {
  const target = resolve(SITE, match[1]);
  if (existsSync(target) && statSync(target).isFile()) showcaseFiles.add(target);
}
const versionJsonPath = resolve(SITE, 'version.json');
if (existsSync(versionJsonPath)) showcaseFiles.add(versionJsonPath);
const showcaseBytes = [...showcaseFiles].reduce((sum, file) => sum + statSync(file).size, 0);
if (showcaseBytes >= 200 * 1024) {
  throw new Error(`移动端产品图解总资源 ${showcaseBytes} bytes 超过 200 KB 预算`);
}
const mascotPath = resolve(SITE, 'assets/mascot.webp');
if (!existsSync(mascotPath) || statSync(mascotPath).size >= 40 * 1024) {
  throw new Error('mascot.webp 缺失或超过 40 KB 预算');
}

console.log(
  `[site] assembled build/site: / (mobile showcase + router) + /home.html (PC) + /app/ (H5) · v${version} · showcase ${(showcaseBytes / 1024).toFixed(1)} KB`,
);
