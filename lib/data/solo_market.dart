import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// One Bocha-grounded market quote returned by `/api/market/quote`.
///
/// The Worker owns the Bocha key and calls the real `bocha_web_search` MCP
/// tool; this client only carries the opportunity summary over HTTPS and
/// receives the grounded benchmark + source URLs. It never sees a search key.
class SoloMarketReply {
  const SoloMarketReply({
    this.quote,
    this.error,
    this.message,
    this.upstreamStatus,
  });

  final Map<String, dynamic>? quote;
  final String? error;
  final String? message;
  final int? upstreamStatus;

  bool get ok => quote != null;

  factory SoloMarketReply.failure(
    String error, {
    String? message,
    int? upstreamStatus,
  }) => SoloMarketReply(
    error: error,
    message: message,
    upstreamStatus: upstreamStatus,
  );
}

class SoloMarketClient {
  SoloMarketClient(this._http, {Uri? endpoint})
    : endpoint = endpoint ?? _defaultEndpoint();

  final http.Client _http;
  final Uri endpoint;

  static const _configured = String.fromEnvironment('MARKET_PROXY_URL');
  static const _llmConfigured = String.fromEnvironment('LLM_PROXY_URL');

  static Uri _defaultEndpoint() {
    final explicit = _configured.trim();
    if (explicit.isNotEmpty) {
      final parsed = Uri.tryParse(explicit);
      if (parsed != null && parsed.hasScheme) return parsed;
    }
    final llm = _llmConfigured.trim();
    if (llm.isNotEmpty) {
      final parsed = Uri.tryParse(llm);
      if (parsed != null && parsed.hasScheme) {
        return parsed.replace(path: '/api/market/quote', query: '');
      }
    }
    return Uri.base.resolve('api/market/quote');
  }

  /// Ask the Worker for a real-time market benchmark for an opportunity.
  Future<SoloMarketReply> quote(Map<String, dynamic> request) async {
    try {
      final response = await _http
          .post(
            endpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(request),
          )
          .timeout(const Duration(seconds: 65));
      Map<String, dynamic>? body;
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map) body = Map<String, dynamic>.from(decoded);
      } catch (_) {
        body = null;
      }
      if (body != null && body['ok'] == true && body['quote'] is Map) {
        return SoloMarketReply(
          quote: Map<String, dynamic>.from(body['quote'] as Map),
        );
      }
      if (body != null && body['ok'] == false) {
        return SoloMarketReply.failure(
          '${body['error'] ?? 'market_unavailable'}',
          message: body['message'] is String
              ? body['message'] as String
              : '实时行情暂时不可用，请稍后重试',
          upstreamStatus: body['upstreamStatus'] is num
              ? (body['upstreamStatus'] as num).toInt()
              : response.statusCode,
        );
      }
      return SoloMarketReply.failure(
        'market_unavailable',
        message: '实时行情暂时不可用，请稍后重试',
        upstreamStatus: response.statusCode,
      );
    } on TimeoutException {
      return SoloMarketReply.failure(
        'market_timeout',
        message: '博查实时搜索超时，请稍后重试',
      );
    } catch (_) {
      return SoloMarketReply.failure(
        'market_network',
        message: '实时行情暂时连不上，请稍后重试',
      );
    }
  }
}
