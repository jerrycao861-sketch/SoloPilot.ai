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
import { cpSync, existsSync, mkdirSync, rmSync } from 'node:fs';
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

console.log('[site] assembled build/site: / (landing) + /app/ (mobile H5)');
