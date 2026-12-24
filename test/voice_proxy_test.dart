import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:zhuanqiandazi/data/services/tencent_asr.dart';

void main() {
  test('voice sends WAV to the PA gateway with the current session', () async {
    var token = 'old-session';
    final audio = Uint8List.fromList([1, 2, 3]);
    final service = TencentAsr(
      () => Uri.parse('https://gateway.example'),
      () => token,
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          'https://gateway.example/api/auth/voice/recognize',
        );
        expect(request.headers['authorization'], 'Bearer current-session');
        expect(request.headers['content-type'], 'audio/wav');
        expect(request.bodyBytes, audio);
        return http.Response('{"text":" hello "}', 200);
      }),
    );
    addTearDown(service.close);
    token = 'current-session';
    expect(
      await service.sentenceRecognition(audio: audio, format: 'wav'),
      'hello',
    );
  });
}
