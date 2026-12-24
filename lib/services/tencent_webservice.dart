/// 腾讯位置服务 WebService：静态图 / 地理编码 / 逆地理编码 / 周边搜索。
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'tencent_map_config.dart';

/// 一个地点（周边搜索 / 逆地理编码结果）。
class TencentPlace {
  const TencentPlace({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.district = '',
    this.province = '',
    this.city = '',
  });

  final String name;
  final String address;
  final double latitude, longitude;
  final String district, province, city;
}

class TencentWebService {
  TencentWebService._();

  /// 统一 GET + 日志（便于排查 Key/权限/参数问题）。
  static Future<Map<String, dynamic>?> _get(Uri uri) async {
    debugPrint('[TencentWS] GET $uri');
    try {
      final res = await http.get(uri);
      final body = utf8.decode(res.bodyBytes);
      final preview = body.length > 400 ? '${body.substring(0, 400)}…' : body;
      debugPrint('[TencentWS] http=${res.statusCode} body=$preview');
      if (res.statusCode != 200) return null;
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[TencentWS] ERROR $e');
      return null;
    }
  }

  /// 静态地图图片 URL（履约详情里展示的地图图片）。
  /// 对齐 demo tencentMap.ts 的 staticMapSrc：size 用 x、markers 需编码、带 scale。
  static String staticMapUrl({
    required double latitude,
    required double longitude,
    int zoom = 16,
    int width = 600,
    int height = 300,
    int scale = 2,
  }) {
    final markers = Uri.encodeComponent(
      'size:large|color:red|$latitude,$longitude',
    );
    return '${TencentMapConfig.webServiceBase}/ws/staticmap/v2/?'
        'center=$latitude,$longitude&zoom=$zoom&size=${width}x$height'
        '&scale=$scale&markers=$markers&key=${TencentMapConfig.key}';
  }

  /// 地理编码：地址 → 经纬度。成功返回 (latitude, longitude)，失败返回 null。
  static Future<(double, double)?> geocode(String address) async {
    final uri = Uri.parse(
      '${TencentMapConfig.webServiceBase}/ws/geocoder/v1/?key=${TencentMapConfig.key}'
      '&address=${Uri.encodeComponent(address)}',
    );
    final body = await _get(uri);
    if (body == null || body['status'] != 0) return null;
    final result = body['result'] as Map<String, dynamic>;
    final location = result['location'] as Map<String, dynamic>?;
    final lat = (location?['lat'] as num?)?.toDouble();
    final lng = (location?['lng'] as num?)?.toDouble();
    return (lat != null && lng != null) ? (lat, lng) : null;
  }

  /// 逆地理编码：经纬度 → 地址。
  static Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse(
      '${TencentMapConfig.webServiceBase}/ws/geocoder/v1/?key=${TencentMapConfig.key}'
      '&location=$latitude,$longitude',
    );
    final body = await _get(uri);
    if (body == null || body['status'] != 0) return null;
    final result = body['result'] as Map<String, dynamic>;
    final addr = result['address'] as String?;
    return (addr != null && addr.isNotEmpty) ? addr : null;
  }

  /// 周边搜索：以坐标为中心，返回附近地点列表。
  /// 腾讯地点搜索要求 keyword 非空；空关键词时用「生活服务」作默认类目（附近地址）。
  static Future<List<TencentPlace>> nearbySearch({
    required double latitude,
    required double longitude,
    String keyword = '',
    int radius = 1000,
    int pageSize = 20,
  }) async {
    final boundary = Uri.encodeComponent(
      'nearby($latitude,$longitude,$radius,1)',
    );
    final kw = keyword.trim().isEmpty ? '生活服务' : keyword.trim();
    final uri = Uri.parse(
      '${TencentMapConfig.webServiceBase}/ws/place/v1/search?key=${TencentMapConfig.key}'
      '&keyword=${Uri.encodeComponent(kw)}&boundary=$boundary'
      '&page_size=$pageSize&page_index=1&orderby=_distance',
    );
    final body = await _get(uri);
    if (body == null || body['status'] != 0) return const [];
    final data = body['data'] as List<dynamic>? ?? const [];
    return data
        .map((item) {
          final map = item as Map<String, dynamic>;
          final location = map['location'] as Map<String, dynamic>? ?? const {};
          final adInfo = map['ad_info'] as Map<String, dynamic>? ?? const {};
          return TencentPlace(
            name: (map['title'] as String?) ?? '',
            address: (map['address'] as String?) ?? '',
            latitude: (location['lat'] as num?)?.toDouble() ?? 0,
            longitude: (location['lng'] as num?)?.toDouble() ?? 0,
            province: (adInfo['province'] as String?) ?? '',
            city: (adInfo['city'] as String?) ?? '',
            district: (adInfo['district'] as String?) ?? '',
          );
        })
        .where((p) => p.name.isNotEmpty)
        .toList();
  }
}
