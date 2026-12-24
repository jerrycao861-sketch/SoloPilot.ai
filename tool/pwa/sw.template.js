/**
 * Service Worker（赚钱搭子 H5，Flutter 版）：首屏离线可用 + 发版后换新。
 * 换新策略：
 * **不抢激活**——新版本装好后待命，等所有页面关掉再接管；不调用 skipWaiting / clients.claim，
 * 页面也不监听 controllerchange、不自动刷新。想立刻看新版，手动刷新一次即可（导航请求网络优先）。
 *
 * 与旧版 App 的差别：Flutter 产物不带内容指纹（main.dart.js、assets/ 等文件名不变），
 * 所以不做「缓存优先、永不失效」，静态资源一律先给缓存、后台更新；缓存名带构建指纹，换版即换缓存。
 */

const VERSION = '__VERSION__';
const PRECACHE = __PRECACHE__;

const BASE = new URL('./', self.location.href).pathname;
const CACHE = `zhuanqiandazi-${VERSION}`;
const abs = (path) => BASE + path.replace(/^\.?\//, '');

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      await Promise.all(PRECACHE.map((path) => cache.add(abs(path)).catch(() => undefined)));
      // 不调用 skipWaiting：新版本先待命，不打断当前页面。
    })(),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        keys
          .filter((key) => key !== CACHE && key.startsWith('zhuanqiandazi-'))
          .map((key) => caches.delete(key)),
      );
      // 不调用 clients.claim：不接管已经打开的页面。
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin || !url.pathname.startsWith(BASE)) return;
  // 接口不进缓存：会话与业务数据永远走网络。
  if (url.pathname.startsWith(BASE + 'api/') || url.pathname.startsWith(BASE + 'agent/')) return;

  if (request.mode === 'navigate') {
    event.respondWith(
      (async () => {
        try {
          const response = await fetch(request);
          const cache = await caches.open(CACHE);
          cache.put(abs('index.html'), response.clone()).catch(() => undefined);
          return response;
        } catch (error) {
          const cached = await caches.match(abs('index.html'));
          if (cached) return cached;
          throw error;
        }
      })(),
    );
    return;
  }

  event.respondWith(
    (async () => {
      const cached = await caches.match(request);
      const network = fetch(request)
        .then((response) => {
          if (response.ok) {
            caches
              .open(CACHE)
              .then((cache) => cache.put(request, response.clone()))
              .catch(() => undefined);
          }
          return response;
        })
        .catch(() => undefined);
      return cached || (await network) || Response.error();
    })(),
  );
});
