import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// 调用服务端代理，让自由输入走 DeepSeek。
///
/// 密钥只存在服务端代理里，不会进入 H5 或本仓库。代理负责加系统提示词、
/// 限制请求大小和转发 DeepSeek；没有配置代理时返回 null，由调用方兜底。
class LlmClient {
  LlmClient(this._http, {Uri? endpoint})
    : endpoint = endpoint ?? _defaultEndpoint();

  final http.Client _http;
  final Uri endpoint;

  static const _configured = String.fromEnvironment('LLM_PROXY_URL');

  static Uri _defaultEndpoint() {
    final raw = _configured.trim();
    if (raw.isEmpty) return Uri.base.resolve('api/llm/chat');
    final parsed = Uri.parse(raw);
    return parsed.hasScheme ? parsed : Uri.base.resolveUri(parsed);
  }

  Future<String?> reply(List<Map<String, String>> history) async {
    if (history.isEmpty) return null;
    try {
      final response = await _http
          .post(
            endpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'messages': history}),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, dynamic>) return null;
      final reply = body['reply'];
      if (reply is! String) return null;
      final text = reply.trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }
}
