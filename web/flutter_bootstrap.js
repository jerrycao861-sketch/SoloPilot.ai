{{flutter_js}}
{{flutter_build_config}}
// 字体策略（移动端首屏急救）：
// - 能在浏览器里用系统字体排字（webparagraph / TextCluster）时，不下载任何
//   中文字库，直接走 PingFang SC / 系统无衬线。
// - 其余移动端 CanvasKit：首帧只取 180 KB 的 Mobile 子集，首帧之后在后台
//   补全 GB2312 全量字库（同 family，不阻塞首帧）。
// - 回退分片只指向同源 fonts/fallback/，已关闭默认的 Google Fonts CDN 回退，
//   页面不会发出任何跨站字体请求。
// 与 flutter.js 选择 webparagraph 引擎的条件一致：有 TextCluster 就优先系统字体。
window.paSystemFont =
  'TextCluster' in window && 'ImageDecoder' in window && 'v8BreakIterator' in Intl && 'Segmenter' in Intl;
window.paMobile =
  window.matchMedia('(max-width: 767px)').matches ||
  /Android|iPhone|iPad|iPod|Mobile|Windows Phone/i.test(navigator.userAgent);
_flutter.loader.load({config: {
  canvasKitBaseUrl: 'canvaskit/',
  preferWebParagraph: window.paSystemFont,
  fontFallbackBaseUrl: new URL('fonts/fallback/', document.baseURI).toString(),
}});
