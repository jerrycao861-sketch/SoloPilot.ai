// 页内实时取景（checkin.vue）：H5 用浏览器摄像头，原生 App 用 camera 插件。
export 'live_camera_native.dart'
    if (dart.library.js_interop) 'live_camera_web.dart';
