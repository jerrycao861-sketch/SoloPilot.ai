/* SoloPilot H5 静态资源缓存（Service Worker）。
 *
 * 目的：手机端每次打开都要重新下载 main.dart.js / CanvasKit / 字体（>5MB）。
 * 策略：
 *   - 导航 HTML 永远网络优先（no-store），不发版缓存旧页面；
 *   - version.json / version-check.js / sw.js / manifest 永远网络；
 *   - 只有带内容哈希的构建产物、CanvasKit 与字体这类稳定静态文件才 cache-first。
 * 更新：新构建生成新的 main.dart.<hash>.js / assets hash，旧 SW 缓存自然 miss；
 *       前台 version.json 检测仍照常提示新版本，点击 reload 即加载新 HTML。
 * 注意：不预缓存 HTML，不做整站离线；只减少静态资源的重复下载。
 */
const CACHE = 'solopilot-static-v1';

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        keys
          .filter(
            (key) =>
              key !== CACHE &&
              (key.startsWith('zhuanqiandazi-') ||
                key.startsWith('solopilot-static-')),
          )
          .map((key) => caches.delete(key)),
      );
      await self.clients.claim();
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  const scope = new URL(self.registration.scope);
  if (url.origin !== self.location.origin) return;
  if (!url.pathname.startsWith(scope.pathname)) return;

  // 导航请求 / 版本文件：每次走网络，不能缓存旧 HTML 或旧版本号。
  if (request.mode === 'navigate' || url.pathname.endsWith('/version.json')) {
    event.respondWith(fetch(request, { cache: 'no-store' }));
    return;
  }

  const rel = url.pathname.slice(scope.pathname.length);
  const immutable =
    rel.startsWith('assets/') ||
    rel.startsWith('canvaskit/') ||
    rel.startsWith('fonts/') ||
    rel.startsWith('icons/') ||
    rel.startsWith('static/') ||
    /^main\.dart\.[a-f0-9]{8}\.js$/.test(rel) ||
    /^flutter_bootstrap\.[a-f0-9]{8}\.js$/.test(rel) ||
    rel === 'favicon.ico' ||
    rel === 'favicon.png';
  // 未哈希的小文件（version-check.js、manifest.json、flutter_bootstrap.js…）
  // 交给浏览器网络请求；version-check 自己已经用 no-store。
  if (!immutable) return;

  event.respondWith(
    (async () => {
      const hit = await caches.match(request, { ignoreSearch: true });
      if (hit) return hit;
      const response = await fetch(request);
      if (response && response.ok && response.status === 200) {
        const cache = await caches.open(CACHE);
        event.waitUntil(cache.put(request, response.clone()));
      }
      return response;
    })(),
  );
});
