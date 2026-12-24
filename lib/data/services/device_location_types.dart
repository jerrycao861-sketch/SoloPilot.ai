/// 设备给的坐标（WGS-84），只交给服务端换成地标。
class DeviceFix {
  const DeviceFix(this.lat, this.lng, this.accuracy);
  final double lat;
  final double lng;
  final double? accuracy;

  Map<String, Object?> toJson() => {
    'lat': lat,
    'lng': lng,
    if (accuracy != null) 'accuracy': accuracy,
  };
}

/// 定位授权：granted 可以直接取；prompt 取的时候会弹系统授权；denied 被拒；
/// unsupported 这个设备（或这个浏览器）取不了。
enum LocationAccess { granted, prompt, denied, unsupported }

class LocationFailure implements Exception {
  const LocationFailure(this.access, this.message);
  final LocationAccess access;
  final String message;
}
