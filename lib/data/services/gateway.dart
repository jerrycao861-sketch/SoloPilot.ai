import 'dart:convert';

import 'package:ag_ui/ag_ui.dart' as ag;
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';

import '../../domain/models/session.dart';

/// 网络日志：把每个 biz/auth 请求的入参与返回打到控制台，便于排查联调问题。
final Logger _log = Logger(
  printer: PrettyPrinter(
    methodCount: 0,
    printEmojis: false,
    colors: false,
    noBoxingByDefault: true,
    dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
  ),
);

String _preview(String body) =>
    body.length <= 800 ? body : '${body.substring(0, 800)}…';

class GatewayFailure implements Exception {
  const GatewayFailure(this.status, this.message);
  final int status;
  final String message;
}

const _explained = [
  '/api/biz/',
  '/agent/memory/',
  '/api/auth/verify-phone',
  '/api/auth/change-phone',
];

class Gateway {
  Gateway(
    this.base, {
    http.Client? client,
    http.Client Function()? streamClient,
  }) : _http = client ?? http.Client(),
       _streamClient = streamClient ?? http.Client.new;
  final Uri base;
  final http.Client _http;

  /// Each run gets its own client, which the run closes when its stream ends.
  final http.Client Function() _streamClient;
  Future<void> Function(String token)? onUnauthorized;

  Future<Json> request(
    String method,
    String path, {
    String? token,
    Object? data,
    Map<String, String> headers = const {},
  }) async {
    final request = http.Request(method, base.resolve(path))
      ..headers.addAll({
        'accept': 'application/json',
        if (data != null) 'content-type': 'application/json; charset=utf-8',
        if (token != null) 'authorization': 'Bearer $token',
        ...headers,
      });
    if (data != null) request.body = jsonEncode(data);
    _log.i('→ $method $path');
    if (data != null) _log.d('入参: ${_preview(request.body)}');
    final response = await http.Response.fromStream(
      await _http.send(request).timeout(const Duration(seconds: 15)),
    ).timeout(const Duration(seconds: 15));
    final raw = utf8.decode(response.bodyBytes);
    _log.i('← $method $path ${response.statusCode}');
    _log.d('返回: ${_preview(raw)}');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401 && token != null) {
        await onUnauthorized?.call(token);
      }
      // These explain refusals in `message` (接口契约/biz-v1.md 1.2).
      if (_explained.any(path.startsWith) && response.statusCode != 401) {
        try {
          final body = jsonDecode(utf8.decode(response.bodyBytes));
          if (body case {'message': final String message}
              when message.isNotEmpty) {
            throw GatewayFailure(response.statusCode, message);
          }
        } on FormatException {
          // Not JSON: fall through to the generic wording.
        }
      }
      throw GatewayFailure(response.statusCode, switch (response.statusCode) {
        401 => '登录凭据无效，请重新登录。',
        403 => '无权查看此会话。',
        404 => '未找到此记录。',
        409 => '记录已发生变化，请刷新后重新确认。',
        410 => '该记录已删除。',
        422 => '提交的资料有误，请检查后再试。',
        429 => '操作过于频繁，请稍后再试。',
        503 when path == '/api/auth/sms-code' => '当前环境尚未提供此号码的短信服务。',
        _ => '服务暂时不可用，请稍后刷新。',
      });
    }
    if (response.statusCode == 204) return <String, dynamic>{};
    return jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  }

  /// multipart/form-data 上传（如证件照片），返回解析后的 JSON。
  Future<Json> multipart(
    String method,
    String path, {
    String? token,
    Map<String, String> fields = const {},
    Map<String, List<int>> files = const {},
    Map<String, String> filenames = const {},
  }) async {
    final request = http.MultipartRequest(method, base.resolve(path))
      ..headers.addAll({
        'accept': 'application/json',
        if (token != null) 'authorization': 'Bearer $token',
      });
    request.fields.addAll(fields);
    for (final MapEntry(:key, value: bytes) in files.entries) {
      request.files.add(
        http.MultipartFile.fromBytes(
          key,
          bytes,
          // Spring 的 @RequestParam MultipartFile 需要 filename，否则 400。
          filename: filenames[key] ?? 'file.jpg',
        ),
      );
    }
    _log.i('→ $method $path (multipart)');
    _log.d(
      '入参 fields: $fields, files: ${files.keys.map((k) => '$k(${files[k]!.length}B)').join(', ')}',
    );
    final response = await http.Response.fromStream(
      await _http.send(request).timeout(const Duration(seconds: 20)),
    ).timeout(const Duration(seconds: 20));
    final raw = utf8.decode(response.bodyBytes);
    _log.i('← $method $path ${response.statusCode}');
    _log.d('返回: ${_preview(raw)}');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode != 401) {
        try {
          final body = jsonDecode(utf8.decode(response.bodyBytes));
          if (body case {'message': final String message}
              when message.isNotEmpty) {
            throw GatewayFailure(response.statusCode, message);
          }
        } on FormatException {
          // Not JSON: fall through to the generic wording.
        }
      }
      throw GatewayFailure(response.statusCode, switch (response.statusCode) {
        401 => '登录凭据无效，请重新登录。',
        422 => '提交的资料有误，请检查后再试。',
        404 => '未找到此记录。',
        _ => '服务暂时不可用，请稍后刷新。',
      });
    }
    if (response.statusCode == 204) return <String, dynamic>{};
    return jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  }

  Stream<ag.BaseEvent> run(String token, ag.SimpleRunAgentInput input) async* {
    final client = ag.AgUiClient(
      config: ag.AgUiClientConfig(
        baseUrl: base.origin,
        maxRetries: 0,
        defaultHeaders: {'Authorization': 'Bearer $token'},
        requestTimeout: const Duration(minutes: 3),
      ),
      httpClient: _streamClient(),
    );
    try {
      // 逐条转发：`yield*` 转出来的错误不经过这里的 catch，401 会被当成「没收到结果」。
      await for (final event in client.runAgent('agent/runs', input)) {
        yield event;
      }
    } on ag.TransportError catch (error) {
      if (error.statusCode == 401) {
        await onUnauthorized?.call(token);
        throw const GatewayFailure(401, '登录凭据无效，请重新登录。');
      }
      rethrow;
    } finally {
      await client.close();
    }
  }

  /// Server-sent events from [path]: one JSON object per `data:` frame. The
  /// stream ends when the server closes it; a non-2xx answer is a [GatewayFailure].
  Stream<Json> events(String path, {required String token}) async* {
    final client = _streamClient();
    try {
      final request = http.Request('GET', base.resolve(path))
        ..headers.addAll({
          'accept': 'text/event-stream',
          'authorization': 'Bearer $token',
        });
      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 401) await onUnauthorized?.call(token);
        throw GatewayFailure(response.statusCode, '');
      }
      final data = StringBuffer();
      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        if (line.startsWith('data:')) {
          data.write(line.substring(5).trimLeft());
        } else if (line.isEmpty && data.isNotEmpty) {
          final text = data.toString();
          data.clear();
          try {
            if (jsonDecode(text) case final Json frame) yield frame;
          } on FormatException {
            // A broken frame is skipped; the next one carries the current state.
          }
        }
      }
    } finally {
      client.close();
    }
  }

  void close() => _http.close();
}
