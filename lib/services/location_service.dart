/// 定位前置服务：递进式——①系统定位服务已开 → ②定位权限 → ③定位。
///
/// 网络不是单独的一步：定位所需的 WiFi/基站辅助由系统定位服务内部完成，
/// App 的 INTERNET 权限在 Flutter/原生里默认可用，iOS 也没有「网络权限」开关。
library;

import 'package:permission_handler/permission_handler.dart';
import 'package:tencent_location_flutter_plugin/tencent_location_flutter_plugin.dart';

import 'tencent_map_config.dart';

/// 定位结果（统一字段，供业务层使用）。
class CurrentLocation {
  const CurrentLocation({
    required this.latitude,
    required this.longitude,
    this.province = '',
    this.city = '',
    this.district = '',
    this.town = '',
    this.street = '',
    this.streetNo = '',
    this.name = '',
    this.address = '',
    this.cityCode = '',
  });

  final double latitude, longitude;
  final String province,
      city,
      district,
      town,
      street,
      streetNo,
      name,
      address,
      cityCode;
}

class LocationException implements Exception {
  const LocationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class LocationService {
  LocationService._();

  static bool _inited = false;

  /// 初始化定位 SDK（隐私合规 + Key）。App 启动后调用一次。
  static Future<void> init() async {
    if (_inited) return;
    await TencentLocationSDK.setPrivacyPolicyAgreement(true);
    await TencentLocationSDK.init(
      androidApiKey: TencentMapConfig.key,
      iosApiKey: TencentMapConfig.key,
    );
    _inited = true;
  }

  /// 递进式定位前置，成功返回当前定位。
  /// 依次检查：①系统定位服务 ②定位权限，通过后才真正定位。
  static Future<CurrentLocation> ensure() async {
    await init();

    // ① 系统定位服务是否打开（Android/iOS 均需）
    final service = await Permission.location.serviceStatus;
    if (service != ServiceStatus.enabled) {
      throw const LocationException('请先在系统设置中打开定位服务');
    }

    // ② 定位权限（Android 运行时权限 / iOS 授权）
    var perm = await Permission.location.status;
    if (perm.isDenied) {
      perm = await Permission.location.request();
    }
    if (perm.isPermanentlyDenied || perm.isRestricted) {
      throw const LocationException('定位权限被关闭，请到系统设置里允许定位');
    }
    if (!perm.isGranted) {
      throw const LocationException('需要定位权限才能使用地图');
    }

    // ③ 定位：单次，POI 级（含省市区乡镇街道/名称/地址）
    final manager = TencentLocationManager();
    try {
      final loc = await manager.startSingleLocation(
        TencentLocationRequest.create()..setRequestLevel(RequestLevel.poi),
      );
      final lat = loc.latitude;
      final lng = loc.longitude;
      if (lat == null || lng == null) {
        throw const LocationException('定位失败，请稍后重试');
      }
      final geo = loc.geoAddress;
      return CurrentLocation(
        latitude: lat,
        longitude: lng,
        province: geo?.province ?? '',
        city: geo?.city ?? '',
        district: geo?.district ?? '',
        town: geo?.town ?? '',
        street: geo?.street ?? '',
        streetNo: geo?.streetNo ?? '',
        name: geo?.name ?? '',
        address: geo?.address ?? '',
        cityCode: geo?.cityCode ?? '',
      );
    } finally {
      await manager.dispose();
    }
  }
}
