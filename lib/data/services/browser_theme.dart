// H5：动态同步 iOS Safari / PWA 顶部状态栏的 theme-color；原生为空操作。
export 'browser_theme_native.dart'
    if (dart.library.js_interop) 'browser_theme_web.dart';
