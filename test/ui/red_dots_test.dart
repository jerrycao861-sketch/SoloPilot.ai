import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/ui/core/red_dots.dart';
import 'package:zhuanqiandazi/ui/features/business/views/panels.dart';

/// 红点：新卡亮、看过灭、两处分开清、刷新后不变（原设计稿 firstBundle.ts / walletNotice.ts）。
void main() {
  String? saved;
  RedDots open() =>
      RedDots(read: () async => saved, write: (value) async => saved = value);
  setUp(() => saved = null);

  test('a new card lights its dots and each is cleared on its own', () async {
    final dots = open();
    await dots.show({RedDot.orders: 'a', RedDot.pending: 'a'});
    expect(RedDot.values.where(dots.lit), [RedDot.orders, RedDot.pending]);

    await dots.clear(RedDot.orders);
    expect(RedDot.values.where(dots.lit), [RedDot.pending]);

    // 刷新：看过的不再亮，没看过的还亮。
    final again = open();
    await again.show({RedDot.orders: 'a', RedDot.pending: 'a'});
    expect(RedDot.values.where(again.lit), [RedDot.pending]);

    // 又挑到一批；换了场景、卡不在了就灭。
    await again.show({RedDot.orders: 'b', RedDot.wallet: 'p'});
    expect(RedDot.values.where(again.lit), [RedDot.orders, RedDot.wallet]);
    await again.show({});
    expect(RedDot.values.where(again.lit), isEmpty);
  });

  test('a page opened before the conversation still counts as seen', () async {
    await open().show({RedDot.wallet: 'p'});
    final dots = open();
    await dots.clear(RedDot.wallet);
    await dots.show({RedDot.wallet: 'p'});
    expect(dots.lit(RedDot.wallet), isFalse);
  });

  testWidgets('only the marked filter shows a dot', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FilterTabs(
          items: const {'all': ('全部', 2), 'pending': ('待开始', 1)},
          value: 'all',
          dot: 'pending',
          onChanged: (_) {},
        ),
      ),
    );
    expect(find.byType(RedDotMark), findsOneWidget);
  });
}
