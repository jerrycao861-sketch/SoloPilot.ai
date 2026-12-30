import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/data/solo_store.dart';
import 'package:zhuanqiandazi/ui/features/solo/solo_chat.dart';

const _welcome = '嗨，我是有余，你的个人经营副驾。先花 10 秒把你的技能、可接时段和底线时薪定下来，之后每一单我都按你的真实时薪来判断。';
const _quote = '有个客户给 1000 块做详情页，要求改 6 轮，一共 8 小时，接吗？';

Future<void> _pumpChat(WidgetTester tester, SoloStore store) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SoloChatPage(
          store: store,
          onOpenTask: (_) {},
          onOpenSchedule: () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'login chat loads progressively: connecting → welcome → onboarding',
    (tester) async {
      final store = SoloStore(
        restore: false,
        clock: () => DateTime(2026, 12, 30, 10),
      );
      await _pumpChat(tester, store);

      // First paint is a loading row, not the fully rendered welcome/card.
      expect(find.text('正在接入你的经营数据…'), findsOneWidget);
      expect(find.text(_welcome), findsNothing);
      expect(find.text('先定下你的经营底盘'), findsNothing);

      // The welcome types out before the onboarding card appears.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.textContaining('嗨，我是有余'), findsOneWidget);
      expect(find.text(_welcome), findsNothing, reason: 'still typing');
      expect(find.text('先定下你的经营底盘'), findsNothing);

      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.text(_welcome), findsOneWidget);
      expect(find.text('先定下你的经营底盘'), findsOneWidget);
      expect(find.text('正在接入你的经营数据…'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('new reply types out before its guardrail card appears', (
    tester,
  ) async {
    final store = SoloStore(
      restore: false,
      clock: () => DateTime(2026, 12, 30, 10),
    );
    await _pumpChat(tester, store);
    // Let the login entrance settle (loading + welcome typewriter + onboarding).
    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('先定下你的经营底盘'), findsOneWidget);

    final composer = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == '问问有余，或说说想接的活...',
    );
    await tester.enterText(composer, _quote);
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('发送'));
    await tester.pump();

    // User bubble is immediate; assistant text starts typing; card waits.
    expect(find.text(_quote), findsOneWidget);
    expect(find.text('护栏已拦截'), findsNothing);
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.textContaining('先别接'), findsOneWidget);
    expect(find.text('护栏已拦截'), findsNothing);
    expect(store.chat.last.kind, 'guardrail');

    // After typing + pacing delay, the card is revealed one beat later.
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('护栏已拦截'), findsOneWidget);

    // Card actions also let the agent speak first: asking for the rebuttal
    // script starts a transcript bubble, while the card keeps its old snapshot
    // (no script panel yet) until that bubble has finished revealing.
    await tester.ensureVisible(find.text('生成委婉拒单话术'));
    await tester.pump();
    await tester.tap(find.text('生成委婉拒单话术'));
    await tester.pump();
    expect(store.chat.last.kind, 'assistant');
    expect(store.chat.last.text, contains('拒单话术我帮你拟好了'));
    final guardrail = store.chat.lastWhere((m) => m.kind == 'guardrail');
    expect(
      guardrail.data['scriptShown'],
      isTrue,
      reason: 'store updates immediately',
    );
    expect(
      find.text('生成委婉拒单话术'),
      findsOneWidget,
      reason: 'card is held at its pre-bubble snapshot',
    );
    expect(find.textContaining('可直接复制的委婉拒单'), findsNothing);

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('拒单话术我帮你拟好了'), findsOneWidget);
    expect(find.text('生成委婉拒单话术'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2200));
    expect(find.text('生成委婉拒单话术'), findsNothing);
    expect(find.textContaining('可直接复制的委婉拒单'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
