import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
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
    this.onboardingPatch,
  });

  final String reply;
  final Map<String, dynamic>? card;
  final Map<String, dynamic>? memoryAdd;
  final Map<String, dynamic>? onboardingPatch;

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

/// Validate the optional onboardingPatch returned only while onboarding is
/// incomplete. Unknown fields are ignored; empty patches collapse to null.
Map<String, dynamic>? _parseOnboardingPatch(Object? raw) {
  if (raw is! Map) return null;
  final out = <String, dynamic>{};
  final skills = raw['skills'];
  if (skills is List) {
    final list = <String>[];
    for (final item in skills) {
      final text = '$item'.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.isNotEmpty && !list.contains(text)) list.add(text);
      if (list.length >= 12) break;
    }
    if (list.isNotEmpty) out['skills'] = list;
  }
  final rate = raw['minHourlyRate'];
  if (rate is num && rate.isFinite && rate > 0 && rate <= 100000) {
    out['minHourlyRate'] = rate.toDouble();
  } else if (rate is String) {
    final parsed = double.tryParse(rate.replaceAll(RegExp(r'[^0-9.]'), ''));
    if (parsed != null && parsed > 0 && parsed <= 100000) {
      out['minHourlyRate'] = parsed;
    }
  }
  final rules = raw['rejectRules'];
  if (rules is List) {
    final list = <String>[];
    for (final item in rules) {
      final text = '$item'.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.isNotEmpty && !list.contains(text)) list.add(text);
      if (list.length >= 8) break;
    }
    if (list.isNotEmpty) out['rejectRules'] = list;
  }
  final timeText = raw['timeText'];
  if (timeText is String && timeText.trim().isNotEmpty) {
    out['timeText'] = timeText.trim();
  }
  final complete = raw['complete'] == true;
  if (out.isEmpty && !complete) return null;
  out['complete'] = complete;
  return out;
}

/// Recover a partially generated `"reply":"..."` when a proxy/model response
/// was cut off mid-JSON. Escaped newlines/quotes and `\uXXXX` are decoded;
/// an unfinished trailing escape is ignored.
String salvageReplyText(String raw) {
  final key = RegExp(r'"reply"\s*:\s*"').firstMatch(raw);
  if (key == null) return '';
  final out = StringBuffer();
  for (var i = key.end; i < raw.length; i++) {
    final ch = raw[i];
    if (ch == '\\') {
      if (i + 1 >= raw.length) break;
      final next = raw[i + 1];
      if (next == 'u') {
        final hex = i + 6 <= raw.length ? raw.substring(i + 2, i + 6) : '';
        if (RegExp(r'^[0-9a-fA-F]{4}$').hasMatch(hex)) {
          out.writeCharCode(int.parse(hex, radix: 16));
          i += 5;
        } else {
          break;
        }
      } else {
        const map = {
          '"': '"',
          '\\': '\\',
          '/': '/',
          'b': '\b',
          'f': '\f',
          'n': '\n',
          'r': '\r',
          't': '\t',
        };
        out.write(map[next] ?? next);
        i++;
      }
    } else if (ch == '"') {
      break;
    } else {
      out.write(ch);
    }
  }
  return out.toString().trim().replaceAllMapped(
    RegExp(r'［(\d{1,2})］'),
    (match) => '[${match.group(1)}]',
  );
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
      final rawBody = utf8.decode(response.bodyBytes);
      if (response.statusCode != 200) {
        final salvaged = salvageReplyText(rawBody);
        if (salvaged.isNotEmpty) {
          debugPrint('[solo_llm] non-200 response carried a salvageable reply');
          return SoloLlmReply(salvaged);
        }
        return null;
      }
      dynamic body;
      try {
        body = jsonDecode(rawBody);
      } catch (error) {
        final salvaged = salvageReplyText(rawBody);
        if (salvaged.isNotEmpty) {
          debugPrint('[solo_llm] malformed JSON response; salvaged reply');
          return SoloLlmReply(salvaged);
        }
        debugPrint('[solo_llm] malformed JSON response; no reply to salvage');
        return null;
      }
      if (body is! Map) {
        final salvaged = salvageReplyText(rawBody);
        if (salvaged.isNotEmpty) return SoloLlmReply(salvaged);
        return null;
      }
      final rawReply = body['reply'];
      if (rawReply is! String || rawReply.trim().isEmpty) {
        final salvaged = salvageReplyText(rawBody);
        if (salvaged.isNotEmpty) {
          debugPrint('[solo_llm] response had no reply field; salvaged text');
          return SoloLlmReply(salvaged);
        }
        return null;
      }
      final text = rawReply.trim();
      var card = body['card'] is Map
          ? Map<String, dynamic>.from(body['card'] as Map)
          : null;
      var memoryAdd = _parseMemoryAdd(body['memoryAdd']);
      var onboardingPatch = _parseOnboardingPatch(body['onboardingPatch']);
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
            onboardingPatch =
                _parseOnboardingPatch(inner['onboardingPatch']) ??
                onboardingPatch;
            sources = _parseSources(inner['sources']).isNotEmpty
                ? _parseSources(inner['sources'])
                : sources;
            return SoloLlmReply(
              (inner['reply'] as String).trim(),
              card: card,
              memoryAdd: memoryAdd,
              onboardingPatch: onboardingPatch,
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
        onboardingPatch: onboardingPatch,
        sources: sources,
        search: search,
      );
    } catch (_) {
      return null;
    }
  }
}
