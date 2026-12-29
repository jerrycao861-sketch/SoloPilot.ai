/* Foreground update check (lightweight; no Service Worker required).
   The build stamps <meta name="solopilot-version"> and writes ./version.json.
   On every return to the foreground we re-fetch the tiny version file with a
   timestamp (bypassing caches); a newer version shows a tiny top notice. */
(function () {
  // Retire any old caching worker/cache left over from pre-v2.2 builds.
  var retiring = 'serviceWorker' in navigator && !!navigator.serviceWorker.controller;
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.getRegistrations()
      .then(function (rs) { rs.forEach(function (r) { r.unregister(); }); })
      .catch(function () {});
  }
  var retired = false;
  try { retired = !!sessionStorage.getItem('solopilot-sw-retired'); } catch (_) {}
  if (retiring && !retired) {
    try { sessionStorage.setItem('solopilot-sw-retired', '1'); } catch (_) {}
    window.setTimeout(function () { window.location.reload(); }, 300);
  }
  if ('caches' in window) {
    caches.keys()
      .then(function (keys) { keys.forEach(function (k) { caches.delete(k); }); })
      .catch(function () {});
  }

  var meta = document.querySelector('meta[name="solopilot-version"]');
  var current = meta ? (meta.getAttribute('content') || '') : '';
  if (!current || current.indexOf('__') === 0) return;
  var checking = false;
  var shown = false;

  function notice() {
    if (shown || document.getElementById('solopilot-update')) return;
    shown = true;
    var b = document.createElement('button');
    b.id = 'solopilot-update';
    b.type = 'button';
    b.textContent = '发现新版本，点此立即生效';
    b.setAttribute('aria-label', '发现新版本，点击立即更新');
    b.style.cssText = 'position:fixed;top:calc(env(safe-area-inset-top,0px) + 10px);left:50%;transform:translateX(-50%);z-index:2147483647;border:1px solid rgba(24,26,31,.06);border-radius:999px;background:#fff;color:#181a1f;font:600 12px/1.25 -apple-system,BlinkMacSystemFont,"PingFang SC",sans-serif;padding:9px 14px;box-shadow:0 6px 22px rgba(32,28,22,.08);white-space:nowrap;cursor:pointer;';
    b.addEventListener('click', function () {
      b.disabled = true;
      b.textContent = '正在更新…';
      window.location.reload();
    });
    (document.body || document.documentElement).appendChild(b);
  }

  function check() {
    if (document.visibilityState === 'hidden' || checking) return;
    checking = true;
    fetch('./version.json?t=' + Date.now(), { cache: 'no-store' })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (data) { if (data && data.v && data.v !== current) notice(); })
      .catch(function () {})
      .finally(function () { checking = false; });
  }

  document.addEventListener('visibilitychange', check);
  window.addEventListener('pageshow', function (e) { if (e.persisted) check(); });
  window.setTimeout(check, 1200);
})();
