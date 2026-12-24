import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/routing/panel_transitions.dart';
import 'package:zhuanqiandazi/routing/zhuanle_routes.dart';

/// 日程 / 任务 / 钱包 / 我的：从屏幕左边滑进来，返回时滑回左边，会话不动。
void main() {
  testWidgets('a panel slides in from the left and back out', (tester) async {
    final router = GoRouter(
      initialLocation: homePath,
      routes: zhuanleRoutes(
        services: AppServices(),
        home: (_) => const Material(child: Text('会话')),
        login: (_) => const SizedBox(),
        onLogout: () async {},
      ),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    final home = tester.getTopLeft(find.text('会话'));
    double left() => tester.getTopLeft(find.byType(Scaffold)).dx;

    router.push(Routes.assistantFunction('orders'), extra: PanelFrom.menu);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(left(), inExclusiveRange(-800, 0));
    expect(tester.getTopLeft(find.text('会话')), home);
    await tester.pump(const Duration(milliseconds: 310));
    expect(left(), 0);

    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(left(), inExclusiveRange(-800, 0));
    await tester.pump(const Duration(milliseconds: 190));
    await tester.pump();
    expect(find.byType(Scaffold), findsNothing);
  });

  testWidgets('a card grows into its page and the page shrinks back', (
    tester,
  ) async {
    Rect? card = const Rect.fromLTWH(16, 200, 300, 120);
    final services = AppServices()..cardRect = (id) => id == 's1' ? card : null;
    final router = GoRouter(
      initialLocation: homePath,
      routes: zhuanleRoutes(
        services: services,
        home: (_) => const Material(child: Text('会话')),
        login: (_) => const SizedBox(),
        onLogout: () async {},
      ),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    final page = find.byType(Scaffold);
    Rect window() => tester
        .widget<ClipRRect>(
          find.ancestor(of: page, matching: find.byType(ClipRRect)).first,
        )
        .clipper!
        .getClip(Size.zero)
        .outerRect;
    const full = Rect.fromLTWH(0, 0, 800, 600);

    router.push(
      Routes.assistantFunction('wallet'),
      extra: PanelFrom.card('s1'),
    );
    await tester.pump();
    await tester.pump();
    expect(window(), card);
    await tester.pump(const Duration(milliseconds: 60));
    expect(window().width, inExclusiveRange(300, 800));
    await tester.pump(const Duration(milliseconds: 330));
    expect(window(), full);

    // 返回时按卡片现在的位置缩回去。
    card = const Rect.fromLTWH(16, 320, 300, 120);
    router.pop();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 299));
    expect(window().top, closeTo(320, 5));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(page, findsNothing);
  });
}
