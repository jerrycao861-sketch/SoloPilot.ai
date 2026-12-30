import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Structured result from the free-form DeepSeek proxy.
///
/// The model is asked to return JSON: `{"reply": "...", "card": {...}?}`.
/// `card` is optional and only used for the three controlled P0 card kinds.
class SoloLlmReply {
  const SoloLlmReply(
    this.reply, {
    this.card,
    this.memoryAdd,
    this.sources = const [],
    this.search,
  });

  final String reply;
  final Map<String, dynamic>? card;
  final Map<String, dynamic>? memoryAdd;

  /// Only the sources cited by the reply (`[1]`, `[2]` …), already filtered by
  /// the Worker. Each item: {index, title, url, site?}.
  final List<Map<String, dynamic>> sources;
  final Map<String, dynamic>? search;
}

List<Map<String, dynamic>> _parseSources(Object? raw) {
  if (raw is! List) return const [];
  final out = <Map<String, dynamic>>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final m = Map<String, dynamic>.from(item);
    final url = '${m['url'] ?? ''}';
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      continue;
    }
    final index = m['index'] is num ? (m['index'] as num).toInt() : 0;
    if (index <= 0) continue;
    out.add({
      'index': index,
      'title': '${m['title'] ?? ''}',
      'url': url,
      'site': '${m['site'] ?? ''}',
    });
  }
  out.sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
  return out;
}

Map<String, dynamic>? _parseMemoryAdd(Object? raw) {
  if (raw is! Map) return null;
  final category = '${raw['category'] ?? ''}';
  if (category != 'skill' && category != 'habit' && category != 'avoid') {
    return null;
  }
  var content = '${raw['content'] ?? ''}'
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (content.isEmpty) return null;
  final runes = content.runes.toList();
  if (runes.length > 28) content = String.fromCharCodes(runes.take(28));
  return {'category': category, 'content': content};
}

/// Free-form replies go through the small proxy in `server/`. It owns the
/// DeepSeek key and injects the system prompt; the H5 sends the current store
/// snapshot as `context` so answers quote real ledger/schedule data.
class SoloLlmClient {
  SoloLlmClient(this._http, {Uri? endpoint})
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

  Future<SoloLlmReply?> reply(
    List<Map<String, String>> history, {
    Map<String, dynamic>? context,
  }) async {
    if (history.isEmpty) return null;
    try {
      final response = await _http
          .post(
            endpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'messages': history, 'context': ?context}),
          )
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map) return null;
      final rawReply = body['reply'];
      if (rawReply is! String || rawReply.trim().isEmpty) return null;
      final text = rawReply.trim();
      var card = body['card'] is Map
          ? Map<String, dynamic>.from(body['card'] as Map)
          : null;
      var memoryAdd = _parseMemoryAdd(body['memoryAdd']);
      var sources = _parseSources(body['sources']);
      final search = body['search'] is Map
          ? Map<String, dynamic>.from(body['search'] as Map)
          : null;
      // Tolerate a model that returns one JSON object in the reply field.
      if (text.startsWith('{') && text.endsWith('}')) {
        try {
          final inner = jsonDecode(text);
          if (inner is Map &&
              inner['reply'] is String &&
              (inner['reply'] as String).trim().isNotEmpty) {
            card = inner['card'] is Map
                ? Map<String, dynamic>.from(inner['card'] as Map)
                : card;
            memoryAdd = _parseMemoryAdd(inner['memoryAdd']) ?? memoryAdd;
            sources = _parseSources(inner['sources']).isNotEmpty
                ? _parseSources(inner['sources'])
                : sources;
            return SoloLlmReply(
              (inner['reply'] as String).trim(),
              card: card,
              memoryAdd: memoryAdd,
              sources: sources,
              search: search,
            );
          }
        } catch (_) {
          // Plain text that happens to start with a brace is still a reply.
        }
      }
      return SoloLlmReply(
        text,
        card: card,
        memoryAdd: memoryAdd,
        sources: sources,
        search: search,
      );
    } catch (_) {
      return null;
    }
  }
}
