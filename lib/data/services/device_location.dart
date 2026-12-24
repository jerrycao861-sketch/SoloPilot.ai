// 设备定位：H5 用浏览器定位；原生端还没接定位插件，先按「定位未开启」处理。
export 'device_location_types.dart';
export 'device_location_native.dart'
    if (dart.library.js_interop) 'device_location_web.dart';
