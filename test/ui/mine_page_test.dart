import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/data/repositories/biz_repository.dart';
import 'package:zhuanqiandazi/data/services/gateway.dart';
import 'package:zhuanqiandazi/ui/features/business/views/panels.dart';

void main() {
  testWidgets('常用功能使用「我的赚钱偏好」入口', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final client = MockClient((_) async => http.Response('', 500));
    addTearDown(client.close);
    final biz = BizRepository(
      Gateway(Uri.parse('https://test.example'), client: client),
      (userId: 'user', token: 'tok'),
    );
    addTearDown(biz.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: MinePage(biz: biz, embedded: true, onLogout: () async {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的赚钱偏好'), findsOneWidget);
    expect(find.text('我的委托'), findsNothing);
  });
}
