/* 旧版根路径 PWA 的迁移开关。
   移动 App 已迁到 /app/ 并使用自己的 sw.js；根路径保留此 worker 让旧注册自动退场，
   避免旧根级 service worker 继续拦截官网/首页资源。 */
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
