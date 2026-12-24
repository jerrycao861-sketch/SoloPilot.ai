// 在新窗口打开外部地址（H5：window.open；原生：交给系统）。
export 'open_url_native.dart' if (dart.library.js_interop) 'open_url_web.dart';
