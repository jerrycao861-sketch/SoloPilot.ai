import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zhuanqiandazi/data/demo/demo_backend.dart';
import 'package:zhuanqiandazi/data/demo/llm_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'free-form text uses the LLM while fixed questions stay scripted',
    () async {
      var llmCalls = 0;
      final llm = MockClient((request) async {
        llmCalls++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final messages = body['messages'] as List<dynamic>;
        expect((messages.last as Map<String, dynamic>)['content'], '你能帮我做什么？');
        return http.Response(
          jsonEncode({'reply': '我是 SoloPilot--有余 的 AI个人赚钱助手，可以帮你解释演示流程。'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final backend = DemoBackend(
        llm: LlmClient(
          llm,
          endpoint: Uri.parse('http://llm.test/api/llm/chat'),
        ),
      );
      final client = backend.client();

      Future<http.Response> run(String text, String runId) => client.post(
        Uri.parse('http://demo.test/agent/runs'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'runId': runId,
          'forwardedProps': {'trigger': 'text'},
          'messages': [
            {'role': 'user', 'content': text},
          ],
        }),
      );

      final free = await run('你能帮我做什么？', 'free-text');
      expect(free.statusCode, 200);
      expect(free.body, contains('我是 SoloPilot--有余 的 AI个人赚钱助手'));
      expect(llmCalls, 1);

      final fixed = await run('我明天有什么单', 'fixed-qa');
      expect(fixed.statusCode, 200);
      expect(fixed.body, isNot(contains('我是 SoloPilot--有余 的 AI个人赚钱助手')));
      expect(llmCalls, 1, reason: 'fixed questions must not call the LLM');
    },
  );
}
