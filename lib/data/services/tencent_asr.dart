import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class AsrFailure implements Exception {
  const AsrFailure(this.message);
  final String message;
}

class TencentAsr {
  TencentAsr(this.base, this.sessionToken, {http.Client? client})
    : _http = client ?? http.Client();

  final Uri Function() base;
  final String Function() sessionToken;
  final http.Client _http;

  Future<String> sentenceRecognition({
    required Uint8List audio,
    required String format,
  }) async {
    if (format != 'wav') throw const AsrFailure('请使用 WAV 录音');
    final token = sessionToken();
    if (token.isEmpty) throw const AsrFailure('请先登录');
    try {
      final response = await _http
          .post(
            base().resolve('/api/auth/voice/recognize'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'audio/wav',
            },
            body: audio,
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) throw const AsrFailure('请重新登录');
      if (response.statusCode == 429) throw const AsrFailure('语音请求过于频繁，请稍后再试');
      if (response.statusCode == 413) throw const AsrFailure('录音过长');
      if (response.statusCode == 422) throw const AsrFailure('抱歉，未听清');
      if (response.statusCode != 200) throw const AsrFailure('语音识别暂不可用，请稍后再试');
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map && decoded['text'] is String) {
        final text = (decoded['text'] as String).trim();
        if (text.isNotEmpty) return text;
      }
      throw const AsrFailure('抱歉，未听清');
    } on AsrFailure {
      rethrow;
    } catch (_) {
      throw const AsrFailure('语音识别暂不可用，请稍后再试');
    }
  }

  void close() => _http.close();
}
