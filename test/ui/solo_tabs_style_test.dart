import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/data/solo_store.dart';
import 'package:zhuanqiandazi/data/solo_store_storage.dart';
import 'package:zhuanqiandazi/ui/core/pa_bottom_nav.dart';
import 'package:zhuanqiandazi/ui/features/solo/solo_home.dart';
import 'package:zhuanqiandazi/ui/features/solo/solo_pages.dart';
import 'package:zhuanqiandazi/ui/features/solo/solo_ui.dart';

SoloStore _store() =>
    SoloStore(restore: false, clock: () => DateTime(2026, 12, 30, 9, 30));

Future<void> _pumpPage(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
  await tester.pump();
}

void main() {
  test('tool-tab elevation tokens use the warm-brown shadow system', () {
    expect(SoloColor.tabCanvas, const Color(0xFFF7F6F3));

    final hero = soloHeroCard();
    final gradient = hero.gradient! as LinearGradient;
    expect(gradient.begin, Alignment.topCenter);
    expect(gradient.end, Alignment.bottomCenter);
    expect(gradient.colors, const [Color(0xFFFFFDFA), Color(0xFFFFFFFF)]);
    expect(gradient.stops, const [0.0, 0.36]);
    expect(hero.borderRadius, BorderRadius.circular(22));
    final heroBorder = hero.border! as Border;
    expect(heroBorder.top.color, const Color.fromRGBO(24, 26, 31, 0.045));
    expect(heroBorder.top.width, 0.5);
    expect(hero.boxShadow, hasLength(2));
    expect(hero.boxShadow![0].color, const Color.fromRGBO(32, 28, 22, 0.065));
    expect(hero.boxShadow![0].blurRadius, 26);
    expect(hero.boxShadow![0].offset, const Offset(0, 8));
    expect(hero.boxShadow![1].color, const Color.fromRGBO(32, 28, 22, 0.03));
    expect(hero.boxShadow![1].blurRadius, 4);
    expect(hero.boxShadow![1].offset, const Offset(0, 1.5));

    final group = soloInsetGroupCard();
    expect(group.color, Colors.white);
    expect(group.borderRadius, BorderRadius.circular(20));
    final groupBorder = group.border! as Border;
    expect(groupBorder.top.color, const Color.fromRGBO(24, 26, 31, 0.04));
    expect(groupBorder.top.width, 0.5);
    expect(group.boxShadow, hasLength(2));
    expect(group.boxShadow![0].color, const Color.fromRGBO(32, 28, 22, 0.045));
    expect(group.boxShadow![0].blurRadius, 14);
    expect(group.boxShadow![0].offset, const Offset(0, 3));
    expect(group.boxShadow![1].color, const Color.fromRGBO(32, 28, 22, 0.02));
    expect(group.boxShadow![1].blurRadius, 2);
    expect(group.boxShadow![1].offset, const Offset(0, 1));

    final divider = soloInsetDivider();
    expect(divider.height, 1);
    expect(divider.thickness, 0.5);
    expect(divider.indent, 62);
    expect(divider.endIndent, 16);
    expect(divider.color, const Color(0xFFF4F1EC));
  });

  testWidgets('tool tabs sit on the warm canvas while chat stays white', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    clearSoloStore();
    soloStore.reset();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: SoloHomeShell(onLogout: () async {})),
    );
    await tester.pump();
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      Colors.white,
    );
    // The TabBar sits on the true bottom edge: no desktop-era 36rpx minimum
    // padding is added under its labels.
    expect(tester.getSize(find.byType(PaBottomNav)).height, lessThan(70));

    await tester.tap(find.text('钱包'));
    await tester.pump();
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      SoloColor.tabCanvas,
    );

    await tester.tap(find.text('我的'));
    await tester.pump();
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      SoloColor.tabCanvas,
    );

    await tester.tap(find.text('有余'));
    await tester.pump();
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      Colors.white,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'bottom nav keeps a pure-white backdrop through the bottom safe area',
    (tester) async {
      clearSoloStore();
      soloStore.reset();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: SoloHomeShell(onLogout: () async {})),
      );
      await tester.pump();

      final nav = find.byType(PaBottomNav);
      expect(nav, findsOneWidget);
      expect(tester.getSize(nav).height, greaterThan(85));
      final safe = find
          .descendant(of: nav, matching: find.byType(SafeArea))
          .first;
      // The white Container is outside SafeArea, so it covers the 34px bottom
      // inset instead of leaving the warm canvas to show through.
      final outer = tester.widgetList<Container>(
        find.ancestor(of: safe, matching: find.byType(Container)),
      );
      expect(outer.any((c) => c.color == const Color(0xFFFFFFFF)), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('task filters merge their rows into one inset grouped card', (
    tester,
  ) async {
    await _pumpPage(tester, SoloTasksPage(store: _store(), onOpenTask: (_) {}));
    for (final title in [
      '独立站 UI 组件走查',
      '电商详情页模板整理',
      '小红书账号视觉模板',
      '品牌 Logo 升级项目',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    // Four active rows → one white group with three inset hairline dividers.
    expect(find.byType(Divider), findsNWidgets(3));

    await tester.tap(find.text('已完成 3'));
    await tester.pump();
    expect(find.byType(Divider), findsNWidgets(2));
  });

  testWidgets('wallet drops redundant bill entries and groups its ledger', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      SoloWalletPage(store: _store(), onOpenTask: (_) {}, onOpenBills: () {}),
    );
    expect(find.text('可提现'), findsOneWidget);
    expect(find.text('查看全部 ›'), findsOneWidget);
    expect(find.textContaining('收支明细 4 笔'), findsNothing);
    expect(find.textContaining('查看全部收支明细'), findsNothing);
    expect(find.text('电商首页视觉改版'), findsOneWidget);
    expect(find.text('品牌 Logo 升级尾款'), findsOneWidget);
    expect(find.byType(Divider), findsNWidgets(3));
  });

  testWidgets('mine groups its three configuration entries in one card', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      SoloMinePage(
        store: _store(),
        onOpenDelegation: () {},
        onAdjust: () {},
        onOpenAbout: () {},
        onLogout: () {},
      ),
    );
    for (final title in ['我的接活偏好', '调整可接活时间', '关于这个作品']) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.byType(Divider), findsNWidgets(2));
    expect(find.text('退出登录'), findsOneWidget);
  });

  testWidgets('schedule groups its upcoming task list', (tester) async {
    await _pumpPage(
      tester,
      SoloSchedulePage(
        store: _store(),
        onOpenTask: (_) {},
        onAdjust: () {},
        onDelegation: () {},
      ),
    );
    expect(find.text('独立站 UI 组件走查'), findsOneWidget);
    expect(find.text('电商详情页模板整理'), findsOneWidget);
    expect(find.byType(Divider), findsNWidgets(1));
  });
}
