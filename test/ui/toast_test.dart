import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/ui/core/page_kit.dart';

void main() {
  testWidgets('提示浮层用应用字体', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'AppFont'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => toast(context, '好了'),
            child: const Text('点'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('点'));
    await tester.pump();
    expect(tester.widget<Text>(find.text('好了')).style?.fontFamily, 'AppFont');
    await tester.pump(const Duration(seconds: 2));
  });
}
