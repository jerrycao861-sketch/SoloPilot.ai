import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhuanqiandazi/data/demo/demo_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generates task details for cards and page orders', () async {
    final data = await DemoData.load(rootBundle);

    final fromScene =
        data.pages['orderDetail?scheduleId=FW-ASSISTANT-DEMO-1796176800000-entrust-0']
            as Map<String, dynamic>;
    expect(fromScene['title'], '餐厅迎宾');
    final detail = fromScene['detail'] as Map<String, dynamic>;
    expect((detail['status'] as Map)['text'], '待开始');
    expect(detail['steps'], isA<List<Object?>>());
    expect((detail['steps'] as List<Object?>).length, 4);
    final today = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    expect(
      ((fromScene['requirements'] as Map<String, dynamic>)['schedule']
          as Map<String, dynamic>)['date'],
      '${today.year}-${two(today.month)}-${two(today.day)}',
    );

    final orders = (data.pages['orders'] as List<Object?>)
        .cast<Map<String, dynamic>>();
    for (final order in orders) {
      final id = order['id'] as String;
      expect(
        data.pages['orderDetail?scheduleId=$id'],
        isNotNull,
        reason: 'missing detail for $id',
      );
    }
  });
}
