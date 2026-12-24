/// 地图选址：常用出发地通过地图搜索选定。
///
/// 来源：原设计稿/src/demo/mapPick.ts
library;

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.district,
    required this.street,
    required this.x,
    required this.y,
  });

  final String id, name, district, street;

  /// 在示意地图上的位置（百分比）。
  final int x, y;
}

const List<Place> places = [
  Place(
    id: 'p1',
    name: '宝山万达广场',
    district: '宝山区',
    street: '一二八纪念路988号',
    x: 42,
    y: 38,
  ),
  Place(
    id: 'p2',
    name: '上海大学（宝山校区）',
    district: '宝山区',
    street: '上大路99号',
    x: 55,
    y: 40,
  ),
  Place(
    id: 'p3',
    name: '顾村公园',
    district: '宝山区',
    street: '沪太路4788号',
    x: 30,
    y: 62,
  ),
  Place(
    id: 'p4',
    name: '美兰湖',
    district: '宝山区',
    street: '罗店镇美兰湖路',
    x: 20,
    y: 22,
  ),
  Place(
    id: 'p5',
    name: '吴淞口国际邮轮港',
    district: '宝山区',
    street: '宝杨路1号',
    x: 82,
    y: 70,
  ),
  Place(
    id: 'p6',
    name: '宝杨路地铁站',
    district: '宝山区',
    street: '宝杨路与同济路交叉口',
    x: 76,
    y: 58,
  ),
  Place(
    id: 'p7',
    name: '大华虎城',
    district: '宝山区',
    street: '大华三路168号',
    x: 24,
    y: 46,
  ),
  Place(
    id: 'p8',
    name: '宝山宝龙广场',
    district: '宝山区',
    street: '牡丹江路1366号',
    x: 62,
    y: 66,
  ),
  Place(
    id: 'p9',
    name: '经纬汇',
    district: '宝山区',
    street: '沪太路1933号',
    x: 48,
    y: 16,
  ),
  Place(
    id: 'p10',
    name: '通河新村',
    district: '宝山区',
    street: '通河路90号',
    x: 12,
    y: 28,
  ),
  Place(
    id: 'p11',
    name: '淞南镇',
    district: '宝山区',
    street: '淞南路368号',
    x: 34,
    y: 34,
  ),
  Place(
    id: 'p12',
    name: '宝山体育馆',
    district: '宝山区',
    street: '永清路670号',
    x: 86,
    y: 86,
  ),
];

/// 定位所在的地点（示意）：地图打开时先把这里放在中心。
const String nearbyId = 'p1';

/// 存到「我的时间」里的地址文字：「宝山万达广场 · 宝山区一二八纪念路988号」。
String placeText(Place p) => '${p.name} · ${p.district}${p.street}';

/// 常用出发地取用户选的地标名（如「宝山万达广场」）。
String placeLandmark(String text) {
  if (text.isEmpty) return '';
  for (final p in places) {
    if (text.contains(p.name)) return p.name;
  }
  final parts = text.split(' · ');
  final name = parts.first;
  final address = parts.length > 1 ? parts[1] : '';
  final isCity = RegExp(r'^[\u4e00-\u9fa5]{2,3}市?$').hasMatch(name);
  return isCity && address.isNotEmpty ? address.replaceFirst('上海市', '') : name;
}

/// 按关键词过滤固定地点；空关键词返回前 6 个「附近地址」。
List<Place> searchPlaces(String keyword) {
  final k = keyword.trim();
  if (k.isEmpty) return places.take(6).toList();
  return places
      .where((p) => (p.name + p.district + p.street).contains(k))
      .toList();
}
