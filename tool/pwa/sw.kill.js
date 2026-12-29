/*
 * 内测期 Service Worker 退场开关（不是离线缓存 worker）。
 * 旧版曾注册的 /app/sw.js 与 /app/flutter_service_worker.js 会被这个文件替换：
 * install 时直接接管，activate 时注销自身、清掉旧缓存并让已打开页面重载。
 * 它不注册 fetch 拦截、不预缓存任何资源。
 */
'use strict';

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      try {
        await self.registration.unregister();
      } catch (_) {
        // ignore
      }
      try {
        const keys = await caches.keys();
        await Promise.all(keys.map((key) => caches.delete(key)));
      } catch (_) {
        // ignore
      }
      try {
        const clients = await self.clients.matchAll({ type: 'window' });
        clients.forEach((client) => {
          if (client.url && 'navigate' in client) client.navigate(client.url);
        });
      } catch (_) {
        // ignore
      }
    })(),
  );
});
