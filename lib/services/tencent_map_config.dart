/// 腾讯位置服务配置：Key 与环境切换。
library;

import 'package:flutter/services.dart' show appFlavor;

class TencentMapConfig {
  TencentMapConfig._();

  /// 是否使用正式环境 Key：`--flavor prod` 用正式 Key，其余（dev/无 flavor）用测试 Key。
  static bool get production => appFlavor == 'prod';

  static const String testKey = String.fromEnvironment('PA_TENCENT_MAP_DEV');
  static const String prodKey = String.fromEnvironment('PA_TENCENT_MAP_PROD');

  /// 当前生效的 Key（地图 SDK 与 WebService 共用同一套 Key）。
  static String get key => production ? prodKey : testKey;

  static const String webServiceBase = 'https://apis.map.qq.com';
}
