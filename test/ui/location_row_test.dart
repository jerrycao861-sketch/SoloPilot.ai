import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/data/repositories/biz_repository.dart';
import 'package:zhuanqiandazi/data/services/gateway.dart';
import 'package:zhuanqiandazi/domain/models/session.dart';
import 'package:zhuanqiandazi/ui/features/business/views/location_row.dart';

const _current = {
  'label': '宝山万达广场附近',
  'at': '2026-12-07T10:32:00+08:00',
  'fresh': true,
};
const _origin = {'id': 'p13', 'name': '日月光中心'};

Future<List<Json>> _pump(WidgetTester tester, Json first) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  var shown = first;
  final writes = <Json>[];
  final client = MockClient((request) async {
    expect(request.url.path, startsWith('/agent/location'));
    if (request.method == 'PUT') {
      final body = jsonDecode(request.body) as Json;
      writes.add(body);
      shown = {...shown, 'mode': body['mode']};
    }
    return http.Response.bytes(utf8.encode(jsonEncode(shown)), 200);
  });
  addTearDown(client.close);
  final biz = BizRepository(
    Gateway(Uri.parse('https://test.example'), client: client),
    (userId: 'user', token: 'tok'),
  );
  addTearDown(biz.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(child: LocationRow(biz: biz)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return writes;
}

void main() {
  testWidgets('用常用出发地：显示小房子和地标，点开可以换', (tester) async {
    final writes = await _pump(tester, {
      'mode': 'origin',
      'current': _current,
      'origin': _origin,
    });
    expect(find.text('日月光中心（常用出发地）'), findsOneWidget);

    await tester.tap(find.text('日月光中心（常用出发地）'));
    await tester.pumpAndSettle();
    expect(find.text('选择位置'), findsOneWidget);
    // 已有常用出发地：这里不给修改入口，也不再多一句说明。
    expect(find.text('经纪人会按你选的位置找活、算路程'), findsNothing);
    expect(find.text('修改常用出发地 ›'), findsNothing);
    expect(find.text('去设置 ›'), findsNothing);
    expect(find.textContaining('重新定位'), findsOneWidget);

    await tester.tap(find.text('使用当前位置'));
    await tester.pumpAndSettle();
    // 测试里不是浏览器：取不到定位，就直说，不切过去。
    expect(writes, isEmpty);
    expect(find.text('这个版本还不能定位，可以先用常用出发地。'), findsOneWidget);
  });

  testWidgets('用当前定位：显示定位换出的地标', (tester) async {
    await _pump(tester, {
      'mode': 'current',
      'current': _current,
      'origin': _origin,
    });
    expect(find.text('宝山万达广场附近'), findsOneWidget);
  });

  testWidgets('还没定位也没出发地：引导去设置', (tester) async {
    final writes = await _pump(tester, {
      'mode': 'origin',
      'current': null,
      'origin': null,
    });
    expect(find.text('设置位置'), findsOneWidget);
    await tester.tap(find.text('设置位置'));
    await tester.pumpAndSettle();
    expect(find.text('还没有设置'), findsOneWidget);
    expect(find.text('去设置 ›'), findsOneWidget);
    expect(writes, isEmpty);
  });
}
