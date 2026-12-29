import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zhuanqiandazi/data/demo/demo_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'first entry streams the new-user intake flow instead of a scene menu',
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
      expect(first.body, contains('"label":"处理中"'));
      expect(first.body, contains('"TEXT_MESSAGE_CONTENT"'));
      expect(first.body, contains('"STATE_SNAPSHOT"'));
      expect(first.body, contains('"IntakeJobs"'));
      expect(first.body, contains('"Onboarding"'));
      expect(first.body, isNot(contains('"demo-menu"')));
      expect(first.body, isNot(contains('"ScenePicker"')));
      expect(first.body, isNot(contains('"演示场景"')));
      final body = first.body;
      expect(
        body.indexOf('"TEXT_MESSAGE_CONTENT"') <
            body.indexOf('"STATE_SNAPSHOT"'),
        isTrue,
        reason:
            'new-user greeting is typed before the final snapshot and cards',
      );

      final second = await enter('second');
      expect(second.body, isNot(contains('"TEXT_MESSAGE_CONTENT"')));
      expect(second.body, contains('"IntakeJobs"'));
      expect(second.body, isNot(contains('"demo-menu"')));
    },
  );
}
