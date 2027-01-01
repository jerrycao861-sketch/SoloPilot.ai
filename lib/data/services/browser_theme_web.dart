import 'package:web/web.dart' as web;

/// Keeps iOS Safari's status-bar sample in step with the active tab canvas
/// (gallery white in chat, warm grey on the four tool tabs).
void setBrowserThemeColor(String hex) {
  final meta = web.document.querySelector('meta[name="theme-color"]');
  meta?.setAttribute('content', hex);
}
