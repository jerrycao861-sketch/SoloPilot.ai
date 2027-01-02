import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/ui/core/pa_bottom_nav.dart';

void main() {
  testWidgets('bottom tabs keep clear of rounded screen corners', (
    tester,
  ) async {
    // This is the PC site's rounded phone frame (desktop browser only).
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: PaBottomNav(index: 0, onTap: (_) {}),
        ),
      ),
    );
    await tester.pump();

    final label = tester.getRect(find.text('我的'));
    expect(label.bottom, lessThanOrEqualTo(844 - 20));

    final icon = tester.getRect(
      find.byKey(const ValueKey('bottom-nav-icon-0')),
    );
    final activeLabel = tester.getRect(find.text('有余'));
    expect(icon.height, closeTo(23.92, .05));
    expect(activeLabel.top - icon.bottom, closeTo(3.64, .05));
  });
}
