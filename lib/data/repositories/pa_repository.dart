import 'dart:convert';

import 'package:ag_ui/ag_ui.dart' as ag;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:uuid/uuid.dart';

import '../../domain/models/conversation.dart';
import '../../domain/models/session.dart';
import '../services/gateway.dart';
import '../services/storage.dart';

class PaRepository {
  PaRepository(this.gateway, this.storage);
  final Gateway gateway;
  final SessionStorage storage;
  static const _uuid = Uuid();
  String get _base => 'pa/v2/${Uri.encodeComponent(gateway.base.origin)}';
  String _userKey(LoginSession session) =>
      '$_base/${Uri.encodeComponent(session.userId)}';

  Future<LoginSession> _persist(String token, String userId) async {
    final session = (userId: userId, token: token);
    await storage.write(
      '$_base/login',
      jsonEncode({'userId': userId, 'token': token}),
    );
    debugPrint('[实名调试] customerId=$userId token=$token');
    return session;
  }

  Future<LoginSession> _verified(String token) async {
    final result = await gateway.request('GET', '/api/auth/me', token: token);
    final userId = result['userId'];
    if (userId is! String || userId.isEmpty) {
      throw const FormatException('缺少用户身份。');
    }
    return _persist(token, userId);
  }

  Future<LoginSession?> session() async {
    final raw = await storage.read('$_base/login');
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw) as Json;
      return await _verified(data['token'] as String);
    } on GatewayFailure catch (error) {
      if (error.status != 401) rethrow;
      await forgetSession();
      return null;
    } on FormatException {
      await forgetSession();
      return null;
    } on TypeError {
      await forgetSession();
      return null;
    }
  }

  Future<void> sendSms(String phone, String platform) async {
    await gateway.request(
      'POST',
      '/api/auth/sms-code',
      data: {'phone': phone, 'platform': platform},
    );
  }

  Future<LoginSession> phoneLogin(
    String phone,
    String code,
    String platform, {
    required bool agreed,
  }) async {
    final result = await gateway.request(
      'POST',
      '/api/auth/login',
      data: {
        'phone': phone,
        'smsCode': code,
        'platform': platform,
        'agreed': agreed,
      },
    );
    return _sessionFromLogin(result);
  }

  static const _mockOneClickPath = '/api/mock/auth/one-click-login';

  Future<String?> mockDeviceNumber() async {
    final result = await gateway.request('GET', _mockOneClickPath);
    return result['maskedPhone'] as String?;
  }

  Future<LoginSession> mockOneClickLogin({required bool agreed}) async {
    final result = await gateway.request(
      'POST',
      _mockOneClickPath,
      data: {'agreed': agreed},
    );
    return _sessionFromLogin(result);
  }

  Future<LoginSession> _sessionFromLogin(Json result) async {
    final token = result['access_token'] as String;
    // 临时绕过：登录响应已带 user.userId，直接建会话，跳过 /api/auth/me。
    // /api/auth/me 目前会因后端 queryUserById 对假身份证号崩而返回 502。
    final userId = (result['user'] as Map?)?['userId'] as String?;
    if (userId != null && userId.isNotEmpty) {
      return _persist(token, userId);
    }
    return _verified(token);
  }

  Future<void> revokeSession(LoginSession session) async {
    await gateway.request('POST', '/api/auth/logout', token: session.token);
  }

  Future<void> forgetSession() => storage.write('$_base/login', null);

  /// 这个用户在本机的红点（见 ui/core/red_dots.dart）。
  Future<String?> redDots(LoginSession session) =>
      storage.read('${_userKey(session)}/redDots');
  Future<void> saveRedDots(LoginSession session, String value) =>
      storage.write('${_userKey(session)}/redDots', value);

  /// The thread this device used last, otherwise the user's most recent one on the agent.
  Future<ConversationSnapshot> conversation(LoginSession session) async {
    final key = '${_userKey(session)}/thread';
    final saved = await storage.read(key);
    if (saved != null) {
      try {
        return await _readThread(session, saved);
      } on GatewayFailure catch (error) {
        if (error.status != 404) rethrow;
      }
    }
    final result = await gateway.request(
      'POST',
      '/agent/threads',
      token: session.token,
      data: {'resumeRecent': true},
    );
    final thread = result['threadId'] as String;
    await storage.write(key, thread);
    return _readThread(session, thread);
  }

  Future<ConversationSnapshot> _readThread(
    LoginSession session,
    String thread,
  ) async => ConversationSnapshot.fromJson(
    await gateway.request(
      'GET',
      '/agent/threads/${Uri.encodeComponent(thread)}',
      token: session.token,
    ),
  );

  /// Sending the same input again replays its turn; the agent does not run it twice.
  ag.SimpleRunAgentInput turn(String thread, Json forwarded, {String? text}) =>
      ag.SimpleRunAgentInput(
        threadId: thread,
        runId: _uuid.v4(),
        messages: [
          if (text != null) ag.UserMessage(id: _uuid.v4(), content: text),
        ],
        forwardedProps: forwarded,
      );

  Stream<ag.BaseEvent> run(
    LoginSession session,
    ag.SimpleRunAgentInput input,
  ) => gateway.run(session.token, input);

  /// 委托动态推送（接口契约/conversation-v1.md 6.1）：经纪人在后台刚接下、还没给用户看的单；
  /// null 表示没有（已经看过）。
  Stream<ConversationNotices> notificationFeed(
    LoginSession session,
    String thread,
  ) => gateway
      .events('/agent/threads/$thread/delegated', token: session.token)
      .map(
        (frame) => (
          delegated: ConversationSnapshot.delegatedOf(frame['delegated']),
          system: SystemNotice.fromWire(frame['systemNotice']),
          systemVersion: frame['systemNoticeVersion'] as int? ?? 0,
        ),
      );

  /// Entries of the user's other conversations, newest page first.
  Future<Json> history(LoginSession session, String thread, {String? before}) =>
      gateway.request(
        'GET',
        '/agent/history?exclude=${Uri.encodeQueryComponent(thread)}&limit=30'
            '${before == null ? '' : '&before=$before'}',
        token: session.token,
      );

  Future<PlaceResults> places(LoginSession session, String keyword) =>
      searchPlaces(gateway, session, keyword);

  void close() => gateway.close();
}

/// Places near the user, or matches for [keyword].
Future<PlaceResults> searchPlaces(
  Gateway gateway,
  LoginSession session,
  String keyword,
) async {
  final result = await gateway.request(
    'GET',
    '/agent/places?keyword=${Uri.encodeQueryComponent(keyword)}&includeCoordinates=true',
    token: session.token,
  );
  return (
    nearby: result['nearby'] == true,
    places: [
      for (final place in result['places'] as List<Object?>)
        Place.fromJson(place! as Json),
    ],
  );
}
