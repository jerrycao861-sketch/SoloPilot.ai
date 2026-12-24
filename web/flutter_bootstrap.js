{{flutter_js}}
{{flutter_build_config}}
// useColorEmoji：剧本里的 👇 💪 🎉 按彩色显示（旧版 App 用的是系统彩色 emoji）。不开时用单色的 Noto Emoji。
// 两种 emoji 字体都由引擎按需从 fontFallbackBaseUrl（默认 fonts.gstatic.com）拉分片；上线前改为自托管。
// 系统字体：浏览器有 TextCluster 时由浏览器排字，直接用系统字体（main_web.dart 读这个标记，不再下载思源黑体）。
// 条件与 flutter.js 选 webparagraph 引擎的条件一致；Chrome 目前要打开实验开关才有，其余浏览器照旧。
window.paSystemFont =
  (navigator.vendor === 'Google Inc.' || navigator.userAgent.includes('Edg/')) &&
  'TextCluster' in window && 'ImageDecoder' in window && 'v8BreakIterator' in Intl && 'Segmenter' in Intl;
_flutter.loader.load({config: {
  canvasKitBaseUrl: 'canvaskit/', useColorEmoji: true, preferWebParagraph: window.paSystemFont,
}});
