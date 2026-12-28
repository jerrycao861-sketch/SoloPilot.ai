/* SoloPilot · 有余 — PC 官网交互
   不依赖任何第三方接口；二维码库随站点本地加载。 */
(() => {
  'use strict';

  // 预留：有 Android APK 时填入 https://...，按钮会自动出现；留空则隐藏。
  const ANDROID_APK_URL = '';

  const $ = (selector, root = document) => root.querySelector(selector);
  const $$ = (selector, root = document) => Array.from(root.querySelectorAll(selector));

  const toastEl = $('#toast');
  const toastText = $('#toastText');
  let toastTimer = 0;

  function showToast(text) {
    if (!toastEl || !toastText) return;
    toastText.textContent = text;
    toastEl.classList.add('is-visible');
    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(() => {
      toastEl.classList.remove('is-visible');
    }, 3000);
  }

  async function copyText(text) {
    try {
      if (navigator.clipboard && window.isSecureContext) {
        await navigator.clipboard.writeText(text);
        return true;
      }
    } catch (_) {
      // 继续走 textarea 兜底
    }
    try {
      const area = document.createElement('textarea');
      area.value = text;
      area.setAttribute('readonly', '');
      area.style.position = 'fixed';
      area.style.left = '-9999px';
      area.style.top = '0';
      document.body.appendChild(area);
      area.focus();
      area.select();
      const ok = document.execCommand('copy');
      area.remove();
      return ok;
    } catch (_) {
      return false;
    }
  }

  /* ---------------- True-device experience ---------------- */
  const frame = $('#appFrame');
  const phoneScreen = $('#phoneScreen');
  const phoneShell = $('#phoneShell');
  const loaderHint = $('#loaderHint');
  const resetBtn = $('#resetDemo');
  const loadedAt = Date.now();

  const APP_QUERY = './app/?embed=1&guest=1';
  const APP_HASH = '#/pages/splash/splash';
  let frameReady = false;
  let loadTimer = 0;
  let slowTimer = 0;
  let hintTimer = 0;
  let pendingPrompts = [];

  function appUrl(reset) {
    return APP_QUERY + (reset ? `&reset=${Date.now()}` : '') + APP_HASH;
  }

  function postPrompt(text) {
    try {
      if (frame && frame.contentWindow) {
        frame.contentWindow.postMessage({ type: 'solopilot:prompt', text }, window.location.origin);
      }
    } catch (_) {
      // 跨域不会发生，但保持兜底
    }
  }

  function markFrameReady() {
    if (frameReady) return;
    frameReady = true;
    window.clearTimeout(loadTimer);
    window.clearTimeout(slowTimer);
    window.clearTimeout(hintTimer);
    // 让 App 自己的首帧/加载占位先接上，再做柔和交叉淡入。
    window.setTimeout(() => {
      if (!phoneScreen) return;
      phoneScreen.classList.add('is-ready');
      window.setTimeout(() => {
        const queued = pendingPrompts.splice(0);
        queued.forEach(postPrompt);
      }, 750);
    }, 320);
  }

  function resetLoaderState() {
    frameReady = false;
    if (phoneScreen) phoneScreen.classList.remove('is-ready');
    if (loaderHint) {
      loaderHint.textContent = '正在准备你的真机体验…';
      loaderHint.classList.remove('is-error');
    }
    if (loadTimer) window.clearTimeout(loadTimer);
    if (slowTimer) window.clearTimeout(slowTimer);
    if (hintTimer) window.clearTimeout(hintTimer);
    loadTimer = window.setTimeout(() => {
      if (frameReady) return;
      if (loaderHint) loaderHint.textContent = '网络较慢，正在载入体验账号…';
      slowTimer = window.setTimeout(() => {
        if (frameReady) return;
        if (loaderHint) {
          loaderHint.innerHTML = '加载较慢 · <button type="button" id="retryLoader">点此重试</button>';
          loaderHint.classList.add('is-error');
          const retry = $('#retryLoader');
          if (retry) retry.addEventListener('click', () => reloadFrame(true));
        }
      }, 14000);
    }, 9000);
  }

  function reloadFrame(fromRetry = false) {
    if (!frame) return;
    resetLoaderState();
    pendingPrompts = [];
    frame.src = appUrl(true);
    if (!fromRetry) showToast('已重置演示，正在重新载入体验账号');
  }

  if (frame) {
    resetLoaderState();
    frame.addEventListener('load', markFrameReady);
    // 极少数情况下 defer 脚本执行前 load 已经完成；补一次检查。
    window.setTimeout(() => {
      try {
        if (frame.contentDocument && frame.contentDocument.querySelector('flutter-view')) {
          markFrameReady();
        }
      } catch (_) {
        // ignore
      }
    }, 3500);
  }

  if (resetBtn) resetBtn.addEventListener('click', () => reloadFrame(false));

  // 全屏新窗口打开：与 iframe 使用同一个免登体验地址。
  const openFull = $('#openFullscreen');
  if (openFull) openFull.href = appUrl(false);

  // 导航、Hero 与说明处的“立即体验”按钮：平滑聚焦右侧真机。
  function focusPhone() {
    if (phoneShell) {
      phoneShell.classList.remove('is-highlight');
      // 重新触发 CSS 动画
      void phoneShell.offsetWidth;
      phoneShell.classList.add('is-highlight');
      window.setTimeout(() => phoneShell.classList.remove('is-highlight'), 1600);
    }
    if (window.matchMedia('(max-width: 980px)').matches) {
      const phoneColumn = phoneShell ? phoneShell.closest('.phone-column') : null;
      if (phoneColumn) phoneColumn.scrollIntoView({ behavior: 'smooth', block: 'center' });
    } else {
      const top = (phoneShell ? phoneShell.getBoundingClientRect().top : 0) + window.scrollY - 86;
      window.scrollTo({ top: Math.max(0, top), behavior: 'smooth' });
    }
    if (frame && frameReady) {
      window.setTimeout(() => {
        try { frame.focus({ preventScroll: true }); } catch (_) { /* ignore */ }
      }, 520);
    }
  }
  $$('[data-focus-phone]').forEach((el) => el.addEventListener('click', focusPhone));

  /* ---------------- 30-second scripts ---------------- */
  $$('.script-card').forEach((card) => {
    card.addEventListener('click', async () => {
      const promptText = card.dataset.prompt || '';
      if (!promptText) return;
      await copyText(promptText);

      if (frame) {
        if (frameReady) {
          postPrompt(promptText);
        } else {
          pendingPrompts.push(promptText);
        }
      }

      // 让右侧真机在视觉上回应这次点击
      if (phoneShell) {
        phoneShell.classList.remove('is-highlight');
        void phoneShell.offsetWidth;
        phoneShell.classList.add('is-highlight');
        window.setTimeout(() => phoneShell.classList.remove('is-highlight'), 1500);
      }

      showToast('已复制测试话术，可在右侧对话框直接粘贴发送');
    });
  });

  /* ---------------- Dynamic QR ---------------- */
  function mobileUrl() {
    const url = new URL('./', window.location.href);
    url.search = '?guest=1&from=qr';
    url.hash = '';
    return url.toString();
  }

  function renderQr() {
    const host = $('#qr');
    if (!host) return;
    const url = mobileUrl();
    const openMobile = $('#openMobile');
    if (openMobile) openMobile.href = './app/?guest=1&from=qr' + APP_HASH;

    if (typeof window.qrcode !== 'function') {
      host.textContent = '二维码生成失败，请刷新页面';
      return;
    }

    try {
      const qr = window.qrcode(0, 'M');
      qr.addData(url);
      qr.make();
      const count = qr.getModuleCount();
      const quiet = 2;
      const size = count + quiet * 2;
      let path = '';
      for (let row = 0; row < count; row += 1) {
        for (let col = 0; col < count; col += 1) {
          if (qr.isDark(row, col)) {
            path += `M${col + quiet} ${row + quiet}h1v1h-1z`;
          }
        }
      }
      host.innerHTML =
        `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size} ${size}" ` +
        `shape-rendering="crispEdges" role="img" aria-label="SoloPilot 有余 手机端体验二维码">` +
        `<rect width="${size}" height="${size}" fill="#ffffff"/>` +
        `<path d="${path}" fill="#181a1f"/></svg>`;
      host.dataset.url = url;
    } catch (_) {
      host.textContent = '二维码生成失败，请刷新页面';
    }
  }
  renderQr();

  /* ---------------- Android download (optional) ---------------- */
  const androidDownload = $('#androidDownload');
  if (androidDownload) {
    if (ANDROID_APK_URL) {
      androidDownload.href = ANDROID_APK_URL;
      androidDownload.hidden = false;
    } else {
      androidDownload.hidden = true;
    }
  }

  /* ---------------- Nav active state / shadow ---------------- */
  const nav = $('#siteNav');
  const navLinks = $$('[data-nav]');
  const sections = navLinks
    .map((link) => document.getElementById(link.dataset.nav))
    .filter(Boolean);

  function setActiveNav(id) {
    navLinks.forEach((link) => {
      link.classList.toggle('is-active', link.dataset.nav === id);
    });
  }

  if ('IntersectionObserver' in window && sections.length) {
    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries
          .filter((entry) => entry.isIntersecting)
          .sort((a, b) => b.intersectionRatio - a.intersectionRatio)[0];
        if (visible) setActiveNav(visible.target.id);
      },
      { rootMargin: '-20% 0px -62% 0px', threshold: [0, 0.15, 0.4] },
    );
    sections.forEach((section) => observer.observe(section));
  }

  let navTicking = false;
  function paintNav() {
    if (nav) nav.classList.toggle('is-scrolled', window.scrollY > 8);
    navTicking = false;
  }
  window.addEventListener(
    'scroll',
    () => {
      if (navTicking) return;
      navTicking = true;
      window.requestAnimationFrame(paintNav);
    },
    { passive: true },
  );
  paintNav();
})();
