import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/ui/core/solo_pilot_mascot.dart';
import 'package:zhuanqiandazi/ui/features/session/views/splash_screen.dart';

void main() {
  testWidgets('welcome splash uses the clean four-element brand layout', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(
      MaterialApp(home: SplashScreen(onComplete: () => completed++)),
    );
    expect(find.text('SoloPilot'), findsOneWidget);
    expect(find.text('有余'), findsOneWidget);
    expect(find.text('时间归自己，收入更有余'), findsOneWidget);
    expect(find.byType(SoloPilotMascot), findsOneWidget);
    expect(find.text('开始赚钱'), findsOneWidget);

    // 方案 A：砍掉顶部英文标、三个卖点胶囊、气泡白框和底部说明文字。
    expect(find.text('PERSONAL EARNINGS AGENT'), findsNothing);
    expect(find.text('跨渠道机会'), findsNothing);
    expect(find.text('有效时薪最优'), findsNothing);
    expect(find.text('确认才改动日程'), findsNothing);
    expect(find.textContaining('个人经营助手'), findsNothing);
    expect(find.text('让你的自由时间，更值钱'), findsNothing);
    expect(completed, 0);

    await tester.pumpAndSettle();
    await tester.tap(find.text('开始赚钱'));
    await tester.pump(const Duration(milliseconds: 260));
    expect(completed, 1);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('launch splash shows the brand and finishes automatically', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          mode: SplashMode.launch,
          durationMs: 1200,
          onComplete: () => completed++,
        ),
      ),
    );
    expect(find.text('SoloPilot'), findsOneWidget);
    expect(find.text('时间归自己，收入更有余'), findsOneWidget);
    expect(find.text('开始赚钱'), findsNothing);
    expect(find.text('跨渠道机会'), findsNothing);
    expect(completed, 0);

    await tester.pump(const Duration(milliseconds: 900));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 350));
    expect(completed, 1);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('splash works in dark theme and on a compact viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          theme: MascotTheme.dark,
          mode: SplashMode.launch,
          durationMs: 900,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('SoloPilot'), findsOneWidget);
    expect(find.text('PERSONAL EARNINGS AGENT'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('welcome splash has generous whitespace at 390x844', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SplashScreen(onComplete: () {})));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.takeException(), isNull);

    final mascot = tester.getRect(find.byType(SoloPilotMascot));
    final brand = tester.getRect(find.text('SoloPilot'));
    final slogan = tester.getRect(find.text('时间归自己，收入更有余'));
    final cta = tester.getRect(find.text('开始赚钱'));
    expect(mascot.bottom, lessThanOrEqualTo(brand.top));
    expect(brand.bottom, lessThan(slogan.top));
    expect(slogan.bottom, lessThan(cta.top));
    expect(cta.bottom, lessThan(844));
    expect(mascot.top, greaterThan(844 * .15));
    expect(cta.top, greaterThan(844 * .72));

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
