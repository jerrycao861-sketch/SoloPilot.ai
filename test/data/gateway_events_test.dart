import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zhuanqiandazi/data/services/gateway.dart';
import 'package:zhuanqiandazi/domain/models/conversation.dart';

/// 委托动态推送（接口契约/conversation-v1.md 6.1）：SSE 每帧一个 JSON，保活注释和坏帧跳过。
void main() {
  test('reads one JSON object per data frame', () async {
    late http.Request seen;
    final gateway = Gateway(
      Uri.parse('https://test.example'),
      streamClient: () => MockClient((request) async {
        seen = request;
        return http.Response.bytes(
          utf8.encode(
            'data: {"delegated":null}\n\n'
            ': keep-alive\n\n'
            'data: {broken\n\n'
            'data: {"delegated":{"id":2,"notice":"好消息！又帮你接下 3 单 🎉","auto":true}}\n\n',
          ),
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      }),
    );
    final frames = await gateway
        .events('/agent/threads/t1/delegated', token: 'tok')
        .map((f) => ConversationSnapshot.delegatedOf(f['delegated']))
        .toList();
    expect(seen.headers['authorization'], 'Bearer tok');
    expect(seen.headers['accept'], 'text/event-stream');
    expect(frames, [null, (id: 2, notice: '好消息！又帮你接下 3 单 🎉', auto: true)]);
  });

  test('a refused subscription is a GatewayFailure with its status', () async {
    final gateway = Gateway(
      Uri.parse('https://test.example'),
      streamClient: () => MockClient((_) async => http.Response('', 404)),
    );
    await expectLater(
      gateway.events('/agent/threads/t1/delegated', token: 'tok').toList(),
      throwsA(isA<GatewayFailure>().having((f) => f.status, 'status', 404)),
    );
  });
}
