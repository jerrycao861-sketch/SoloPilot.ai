import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/domain/models/availability.dart';
import 'package:zhuanqiandazi/ui/features/conversation/views/cards/card_style.dart';
import 'package:zhuanqiandazi/ui/features/conversation/views/cards/weekly_time_sheet.dart';

void main() {
  testWidgets(
    'a range under two hours must be completed before it can be used',
    (tester) async {
      Availability? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => saved = await showWeeklyTimeSheet(
                  context,
                  Availability(),
                  '2026-11-30',
                ),
                child: const Text('设置时间'),
              ),
            ),
          ),
        ),
      );
      Future<void> cell(String label) async {
        tester.semantics.tap(find.semantics.byLabel(label));
        await tester.pumpAndSettle();
      }

      final confirm = find.widgetWithText(PaButton, '确定').last;
      await tester.tap(find.text('设置时间'));
      await tester.pumpAndSettle();
      for (final time in ['09:00–09:30', '09:30–10:00', '10:00–10:30']) {
        await cell('周三 $time');
      }
      expect(find.text('有时段不足 2 小时，可点虚线格补足'), findsOneWidget);
      expect(tester.widget<PaButton>(confirm).onPressed, isNull);
      await cell('周三 10:30–11:00');
      expect(find.text('有时段不足 2 小时，可点虚线格补足'), findsNothing);
      expect(find.text('已选 2 小时'), findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(saved!.toJson(), {
        'weekly': [
          {'weekday': 3, 'start': '09:00', 'end': '11:00'},
        ],
        'dates': <Object?>[],
      });
    },
  );

  testWidgets('weekly hours and dates replace each other; long press drags', (
    tester,
  ) async {
    const today = '2026-11-30';
    Availability? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => saved = await showWeeklyTimeSheet(
                context,
                Availability.fromJson({
                  'weekly': [
                    {'weekday': 1, 'start': '09:00', 'end': '11:00'},
                  ],
                  'dates': <Object?>[],
                }),
                today,
              ),
              child: const Text('编辑时间'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('编辑时间'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('指定日期'));
    await tester.pumpAndSettle();
    expect(find.text('已选未来 30 天 0 小时'), findsOneWidget);

    // 从 11/30 09:00 按住，往下拖到 10:30 那格，再往右带上 12/1。
    final grid = tester.getTopLeft(
      find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter.runtimeType.toString() == '_GridPainter',
      ),
    );
    final first = grid + const Offset(23, 14 + 18 * 22 + 11);
    final press = await tester.startGesture(first);
    await tester.pump(const Duration(milliseconds: 350));
    await press.moveTo(first + const Offset(46, 3 * 22));
    await tester.pump();
    await press.up();
    await tester.pumpAndSettle();
    expect(find.text('已选未来 30 天 4 小时'), findsOneWidget);
    await tester.tap(find.widgetWithText(PaButton, '确定'));
    await tester.pumpAndSettle();
    const slots = [
      {'start': '09:00', 'end': '11:00'},
    ];
    expect(saved!.toJson(), {
      'weekly': <Object?>[],
      'dates': [
        {'date': today, 'slots': slots},
        {'date': '2026-12-01', 'slots': slots},
      ],
    });
  });

  testWidgets('a drag is not interrupted by the two-hour hint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeeklyTimeSheet(initial: Availability(), today: '2026-11-30'),
        ),
      ),
    );
    final hint = find.text('有时段不足 2 小时，可点虚线格补足');
    final grid = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          w.painter.runtimeType.toString() == '_GridPainter',
    );
    Set<(int, int)> dashed() =>
        (tester.widget<CustomPaint>(grid).painter! as dynamic).extensions
            as Set<(int, int)>;

    // 周一 09:00 按住：还没拖够 2 小时，也不提示，格子不移位。
    final origin = tester.getTopLeft(grid);
    final first = origin + const Offset(23, 14 + 18 * 22 + 11);
    final press = await tester.startGesture(first);
    await tester.pump(const Duration(milliseconds: 350));
    await press.moveTo(first + const Offset(0, 22));
    await tester.pump();
    expect(find.text('已选 1 小时'), findsOneWidget);
    expect(hint, findsNothing);
    expect(dashed(), isEmpty);
    expect(tester.getTopLeft(grid), origin);

    await press.up();
    await tester.pump();
    expect(hint, findsOneWidget);
    expect(dashed(), {(0, 17), (0, 20)});
  });
}
