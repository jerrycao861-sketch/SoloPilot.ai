import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zhuanqiandazi/data/demo/demo_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'default demo account walks the new-user delegation full flow',
    () async {
      final backend = DemoBackend();
      final client = backend.client();
      var run = 0;
      var lastBody = '';

      Future<http.Response> send(
        Map<String, dynamic> forwarded, {
        String? text,
      }) => client.post(
        Uri.parse('http://demo.test/agent/runs'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'runId': 'new-flow-${run++}',
          'forwardedProps': forwarded,
          if (text != null)
            'messages': [
              {'role': 'user', 'content': text},
            ],
        }),
      );

      Future<void> playTurn(Map<String, dynamic> turn) async {
        final response = await send(
          Map<String, dynamic>.from(turn['forwardedProps'] as Map),
          text: turn['text'] as String?,
        );
        expect(response.statusCode, 200);
        lastBody = response.body;
        expect(
          lastBody,
          isNot(contains('"local-a-')),
          reason: 'a recorded step must match the combined full-flow turn',
        );
      }

      final newScene = jsonDecode(
        await rootBundle.loadString('assets/demo/scenes/new.json'),
      ) as Map<String, dynamic>;
      final thinkingScene = jsonDecode(
        await rootBundle.loadString('assets/demo/scenes/newThinking.json'),
      ) as Map<String, dynamic>;
      final newTurns = (newScene['turns'] as List).cast<Map<String, dynamic>>();
      final thinkTurns = (thinkingScene['turns'] as List)
          .cast<Map<String, dynamic>>();

      final first = await send({'trigger': 'enter'});
      expect(first.statusCode, 200);
      lastBody = first.body;
      expect(lastBody, contains('"IntakeJobs"'));
      expect(lastBody, contains('"Onboarding"'));
      expect(lastBody, isNot(contains('"demo-menu"')));
      expect(lastBody, isNot(contains('"ScenePicker"')));
      expect(lastBody, isNot(contains('"演示场景"')));

      // new 的 9 个回合：找活三问 → 挑活条件核对 → 锁定任务/履约承诺。
      for (var i = 1; i < newTurns.length; i++) {
        await playTurn(newTurns[i]);
      }
      expect(lastBody, contains('"TaskBundle"'));
      expect(lastBody, contains('"promiseConfirm"'));

      // newThinking 的第 1~3 回合：确认履约 → 出发 → 到场/提交第一张凭证。
      for (var i = 1; i < thinkTurns.length - 1; i++) {
        await playTurn(thinkTurns[i]);
      }
      expect(lastBody, contains('"FulfillStep"'));

      // 最后一回合（提交完单凭证）直接接到 newPaid 的到账终态。
      await playTurn(thinkTurns.last);
      expect(lastBody, contains('"PaidReceipt"'));
      expect(lastBody, contains('"CreditGain"'));
      expect(lastBody, contains('到账'));
      expect(lastBody, isNot(contains('"ScenePicker"')));
      expect(lastBody, isNot(contains('"demo-menu"')));
    },
  );
}
