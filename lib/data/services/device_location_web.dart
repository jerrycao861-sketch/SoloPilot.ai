import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'device_location_types.dart';

/// 不弹授权，只看浏览器记下的授权状态；浏览器不支持查询时按「取的时候再问」处理。
Future<LocationAccess> locationAccess() async {
  if (!web.window.isSecureContext) return LocationAccess.unsupported;
  try {
    final status = await web.window.navigator.permissions
        .query({'name': 'geolocation'}.jsify()! as JSObject)
        .toDart;
    return switch (status.state) {
      'granted' => LocationAccess.granted,
      'denied' => LocationAccess.denied,
      _ => LocationAccess.prompt,
    };
  } catch (_) {
    return LocationAccess.prompt;
  }
}

/// 取一次粗略位置（不要高精度），8 秒取不到算失败；1 分钟内的缓存位置可以直接用。
Future<DeviceFix> locateDevice() {
  if (!web.window.isSecureContext) {
    return Future.error(
      const LocationFailure(LocationAccess.unsupported, '当前网页不能定位，可以先用常用出发地。'),
    );
  }
  final done = Completer<DeviceFix>();
  web.window.navigator.geolocation.getCurrentPosition(
    (web.GeolocationPosition position) {
      final coords = position.coords;
      if (!done.isCompleted) {
        done.complete(
          DeviceFix(coords.latitude, coords.longitude, coords.accuracy),
        );
      }
    }.toJS,
    (web.GeolocationPositionError error) {
      if (done.isCompleted) return;
      done.completeError(
        error.code == 1
            ? const LocationFailure(
                LocationAccess.denied,
                '定位权限没开，在浏览器地址栏左边的网站设置里允许定位后再试。',
              )
            : const LocationFailure(LocationAccess.prompt, '这次没定位到，稍后再试。'),
      );
    }.toJS,
    web.PositionOptions(
      enableHighAccuracy: false,
      timeout: 8000,
      maximumAge: 60000,
    ),
  );
  return done.future;
}
