import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/ui/core/solo_pilot_mascot.dart';
import 'package:zhuanqiandazi/ui/features/session/views/splash_screen.dart';

void main() {
  testWidgets('welcome splash shows the greeting and enters on tap', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(
      MaterialApp(home: SplashScreen(onComplete: () => completed++)),
    );
    expect(find.text('SoloPilot'), findsOneWidget);
    expect(find.text('有余'), findsOneWidget);
    expect(find.text('时间归自己，收入更有余'), findsOneWidget);
    expect(find.text('PERSONAL EARNINGS AGENT'), findsNothing);
    expect(find.text('跨渠道机会'), findsOneWidget);
    expect(find.textContaining('领航经营副驾'), findsOneWidget);
    expect(find.text('开始赚钱'), findsOneWidget);
    expect(completed, 0);

    await tester.pumpAndSettle();
    await tester.tap(find.text('开始赚钱'));
    await tester.pump(const Duration(milliseconds: 260));
    expect(completed, 1);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('launch splash finishes automatically after its duration', (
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

  testWidgets('welcome splash proportions fit 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SplashScreen(onComplete: () {})));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.takeException(), isNull);
    final title = tester.getRect(find.text('SoloPilot'));
    final card = tester.getRect(find.textContaining('领航经营副驾'));
    final cta = tester.getRect(find.text('开始赚钱'));
    final footer = tester.getRect(find.text('独立第三方 · 只站在你的收益一边'));
    expect(title.bottom, lessThan(card.top));
    expect(card.bottom, lessThan(cta.top));
    expect(cta.bottom, lessThan(footer.top));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
