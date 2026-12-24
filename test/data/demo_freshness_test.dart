import 'package:flutter_test/flutter_test.dart';
import 'package:zhuanqiandazi/data/demo/demo_freshness.dart';

void main() {
  final now = DateTime(2026, 12, 25, 10);

  test('shifts dates and weekdays to the current day', () {
    final value = DemoFreshness.shiftToToday(
      '2026-12-02 周三 · 今天 · 12月2日 周三 · 明天 · 12月3日 周四',
      now: now,
    );
    expect(value, '2026-12-25 周五 · 今天 · 12月25日 周五 · 明天 · 12月26日 周六');
  });

  test('keeps weekly wording and shifts epoch timestamps', () {
    final value = DemoFreshness.shiftToToday({
      'at': 1796175000000,
      'note': '每周一至周五',
      'padded': '12月02日',
    }, now: now) as Map<String, dynamic>;
    expect(value['note'], '每周一至周五');
    expect(value['at'], 1796175000000 + 23 * Duration.millisecondsPerDay);
    expect(value['padded'], '12月25日');
  });

  test('reassembles streaming dates that span chunks', () {
    final events = <Map<String, dynamic>>[
      {'type': 'TEXT_MESSAGE_START', 'messageId': 'm1', 'role': 'assistant'},
      {'type': 'TEXT_MESSAGE_CONTENT', 'messageId': 'm1', 'delta': '明天是12'},
      {'type': 'TEXT_MESSAGE_CONTENT', 'messageId': 'm1', 'delta': '月3日 周'},
      {'type': 'TEXT_MESSAGE_CONTENT', 'messageId': 'm1', 'delta': '四，别忘'},
      {'type': 'TEXT_MESSAGE_END'},
    ];
    final value = DemoFreshness.shiftToToday(events, now: now) as List<dynamic>;
    final text = value
        .whereType<Map<String, dynamic>>()
        .where((event) => event['type'] == 'TEXT_MESSAGE_CONTENT')
        .map((event) => event['delta'] as String)
        .join();
    expect(text, '明天是12月26日 周六，别忘');
  });

  test('restarts pending promise deadlines ten minutes from now', () {
    final value = DemoFreshness.refreshDeadlines({
      'state': 'pending',
      'deadline': 1,
    }, now: now) as Map<String, dynamic>;
    expect(
      value['deadline'],
      now.add(const Duration(minutes: 10)).millisecondsSinceEpoch,
    );
  });

  test('shifts short date formats without touching slot ids', () {
    final value = DemoFreshness.shiftToToday(
      '已确认履约承诺 · 12/2 09:30；完成于 12-01 08:30:00；'
      'slots ["4-17","12-25"]；12/15 10:00；'
      '2026-12-02T01:30:00.000Z；保障时间 12 月 2 日 09:30–12:00',
      now: now,
    );
    expect(
      value,
      '已确认履约承诺 · 12/25 09:30；完成于 12-24 08:30:00；'
      'slots ["4-17","12-25"]；01/07 10:00；'
      '2026-12-25T01:30:00.000Z；保障时间 12月25日 09:30–12:00',
    );
  });
}
