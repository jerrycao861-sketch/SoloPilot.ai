import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/data/repositories/biz_repository.dart';
import 'package:zhuanqiandazi/data/services/gateway.dart';
import 'package:zhuanqiandazi/ui/features/business/views/panels.dart';

void main() {
  for (final extraRows in [16, 0]) {
    testWidgets('日程时间抽屉和日期吸顶（额外 $extraRows 行）', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.now();
      String key(DateTime d) =>
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      var reads = 0;
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/api/biz/mini/checkin/queryScheduleListv3') {
          reads++;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'data': {
                  'list': [
                    {
                      'id': 'S1',
                      'jobName': '门店陈列支持',
                      'companyName': '盒马鲜生',
                      'workDate': key(now),
                      'workStartTime': '15:00',
                      'workEndTime': '19:00',
                      'orderAmount': '200',
                      'actualAmount': '200',
                      'status': 0,
                    },
                    for (var i = 0; i < extraRows; i++)
                      {
                        'id': 'R$i',
                        'jobName': '休息 · 预留时间 $i',
                        'companyName': '盒马鲜生',
                        'workDate': key(now),
                        'workStartTime': '19:15',
                        'workEndTime': '19:30',
                        'orderAmount': '0',
                        'actualAmount': '0',
                        'status': 0,
                      },
                  ],
                },
              }),
            ),
            200,
          );
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url.path}',
        );
      });
      addTearDown(client.close);
      final gateway = Gateway(
        Uri.parse('https://test.example'),
        client: client,
      );
      final biz = BizRepository(gateway, (userId: 'user', token: 'tok'));
      addTearDown(biz.dispose);

      await tester.pumpWidget(MaterialApp(home: SchedulePage(biz: biz)));
      await tester.pumpAndSettle();
      expect(find.text('门店陈列支持'), findsOneWidget);
      expect(reads, 1);

      final date = find.text('今天');
      expect(date.hitTestable(), findsOneWidget);
      await tester.dragFrom(const Offset(190, 610), const Offset(0, -280));
      await tester.pumpAndSettle();
      expect(date.hitTestable(), findsOneWidget);
      final pinned = tester.getTopLeft(date).dy;

      await tester.dragFrom(const Offset(190, 610), const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(date).dy, closeTo(pinned, 0.5));
      expect(find.text('我的日程'), findsOneWidget);

      await tester.dragFrom(const Offset(190, 250), const Offset(0, 520));
      await tester.pumpAndSettle();
      expect(date.hitTestable(), findsOneWidget);
    });
  }
}
