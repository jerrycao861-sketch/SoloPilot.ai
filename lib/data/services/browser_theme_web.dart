import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Keeps iOS Safari's status-bar / bottom toolbar sample in step with the
/// active tab canvas (gallery white in chat, warm grey on the four tool tabs).
///
/// [resample] flips the meta through a near value and back on the next frame:
/// Safari keeps the tint it sampled from the warm Flutter splash until the
/// meta actually changes, so a plain no-op write is not enough after login.
void setBrowserThemeColor(String hex, {bool resample = false}) {
  final meta = web.document.querySelector('meta[name="theme-color"]');
  if (meta == null) return;
  final target = hex.toLowerCase();
  if (!resample) {
    if ((meta.getAttribute('content') ?? '').toLowerCase() != target) {
      meta.setAttribute('content', target);
    }
    return;
  }
  // Nudge the document background as well as the meta tag. Safari's bottom
  // toolbar is sampled from the page behind it; after the warm Flutter splash
  // it needs a real value change + next-frame paint to drop that old tint.
  final root = web.document.documentElement as web.HTMLElement?;
  final body = web.document.body;
  meta.setAttribute('content', target == '#ffffff' ? '#fefefe' : '#fefefd');
  root?.style.backgroundColor = '#fefefe';
  body?.style.backgroundColor = '#fefefe';
  web.window.requestAnimationFrame(
    ((num _) {
      meta.setAttribute('content', target);
      root?.style.backgroundColor = '#ffffff';
      body?.style.backgroundColor = '#ffffff';
    }).toJS,
  );
}
