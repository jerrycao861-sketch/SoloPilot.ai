import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/ui/core/solo_pilot_mascot.dart';

void main() {
  testWidgets('all six moods and three variants paint', (tester) async {
    for (final mood in MascotMood.values) {
      for (final variant in MascotVariant.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SoloPilotMascot(
                key: ValueKey('${variant.name}-${mood.name}'),
                variant: variant,
                mood: mood,
                size: 64,
                interactive: false,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(SoloPilotMascot), findsOneWidget);
      }
    }
  });

  testWidgets('lockup copy and theme colours match the brand sheet', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SoloPilotMascot(
            variant: MascotVariant.lockup,
            theme: MascotTheme.light,
            interactive: false,
            size: 60,
          ),
        ),
      ),
    );

    expect(find.text('SoloPilot'), findsOneWidget);
    expect(find.text('·'), findsOneWidget);
    expect(find.text('有余'), findsOneWidget);
    expect(find.text('你的独立个人经营 Agent'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('SoloPilot')).style!.color,
      const Color(0xff181b20),
    );
    expect(
      tester.widget<Text>(find.text('有余')).style!.color,
      const Color(0xffd45743),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: ColoredBox(
          color: Color(0xff111827),
          child: Center(
            child: SoloPilotMascot(
              variant: MascotVariant.lockup,
              theme: MascotTheme.dark,
              interactive: false,
              size: 60,
            ),
          ),
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.text('SoloPilot')).style!.color,
      const Color(0xfff9fafb),
    );
  });

  testWidgets('tapping the mascot fires onTap and its squash-and-stretch pop', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SoloPilotMascot(
            size: 100,
            interactive: true,
            onTap: () => taps++,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(SoloPilotMascot));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(taps, 1);
    expect(
      tester
          .widgetList<Transform>(
            find.descendant(
              of: find.byType(SoloPilotMascot),
              matching: find.byType(Transform),
            ),
          )
          .any((t) => t.transform.getMaxScaleOnAxis() > 1.001),
      isTrue,
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('switching moods resets motion without leaving timers behind', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: SoloPilotMascot(size: 90, mood: MascotMood.idle)),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SoloPilotMascot(size: 90, mood: MascotMood.thinking),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(SoloPilotMascot), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
