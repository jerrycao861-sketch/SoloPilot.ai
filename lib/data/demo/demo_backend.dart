import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Minimal mock auth backend for the P0 demo.
///
/// Business data now lives in the single [soloStore]; the only mock the
/// existing login flow still needs is the one-tap guest session and its
/// `/api/auth/me` verification. No scenes or static page fixtures are served
/// from here any more.
class DemoBackend {
  DemoBackend();

  static const token = 'demo-token';
  static const userId = 'demo-linxiaoman';

  static const _me = <String, dynamic>{
    'userId': userId,
    'name': '林小满',
    'phone': '139****6688',
    'maskedPhone': '139****6688',
    'verified': true,
    'summary': '独立视觉 & 电商设计师',
    'role': '独立视觉 & 电商设计师',
    'unread': false,
    'dataMode': 'demo',
  };

  http.Client client() => MockClient(_handle);

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path;
    if (path == '/api/auth/sms-code') return _empty(204);
    if (path == '/api/auth/login' && request.method == 'POST') return _login();
    if (path == '/api/mock/auth/one-click-login') {
      if (request.method == 'GET') {
        return _json({'maskedPhone': _me['phone']});
      }
      return _login();
    }
    if (path == '/api/auth/me') {
      if (!_authorized(request)) return _unauthorized();
      return _json({..._me});
    }
    if (path == '/api/auth/logout') return _empty(204);
    if (path == '/api/auth/verify-phone' || path == '/api/auth/change-phone') {
      return _json(<String, dynamic>{});
    }
    return _json({'error': 'NOT_FOUND', 'message': '演示版只保留登录与经营数据'}, 404);
  }

  bool _authorized(http.Request request) {
    final value =
        request.headers['authorization'] ??
        request.headers['Authorization'] ??
        '';
    return value.startsWith('Bearer ') && value.length > 'Bearer '.length;
  }

  http.Response _login() => _json({
    'access_token': token,
    'token_type': 'Bearer',
    'expires_in': 3600,
    'isNewUser': false,
    'user': _me,
    'dataMode': 'demo',
  });

  http.Response _json(Object? value, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(value)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  http.Response _empty(int status) => http.Response('', status);

  http.Response _unauthorized() =>
      _json({'error': 'AUTH_EXPIRED', 'message': '请先进入演示'}, 401);
}
