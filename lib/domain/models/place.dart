/// 出发地选择结果（腾讯地图选点）。
///
/// 来源：原设计稿/src/demo/mapPick.ts。升级为真实腾讯地图后，本地固定地点列表不再使用，
/// 这里只保留 [Place] 结构（名称 + 地址 + 经纬度）与「名字 · 地址」的存取 / 回显工具。
library;

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String id, name, address;
  final double latitude, longitude;
}

/// 存到「我的时间」里的地址文字：「宝山万达广场 · 上海市宝山区一二八纪念路988号」。
String placeText(Place p) {
  final address = p.address.trim();
  return address.isEmpty ? p.name : '${p.name} · $address';
}

/// 常用出发地取用户选的名字（如「宝山万达广场」）；存的是纯城市名时退回地址。
String placeLandmark(String text) {
  if (text.isEmpty) return '';
  final parts = text.split(' · ');
  final name = parts.first.trim();
  final address = parts.length > 1 ? parts[1] : '';
  final isCity = RegExp(r'^[\u4e00-\u9fa5]{2,3}市?$').hasMatch(name);
  return isCity && address.isNotEmpty ? address.replaceFirst('上海市', '') : name;
}
