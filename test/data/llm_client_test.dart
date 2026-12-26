import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zhuanqiandazi/data/demo/llm_client.dart';

void main() {
  test(
    'sends the free-form history to the proxy and returns its reply',
    () async {
      late Map<String, dynamic> sent;
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'http://example.test/api/llm/chat');
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'reply': '你好，我是 SoloPilot--有余 的 AI个人赚钱助手。'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final llm = LlmClient(
        client,
        endpoint: Uri.parse('http://example.test/api/llm/chat'),
      );
      final reply = await llm.reply([
        {'role': 'user', 'content': '你好'},
      ]);
      expect(reply, '你好，我是 SoloPilot--有余 的 AI个人赚钱助手。');
      expect(sent['messages'], [
        {'role': 'user', 'content': '你好'},
      ]);
    },
  );

  test('returns null when the proxy is unavailable', () async {
    final client = MockClient((_) async => http.Response('no', 503));
    final llm = LlmClient(
      client,
      endpoint: Uri.parse('http://example.test/api/llm/chat'),
    );
    expect(
      await llm.reply([
        {'role': 'user', 'content': '你好'},
      ]),
      isNull,
    );
  });
}
