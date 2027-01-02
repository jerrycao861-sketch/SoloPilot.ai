import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/data/solo_store.dart';
import 'package:zhuanqiandazi/ui/core/solo_pilot_mascot.dart';
import 'package:zhuanqiandazi/ui/features/solo/solo_chat.dart';
import 'package:zhuanqiandazi/ui/features/solo/solo_onboarding.dart';
import 'package:zhuanqiandazi/ui/features/solo/solo_ui.dart';

SoloStore _store() =>
    SoloStore(restore: false, clock: () => DateTime(2026, 12, 30, 10));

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

Future<void> _settleEntrance(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 2400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets(
    'chat stream, navigator avatar and composer follow the polish spec',
    (tester) async {
      await _pumpChat(tester, _store());
      await _settleEntrance(tester);

      // Stream gutter is 18 on both sides, so welcome text and the onboarding
      // card share exactly the same left edge.
      final list = tester.widget<ListView>(find.byType(ListView).first);
      expect(list.padding, const EdgeInsets.fromLTRB(18, 20, 18, 22));
      expect(tester.getTopLeft(find.textContaining('嗨，我是有余')).dx, 18);
      expect(tester.getTopLeft(find.byType(OnboardingCard)).dx, 18);

      // 52×52 light-warm avatar disc with hairline border and soft warm shadow.
      final avatarDisc = find
          .ancestor(
            of: find.byType(SoloPilotMascot).first,
            matching: find.byType(Container),
          )
          .first;
      final disc = tester.widget<Container>(avatarDisc);
      final discDecoration = disc.decoration! as BoxDecoration;
      expect(disc.constraints?.maxWidth, 52);
      expect(disc.constraints?.maxHeight, 52);
      expect(discDecoration.color, const Color(0xFFFFFDF8));
      expect(discDecoration.shape, BoxShape.circle);
      final discBorder = discDecoration.border! as Border;
      expect(discBorder.top.color, const Color.fromRGBO(24, 26, 31, 0.05));
      expect(discBorder.top.width, 0.5);
      expect(discDecoration.boxShadow, hasLength(1));
      expect(
        discDecoration.boxShadow!.single.color,
        const Color.fromRGBO(32, 28, 22, 0.08),
      );
      expect(discDecoration.boxShadow!.single.blurRadius, 18);
      expect(discDecoration.boxShadow!.single.offset, const Offset(0, 5));

      // Floating composer capsule: subtle 0.5px border + soft warm lift.
      final capsule = find.byWidgetPredicate((w) {
        if (w is! Container || w.decoration is! BoxDecoration) return false;
        final d = w.decoration! as BoxDecoration;
        final b = d.border;
        return b is Border &&
            b.top.color == const Color.fromRGBO(24, 26, 31, 0.06) &&
            b.top.width == 0.5 &&
            d.boxShadow?.any(
                  (s) =>
                      s.color == const Color.fromRGBO(32, 28, 22, 0.075) &&
                      s.blurRadius == 22 &&
                      s.offset == const Offset(0, 6),
                ) ==
                true;
      });
      expect(capsule, findsOneWidget);
      final composerOuter = tester
          .widgetList<Container>(
            find.ancestor(of: capsule, matching: find.byType(Container)),
          )
          .where((c) => c.padding == const EdgeInsets.fromLTRB(18, 6, 18, 10));
      expect(
        composerOuter,
        isNotEmpty,
        reason: 'composer keeps 10px above TabBar',
      );

      // Onboarding Card inner padding is 18 all around.
      final cardPadding = tester
          .widgetList<Container>(
            find.ancestor(
              of: find.text('先说说，你擅长干什么？'),
              matching: find.byType(Container),
            ),
          )
          .map((c) => c.padding)
          .toList();
      expect(cardPadding, contains(const EdgeInsets.fromLTRB(18, 18, 18, 18)));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('onboarding pills and step copy lose the form-like ink borders', (
    tester,
  ) async {
    await _pumpChat(tester, _store());
    await _settleEntrance(tester);
    expect(find.text('先说说，你擅长干什么？'), findsOneWidget);
    expect(find.text('可多选，常见方向都在下面；没找到合适的，就自己说一个。'), findsNothing);
    expect(find.text('自己说一个'), findsNothing);
    expect(find.text('你擅长的不在上面？直接写下来。'), findsNothing);
    expect(find.textContaining('已选 '), findsNothing);

    final selected = find.text('电商详情页设计');
    final selectedBox = tester.widget<Container>(
      find.ancestor(of: selected, matching: find.byType(Container)).first,
    );
    final selectedDeco = selectedBox.decoration! as BoxDecoration;
    expect(
      selectedBox.padding,
      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    );
    expect(selectedDeco.borderRadius, BorderRadius.circular(999));
    final selectedBorder = selectedDeco.border! as Border;
    expect(selectedBorder.top.color, const Color(0xFFB8E5E1));
    expect(selectedBorder.top.width, 1);
    final selectedMaterial = tester.widget<Material>(
      find.ancestor(of: selected, matching: find.byType(Material)).first,
    );
    expect(selectedMaterial.color, const Color(0xFFE9F7F5));
    final selectedText = tester.widget<Text>(selected);
    expect(selectedText.style!.color, const Color(0xFF1D7A74));
    expect(selectedText.style!.fontWeight, FontWeight.w600);

    final wrap = tester.widget<Wrap>(
      find.ancestor(of: selected, matching: find.byType(Wrap)).first,
    );
    expect(wrap.spacing, 8);
    expect(wrap.runSpacing, 8);

    // Tapping one skill switches it to the quiet, borderless-ish state.
    await tester.tap(find.text('独立站 UI'));
    await tester.pump();
    final unselected = find.text('独立站 UI');
    final unselectedBox = tester.widget<Container>(
      find.ancestor(of: unselected, matching: find.byType(Container)).first,
    );
    final unselectedDeco = unselectedBox.decoration! as BoxDecoration;
    final unselectedBorder = unselectedDeco.border! as Border;
    expect(unselectedBorder.top.color, const Color(0xFFECE8E0));
    expect(unselectedBorder.top.width, 0.5);
    final unselectedMaterial = tester.widget<Material>(
      find.ancestor(of: unselected, matching: find.byType(Material)).first,
    );
    expect(unselectedMaterial.color, const Color(0xFFF6F5F2));
    expect(
      tester.widget<Text>(unselected).style!.color,
      const Color(0xFF5A5650),
    );

    // Custom skill input is one inline warm capsule with the add button inside.
    final skillField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == '补充其他擅长方向，如：小红书封面设计',
    );
    expect(skillField, findsOneWidget);
    final inputShells = tester
        .widgetList<Container>(
          find.ancestor(of: skillField, matching: find.byType(Container)),
        )
        .toList();
    expect(
      inputShells.any(
        (c) =>
            c.decoration is BoxDecoration &&
            (c.decoration! as BoxDecoration).color == const Color(0xFFF7F6F3) &&
            (c.decoration! as BoxDecoration).borderRadius ==
                BorderRadius.circular(12),
      ),
      isTrue,
    );
    expect(find.text('添加'), findsOneWidget);

    // Step 2 keeps only its question, live summary and grid.
    await tester.tap(find.text('下一步'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.text('你可接活的时间段有哪些？'), findsOneWidget);
    expect(find.textContaining('在下面点选或长按拖选'), findsNothing);
    expect(find.textContaining('会实时同步到日程'), findsNothing);
    expect(find.textContaining('每个时段至少选 2 小时'), findsNothing);

    // Step 3 keeps its question, option groups and buttons only.
    await tester.tap(find.text('下一步'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.textContaining('什么价以下'), findsOneWidget);
    expect(find.textContaining('挑一个你的底线时薪'), findsNothing);
    expect(find.textContaining('哪些情况，你想让我直接帮你挡掉'), findsNothing);
    expect(find.textContaining('项技能 · 每周'), findsNothing);
    expect(find.text('拒接红线'), findsOneWidget);
    expect(find.text('完成建档'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('onboarding action buttons get a comfortable tap height', (
    tester,
  ) async {
    await _pumpChat(tester, _store());
    await _settleEntrance(tester);

    final next = find.widgetWithText(SoloButton, '下一步');
    expect(next, findsOneWidget);
    expect(
      tester.getSize(next).height,
      greaterThanOrEqualTo(44),
      reason: '下一步 must meet the 44px minimum tap target',
    );
    expect(tester.getSize(next).height, closeTo(96 * 390 / 750, 0.2));

    await tester.tap(find.text('下一步'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(
      tester.getSize(find.widgetWithText(SoloButton, '下一步')).height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester.getSize(find.widgetWithText(SoloButton, '上一步')).height,
      greaterThanOrEqualTo(44),
    );

    await tester.tap(find.text('下一步'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(
      tester.getSize(find.widgetWithText(SoloButton, '完成建档')).height,
      greaterThanOrEqualTo(44),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
