#!/usr/bin/env node
/**
 * Flutter H5 构建后处理（内测期关闭 Service Worker 离线缓存）：
 *   - 每次构建生成 version.json（{"v":"YYYYMMDD-NN"}），并写入 index.html 的
 *     solopilot-version meta，供 version-check.js 做前台版本检测；
 *   - 不注入任何 serviceWorker.register(...)；只写退场用 sw.js 与
 *     flutter_service_worker.js（旧缓存 worker 更新后自动注销/清缓存/重载）；
 *   - 配合 `flutter build web --web-content-hash`，入口与静态资源自带内容 hash。
 *
 * 用法：flutter build web ... --web-content-hash
 *       node tool/generate_pwa.mjs [build/web] [--version 20261229-01]
 */
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const DIST = resolve(HERE, '../build/web');
const START = '<!-- pwa:sw:start -->';
const END = '<!-- pwa:sw:end -->';

function shanghaiParts(now) {
  const parts = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Asia/Shanghai',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(now);
  return Object.fromEntries(parts.map((p) => [p.type, p.value]));
}

/** Build id: 20261229-01. CI uses the run number; local builds use HHmm. */
export function versionFor(now = new Date(), env = process.env) {
  const explicit = String(env.BUILD_VERSION || '').trim();
  if (explicit) return explicit;
  const p = shanghaiParts(now);
  const date = `${p.year}${p.month}${p.day}`;
  const run = String(env.GITHUB_RUN_NUMBER || '').trim();
  if (run) return `${date}-${run.padStart(2, '0')}`;
  return `${date}-${p.hour}${p.minute}`;
}

export function generate(dist = DIST, { version = versionFor() } = {}) {
  const htmlPath = resolve(dist, 'index.html');
  if (!existsSync(htmlPath)) {
    throw new Error(`构建产物不存在：${dist}，请先 flutter build web`);
  }
  let html = readFileSync(htmlPath, 'utf8');
  // 旧版注入的 SW 注册块：一律移除，确保新访客不再注册任何离线缓存 worker。
  html = html.replace(
    new RegExp(`[ \\t]*${START}[\\s\\S]*?${END}[ \\t]*\\n?`, 'g'),
    '',
  );
  // 每次构建重写版本号（也能给已带 meta 的旧产物重新盖版本）。
  if (/<meta\s+name="solopilot-version"\s+content="[^"]*"/.test(html)) {
    html = html.replace(
      /(<meta\s+name="solopilot-version"\s+content=")[^"]*(")/,
      `$1${version}$2`,
    );
  } else {
    html = html.replace(
      '</head>',
      `  <meta name="solopilot-version" content="${version}">\n</head>`,
    );
  }
  html = html.replaceAll('__SOLOPILOT_VERSION__', version);

  // --web-content-hash hashes main.dart.js and assets, but index.html still
  // points at unhashed flutter_bootstrap.js. Hash that entry too so a stale
  // cached bootstrap can never pin an old main.dart.<hash>.js after reload.
  const bootstrapPath = resolve(dist, 'flutter_bootstrap.js');
  if (existsSync(bootstrapPath) && /<script[^>]+src=["']flutter_bootstrap\.js["']/.test(html)) {
    const bootstrap = readFileSync(bootstrapPath);
    const hash = createHash('sha256').update(bootstrap).digest('hex').slice(0, 8);
    const hashed = `flutter_bootstrap.${hash}.js`;
    writeFileSync(resolve(dist, hashed), bootstrap);
    html = html.replace(
      /(<script[^>]+src=["'])flutter_bootstrap\.js(["'])/,
      `$1${hashed}$2`,
    );
  }
  writeFileSync(htmlPath, html);
  writeFileSync(resolve(dist, 'version.json'), JSON.stringify({ v: version }));

  // 旧缓存 worker 的路径都换成退场开关；不写入任何 precache/离线逻辑。
  const kill = readFileSync(resolve(HERE, 'pwa/sw.kill.js'), 'utf8');
  writeFileSync(resolve(dist, 'sw.js'), kill);
  writeFileSync(resolve(dist, 'flutter_service_worker.js'), kill);
  return { version };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  let dist = DIST;
  let version;
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--version') version = args[++i];
    else if (!args[i].startsWith('-')) dist = resolve(args[i]);
  }
  const result = generate(dist, version ? { version } : {});
  console.log(`[version] ${result.version} · SW off（不注册离线缓存）`);
}
