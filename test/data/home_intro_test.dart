import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zhuanqiandazi/data/demo/demo_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'first entry streams thinking, typewriter, then the scene menu',
    () async {
      final backend = DemoBackend();
      final client = backend.client();

      Future<http.Response> enter(String runId) => client.post(
        Uri.parse('http://demo.test/agent/runs'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'runId': runId,
          'forwardedProps': {'trigger': 'enter'},
        }),
      );

      final first = await enter('first');
      expect(first.statusCode, 200);
      expect(first.body, contains('"label":"思考中"'));
      expect(first.body, contains('"TEXT_MESSAGE_CONTENT"'));
      expect(first.body, contains('"STATE_SNAPSHOT"'));
      expect(first.body, contains('"demo-menu"'));
      final body = first.body;
      expect(
        body.indexOf('"TEXT_MESSAGE_CONTENT"') <
            body.indexOf('"STATE_SNAPSHOT"'),
        isTrue,
        reason: 'welcome text is typed before the final snapshot and menu card',
      );

      final second = await enter('second');
      expect(second.body, isNot(contains('"TEXT_MESSAGE_CONTENT"')));
      expect(second.body, contains('"demo-menu"'));
    },
  );
}
