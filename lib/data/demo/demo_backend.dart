import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../domain/models/session.dart';
import '../repositories/biz_repository.dart' show bizRealRoutes;
import 'demo_data.dart';
import 'demo_freshness.dart';
import 'llm_client.dart';

/// A complete, self-contained demo backend.
///
/// Every request the app makes is answered from bundled JSON: auth, business
/// pages and the recorded Agent scenes. Nothing in this file touches the
/// network, and the state only lives in memory.
class DemoBackend {
  DemoBackend({AssetBundle? bundle, this.llm}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final LlmClient? llm;
  Future<DemoData>? _dataFuture;
  DemoData? _dataCache;
  Future<DemoData> _data() async {
    final data = await (_dataFuture ??= DemoData.load(_bundle));
    _dataCache = data;
    return data;
  }

  static const threadId = 'demo-thread';
  static const token = 'demo-token';
  static const _sourcePlaceId = 'p1';

  String _mode = 'home';
  String? _sceneKey;
  List<Json>? _turns;
  int _nextTurn = 0;
  String? _sourceThreadId;
  Json? _snapshot;
  int _localId = 0;
  List<Json>? _newFlowTurnsCache;

  String _locationMode = 'origin';
  String _originPlaceId = _sourcePlaceId;
  String? _currentLabel;
  DateTime? _currentAt;

  List<Json>? _memories;

  http.Client client() => MockClient(_handle);

  Future<http.Response> _handle(http.Request request) async {
    final data = await _data();
    final path = request.url.path;
    final method = request.method;

    if (path == '/api/auth/sms-code') return _empty(204);
    if (path == '/api/auth/login') {
      if (method != 'POST') return _notFound();
      _reset();
      return _login(data);
    }
    if (path == '/api/mock/auth/one-click-login') {
      if (method == 'GET') {
        return _json({'maskedPhone': '${data.me['phone'] ?? ''}'});
      }
      _reset();
      return _login(data);
    }
    if (path == '/api/auth/me') {
      if (!_authorized(request)) return _unauthorized();
      return _json({...data.me, 'dataMode': 'demo'});
    }
    if (path == '/api/auth/logout') return _empty(204);
    if (path == '/api/auth/verify-phone' || path == '/api/auth/change-phone') {
      return _json(<String, dynamic>{});
    }

    if (path == '/agent/threads' && method == 'POST') {
      return _json({'threadId': threadId});
    }
    if (path == '/agent/threads/$threadId' && method == 'GET') {
      return _json(_snapshot ?? _emptySnapshot());
    }
    if (path == '/agent/threads/$threadId/delegated') {
      return _json({'error': 'NOT_FOUND', 'message': '没有委托动态'}, 404);
    }
    if (path == '/agent/runs') return _run(request, data);
    if (path == '/agent/history') {
      return _json({'entries': <Object?>[]});
    }
    if (path == '/agent/places') return _places(data, request);
    if (path == '/agent/location') {
      if (method == 'GET') return _json(_locationSetting(data));
      if (method == 'PUT') {
        final body = _jsonBody(request);
        final mode = body['mode'];
        if (mode == 'current') {
          _locationMode = 'current';
          _currentLabel ??= '当前位置';
          _currentAt ??= DateTime.now();
        } else if (mode == 'origin') {
          _locationMode = 'origin';
        }
        if (body['originPlaceId'] case final String id when id.isNotEmpty) {
          _originPlaceId = id;
        }
        return _json(_locationSetting(data));
      }
      return _json(_locationSetting(data));
    }
    if (path == '/agent/location/resolve' && method == 'POST') {
      _locationMode = 'current';
      _currentLabel = '当前位置';
      _currentAt = DateTime.now();
      return _json(_locationSetting(data));
    }
    if (path == '/agent/memory/list') {
      return _json({
        'data': {
          'items': [
            for (final item in _memoryList(data)) {'view': item},
          ],
        },
        'resetEpoch': 0,
      });
    }
    if (path == '/agent/memory/delete') {
      final body = _jsonBody(request);
      final itemId = body['itemId'];
      _memories?.removeWhere((item) => item['id'] == itemId);
      return _json({
        'data': {'ok': true},
      });
    }
    if (path == '/agent/memory/clear') {
      _memories = <Json>[];
      return _json({
        'data': {'ok': true},
      });
    }
    if (path.startsWith('/agent/memory/')) {
      return _json({
        'data': {'ok': true},
      });
    }
    if (path == '/agent/system-notices') return _json({'data': <Object?>[]});
    if (path.startsWith('/agent/tasks/')) {
      return _json({'status': 'cancelled'});
    }

    if (path.startsWith('/api/biz/')) return _biz(request, data);

    return _notFound();
  }

  // ---------------------------------------------------------------------------
  // Authentication

  bool _authorized(http.Request request) {
    final value =
        request.headers['authorization'] ??
        request.headers['Authorization'] ??
        '';
    return value.startsWith('Bearer ') && value.length > 'Bearer '.length;
  }

  http.Response _login(DemoData data) => _json({
    'access_token': token,
    'token_type': 'Bearer',
    'expires_in': 3600,
    'isNewUser': false,
    'user': data.me,
    'dataMode': 'demo',
  });

  void _reset() {
    _mode = 'home';
    _sceneKey = null;
    _turns = null;
    _nextTurn = 0;
    _sourceThreadId = null;
    _snapshot = null;
  }

  // ---------------------------------------------------------------------------
  // Places, location, memory

  http.Response _places(DemoData data, http.Request request) {
    final keyword = (request.url.queryParameters['keyword'] ?? '').trim();
    final places = (data.places['places'] as List? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map(Json.from)
        .toList();
    if (keyword.isEmpty) return _json(data.places);
    final matches = [
      for (final place in places)
        if ('${place['name'] ?? ''}${place['district'] ?? ''}${place['street'] ?? ''}'
            .contains(keyword))
          place,
    ];
    return _json({'nearby': false, 'places': matches});
  }

  Json _locationSetting(DemoData data) {
    final origin = _place(data, _originPlaceId);
    final current = _locationMode == 'current' && _currentLabel != null
        ? <String, dynamic>{
            'id': 'current',
            'label': _currentLabel,
            if (_currentAt != null) 'at': _currentAt!.toIso8601String(),
          }
        : null;
    return {
      'mode': _locationMode,
      'current': current,
      'origin': origin == null
          ? null
          : {'id': origin['id'], 'name': origin['name']},
    };
  }

  Json? _place(DemoData data, String id) {
    for (final place in (data.places['places'] as List? ?? const [])) {
      if (place is Map && place['id'] == id) return Json.from(place);
    }
    return null;
  }

  List<Json> _memoryList(DemoData data) {
    return _memories ??= <Json>[
      {
        'id': 'mem-schedule',
        'kindLabel': '班次偏好',
        'icon': 'clock',
        'valueText': '工作日晚上和周末',
        'metaText': '你自己说的',
        'isTemporary': false,
        'canEdit': true,
        'version': 1,
      },
      {
        'id': 'mem-place',
        'kindLabel': '常用出发地',
        'icon': 'location',
        'valueText': '${_place(data, _originPlaceId)?['name'] ?? ''}',
        'metaText': '委托条件',
        'isTemporary': false,
        'canEdit': true,
        'version': 1,
      },
      {
        'id': 'mem-jobs',
        'kindLabel': '擅长的活',
        'icon': 'medal',
        'valueText': '餐厅服务员、咖啡师',
        'metaText': '你自己说的',
        'isTemporary': false,
        'canEdit': true,
        'version': 1,
      },
    ];
  }

  // ---------------------------------------------------------------------------
  // Business pages

  http.Response _biz(http.Request request, DemoData data) {
    final raw = request.url.path.substring('/api/biz/'.length);
    if (raw == 'mini/checkin/queryScheduleListv3') {
      return _json({'data': data.pages['orders']});
    }
    if (raw == 'v1/biz/proofCertification/treeList') {
      return _json({
        'data': [
          {
            'certificationName': '生活服务',
            'children': [
              {'certificationCode': 'health', 'certificationName': '健康证'},
              {'certificationCode': 'chef', 'certificationName': '中式烹调师'},
              {'certificationCode': 'barista', 'certificationName': '咖啡师'},
              {'certificationCode': 'server', 'certificationName': '餐厅服务员'},
            ],
          },
        ],
      });
    }
    if (raw == 'mini/message/pa/queryMessageNotificationPageList') {
      final page = data.pages['notices'];
      if (page == null) return _routeNotFound();
      final body = _body(request);
      final isRead = body['isRead'];
      if (isRead == null) return _json({'data': page});
      final wanted = isRead == 1 || isRead == '1' ? 1 : 0;
      final List<Object?> list;
      if (page is Map) {
        list = (page['list'] as List?) ?? const [];
      } else if (page is List) {
        list = page;
      } else {
        list = const [];
      }
      final filtered = [
        for (final notice in list)
          if (notice is Map && notice['isRead'] == wanted) notice,
      ];
      return _json({
        'data': page is Map ? {...page, 'list': filtered} : filtered,
      });
    }

    final isWrite = request.method == 'GET'
        ? _getWrites.contains(raw)
        : !_postReads.contains(raw);
    if (isWrite) {
      return _json({
        'data': {'ok': true},
      });
    }

    final query = request.method == 'GET'
        ? request.url.query
        : _queryFromBody(request.body);
    final short = _realToShort[raw] ?? raw;
    final trimmed = _stripPaging(query);
    final key = '$short${trimmed.isEmpty ? '' : '?$trimmed'}';
    final page = data.pages[key] ?? data.pages[short];
    if (page == null) return _routeNotFound();
    return _json({'data': page});
  }

  // ---------------------------------------------------------------------------
  // Agent runs

  Future<http.Response> _run(http.Request request, DemoData data) async {
    final input = _jsonBody(request);
    final forwarded = input['forwardedProps'] is Map
        ? Json.from(input['forwardedProps'] as Map)
        : <String, dynamic>{};
    final trigger = forwarded['trigger'];
    final action = forwarded['action'] is Map
        ? Json.from(forwarded['action'] as Map)
        : null;
    final text = _lastUserText(input['messages']);
    final runId = '${input['runId'] ?? ''}';

    if (trigger == 'text' && text != null) {
      final typed = text.trim();
      if (_restartWords.contains(typed)) return _restart(runId, data);
      final question = _questionForText(typed);
      if (question != null) return _qa(runId, data, question);
    }

    if (trigger == 'action' && action != null) {
      final name = action['name'];
      if (name == 'switchScene') {
        final scene = action['context'] is Map
            ? (action['context'] as Map)['scene']
            : null;
        return _switchScene(runId, data, scene is String ? scene : null);
      }
      if (name == 'resetOrders') return _home(runId);
    }

    if (trigger == 'enter') {
      if (_snapshot == null) return _home(runId);
      return _serveSnapshot(runId);
    }

    if (trigger == 'delegated') return _delegated(runId);

    if (_mode != 'home') {
      final index = _matchingTurn(forwarded, text);
      if (index != null) return _serveTurn(runId, index);
    }

    return _fallback(runId, text: text, action: action);
  }

  /// 默认入口：新用户首次委托全流程（不再展示旧场景目录）。
  ///
  /// 新用户找活三问 → 确认履约 → 到场与完单 → 首单验收/到账。
  /// 旧场景数据保留作兼容回放，但首页只从这条链路开始。
  http.Response _home(String runId) {
    final data = _dataCache;
    if (data == null) return _serveSnapshot(runId);
    _mode = 'newFlow';
    _sceneKey = null;
    _turns = _newFlowTurns(data);
    _sourceThreadId = null;
    _nextTurn = 0;
    _snapshot = null;
    if (_turns!.isEmpty) return _serveSnapshot(runId);
    return _serveTurn(runId, 0);
  }

  Json? _snapshotOfTurn(Json turn) {
    final events = turn['events'];
    if (events is! List) return null;
    for (final event in events.reversed) {
      if (event is Map &&
          event['type'] == 'STATE_SNAPSHOT' &&
          event['snapshot'] is Map) {
        return Json.from(event['snapshot'] as Map);
      }
    }
    return null;
  }

  Json? _lastSnapshotOf(Json scene) {
    final turns = scene['turns'];
    if (turns is! List) return null;
    for (final turn in turns.reversed) {
      if (turn is Map) {
        final snap = _snapshotOfTurn(Json.from(turn));
        if (snap != null) return snap;
      }
    }
    return null;
  }

  /// 把 new / newThinking 的有效回合拼成一条“新用户首次委托”连续链路。
  ///
  /// - new：找活三问（9 个 turn，含地点/时间/核对等分支）
  /// - newThinking：确认履约、出发、到场、完单照片（跳过重复的开场 turn 0）
  /// - 最后一步提交完单后，直接落到 newPaid 的到账快照
  List<Json> _newFlowTurns(DemoData data) {
    final cached = _newFlowTurnsCache;
    if (cached != null) return cached;
    final newScene = data.scenes['new'];
    final thinking = data.scenes['newThinking'];
    final paid = data.scenes['newPaid'];
    if (newScene == null || thinking == null || paid == null) return const [];
    final newTurns = ((newScene['turns'] as List?) ?? const []).cast<Json>();
    final thinkTurns = ((thinking['turns'] as List?) ?? const []).cast<Json>();
    final paidSnap = _lastSnapshotOf(paid);
    if (newTurns.length < 9 || thinkTurns.length < 5 || paidSnap == null) {
      return const [];
    }

    // 三个录制文件各有自己的 source thread id；合并前统一成当前演示 thread。
    Json normalized(Json value, String? source) =>
        _rewrite(value, source, '') as Json;
    final newThread = newScene['threadId'] as String?;
    final thinkingThread = thinking['threadId'] as String?;
    final paidThread = paid['threadId'] as String?;

    final out = <Json>[
      for (final turn in newTurns) normalized(_copy(turn) as Json, newThread),
      for (var i = 1; i < thinkTurns.length - 1; i++)
        normalized(_copy(thinkTurns[i]) as Json, thinkingThread),
    ];

    // newThinking 的最后一回合原本停在“照片已提交”，用同一 action 的输入
    // 直接衔接新用户到账快照；不展示场景菜单，也不需要用户再选场景。
    final lastAction = thinkTurns.last['forwardedProps'];
    out.add({
      'forwardedProps': lastAction is Map
          ? normalized(_copy(lastAction) as Json, thinkingThread)
          : <String, dynamic>{'trigger': 'action'},
      'events': [
        {'type': 'RUN_STARTED', 'threadId': threadId, 'runId': 'newflow-paid'},
        {
          'type': 'CUSTOM',
          'name': 'pa.turn',
          'value': {'turnId': 'newflow-paid'},
        },
        {
          'type': 'CUSTOM',
          'name': 'pa.stage',
          'value': {'id': 'settle', 'label': '验收结算中', 'status': 'running'},
        },
        {
          'type': 'CUSTOM',
          'name': 'pa.pace',
          'value': {'waitMs': 1100, 'typing': true},
        },
        {
          'type': 'STATE_SNAPSHOT',
          'snapshot': normalized(_copy(paidSnap) as Json, paidThread),
        },
        {'type': 'RUN_FINISHED', 'threadId': threadId, 'runId': 'newflow-paid'},
      ],
    });
    return _newFlowTurnsCache = out;
  }

  /// 工作台「看调整建议」：清掉顶部提醒，给出一个本地的演示建议。
  http.Response _delegated(String runId) {
    final snap = _copy(_snapshot ?? _emptySnapshot()) as Json;
    snap.remove('delegated');
    final transcript = <Object?>[
      ...(snap['transcript'] as List? ?? const <Object?>[]),
    ];
    transcript.add({
      'id': 'local-a-${_localId++}',
      'role': 'assistant',
      'kind': 'text',
      'text':
          '调整建议：把今天 16:00 的展台讲解协助和明天 15:00 的餐厅迎宾错开半小时，'
          '中间留出通勤和吃饭的时间。这样两单都不会赶，也不会互相影响。'
          '要按这个建议改明天的安排吗？',
    });
    snap['transcript'] = transcript;
    _snapshot = _copy(DemoFreshness.refreshDeadlines(snap)) as Json;
    return _serveSnapshot(runId);
  }

  http.Response _restart(String runId, DemoData data) {
    final sceneKey = _sceneKey;
    if (_mode == 'home' || _mode == 'agent' || sceneKey == null) {
      return _home(runId);
    }
    final source = data.scenes[sceneKey];
    if (source == null) return _home(runId);
    _mode = sceneKey;
    _sceneKey = sceneKey;
    _turns = ((source['turns'] as List?) ?? const []).cast<Json>();
    _sourceThreadId = source['threadId'] as String?;
    _nextTurn = 0;
    return _serveTurn(runId, 0, animate: false);
  }

  http.Response _switchScene(String runId, DemoData data, String? scene) {
    if (scene == null || scene == 'home' || scene == 'new') {
      return _home(runId);
    }
    final question = _qaScenes[scene];
    if (question != null) return _qa(runId, data, question, animate: false);
    final source = data.scenes[scene];
    if (source == null) return _home(runId);
    final turns = ((source['turns'] as List?) ?? const []).cast<Json>();
    if (turns.isEmpty) return _home(runId);
    _mode = scene;
    _sceneKey = scene;
    _turns = turns;
    _sourceThreadId = source['threadId'] as String?;
    _nextTurn = 1;
    return _serveTurn(runId, 0, animate: false);
  }

  http.Response _qa(
    String runId,
    DemoData data,
    String question, {
    bool animate = true,
  }) {
    final turns = ((data.agent['turns'] as List?) ?? const []).cast<Json>();
    final index = turns.indexWhere((turn) => turn['text'] == question);
    if (index < 0) return _home(runId);
    _mode = 'agent';
    _sceneKey = 'agent';
    _turns = turns;
    _sourceThreadId = data.agent['threadId'] as String?;
    _nextTurn = index + 1;
    return _serveTurn(runId, index, animate: animate);
  }

  int? _matchingTurn(Json forwarded, String? text) {
    final turns = _turns;
    if (turns == null) return null;
    final trigger = forwarded['trigger'];
    final action = forwarded['action'] is Map
        ? Json.from(forwarded['action'] as Map)
        : null;
    int? best;
    var bestScore = -1000000000;
    for (var i = _nextTurn; i < turns.length; i++) {
      final turn = turns[i];
      final props = turn['forwardedProps'] is Map
          ? Json.from(turn['forwardedProps'] as Map)
          : <String, dynamic>{};
      if (props['trigger'] != trigger) continue;
      var score = 0;
      if (trigger == 'action') {
        final expected = props['action'] is Map
            ? Json.from(props['action'] as Map)
            : null;
        if (expected == null ||
            action == null ||
            expected['name'] != action['name']) {
          continue;
        }
        score = 1;
        final expectedContext = expected['context'];
        final actualContext = action['context'];
        if (expectedContext is Map && actualContext is Map) {
          var common = 0;
          var same = 0;
          for (final key in expectedContext.keys) {
            if (!actualContext.containsKey(key)) continue;
            common++;
            if (jsonEncode(expectedContext[key]) ==
                jsonEncode(actualContext[key])) {
              same++;
            }
          }
          if (common > 0) score += same * 3 - (common - same) * 2;
        }
      } else if (trigger == 'text') {
        final expected = turn['text'];
        if (expected == text) {
          score = 3;
        } else if (expected is String &&
            expected.length > 9 &&
            text != null &&
            text.length <= 30) {
          // The intake asks the user to name a skill in their own words.
          // Long free-form prompts (e.g. the PC landing script cards) must
          // fall through to the LLM instead of skipping the onboarding step.
          score = 1;
        } else {
          continue;
        }
      } else if (trigger == 'enter') {
        continue;
      } else {
        score = 1;
      }
      if (score > bestScore) {
        bestScore = score;
        best = i;
      }
    }
    return best;
  }

  http.Response _serveTurn(String runId, int index, {bool animate = true}) {
    final turns = _turns;
    if (turns == null || index < 0 || index >= turns.length) {
      return _home(runId);
    }
    final events =
        (DemoFreshness.refreshDeadlines(
                  (_copy(turns[index]['events']) as List? ?? const [])
                      .cast<Json>()
                      .map((event) => _rewriteEvent(event, runId))
                      .toList(),
                ) as List? ??
                const [])
            .cast<Json>()
            .toList();
    for (final event in events) {
      if (event['type'] == 'STATE_SNAPSHOT' && event['snapshot'] is Map) {
        final snapshot = Json.from(event['snapshot'] as Map);
        snapshot['threadId'] = threadId;
        snapshot['composer'] = {'placeholder': _placeholder};
        event['snapshot'] = snapshot;
        _snapshot = _copy(snapshot) as Json;
      }
    }
    _nextTurn = index + 1;
    if (!animate) {
      final snap = _snapshot;
      if (snap != null) return _serveSnapshot(runId, snapshot: snap);
      return _home(runId);
    }
    return _sse(events);
  }

  Json _rewriteEvent(Json event, String runId) {
    final rewritten = _rewrite(event, _sourceThreadId, runId);
    return rewritten is Json ? rewritten : event;
  }

  Object? _rewrite(Object? value, String? sourceThread, String runId) {
    if (value is String) {
      return sourceThread != null && value == sourceThread ? threadId : value;
    }
    if (value is List) {
      return [for (final item in value) _rewrite(item, sourceThread, runId)];
    }
    if (value is Map) {
      final out = <String, dynamic>{};
      for (final entry in value.entries) {
        final key = '${entry.key}';
        if (key == 'runId') {
          out[key] = runId;
        } else if (key == 'threadId') {
          out[key] = threadId;
        } else {
          out[key] = _rewrite(entry.value, sourceThread, runId);
        }
      }
      return out;
    }
    return value;
  }

  http.Response _serveSnapshot(String runId, {Json? snapshot}) {
    final snap = snapshot ?? _snapshot ?? _emptySnapshot();
    _snapshot = _copy(snap) as Json;
    return _sse([
      {'type': 'RUN_STARTED', 'threadId': threadId, 'runId': runId},
      {'type': 'STATE_SNAPSHOT', 'snapshot': _snapshot},
      {'type': 'RUN_FINISHED', 'threadId': threadId, 'runId': runId},
    ]);
  }

  Future<http.Response> _fallback(
    String runId, {
    String? text,
    Json? action,
  }) async {
    if (_snapshot == null) {
      final data = _dataCache;
      final turns = data == null ? const <Json>[] : _newFlowTurns(data);
      _mode = 'newFlow';
      _sceneKey = null;
      _turns = turns;
      _nextTurn = turns.isEmpty ? 0 : 1;
      _sourceThreadId = null;
      _snapshot = turns.isEmpty
          ? _emptySnapshot()
          : (_snapshotOfTurn(turns.first) ?? _emptySnapshot());
    }
    final snap = _copy(_snapshot!) as Json;
    final transcript = <Object?>[
      ...(snap['transcript'] as List? ?? const <Object?>[]),
    ];
    final message = text?.trim();
    if (message != null && message.isNotEmpty) {
      transcript.add({
        'id': 'local-u-${_localId++}',
        'role': 'user',
        'kind': 'text',
        'text': message,
      });
    } else if (action?['userMessage'] case final String echo
        when echo.trim().isNotEmpty) {
      transcript.add({
        'id': 'local-u-${_localId++}',
        'role': 'user',
        'kind': 'text',
        'text': echo,
      });
    }
    String? reply;
    if (llm case final client?) {
      reply = await client.reply(_llmHistory(transcript));
    }
    transcript.add({
      'id': 'local-a-${_localId++}',
      'role': 'assistant',
      'kind': 'text',
      'text': reply ?? _fallbackHint,
    });
    snap['transcript'] = transcript;
    snap['composer'] = {'placeholder': _placeholder};
    _snapshot = _copy(DemoFreshness.refreshDeadlines(snap)) as Json;
    return _serveSnapshot(runId);
  }

  List<Map<String, String>> _llmHistory(List<Object?> transcript) {
    final messages = <Map<String, String>>[];
    for (final entry in transcript) {
      if (entry is! Map) continue;
      final kind = entry['kind'];
      final value = entry['text'];
      if (kind != 'text' || value is! String) continue;
      final role = entry['role'] == 'user'
          ? 'user'
          : entry['role'] == 'assistant'
          ? 'assistant'
          : null;
      if (role == null) continue;
      final content = value.trim();
      if (content.isEmpty) continue;
      messages.add({'role': role, 'content': content});
    }
    if (messages.length > 10) {
      messages.removeRange(0, messages.length - 10);
    }
    return messages;
  }

  // ---------------------------------------------------------------------------
  // Snapshots and the demo directory

  Json _emptySnapshot() => {
    'threadId': threadId,
    'stage': 'idle',
    'transcript': <Object?>[],
    'a2uiMessages': <Object?>[],
    'composer': <String, dynamic>{},
    'dataMode': 'demo',
  };

  String get _placeholder => switch (_mode) {
    'agent' => '继续问我，也可以输入「重新开始」',
    'newFlow' => '直接回答有余，或点卡片继续',
    _ => '点卡片上的按钮继续；输入「重新开始」可重走新用户委托',
  };

  static const _fallbackHint =
      '这一步在演示脚本里没有对应的后续。可以直接回答卡片上的问题，或问我「我明天有什么单 / 这周赚了多少 / 后续安排 / 天气」。';

  static const _restartWords = {
    '重新体验当前场景',
    '重新开始',
    '从头体验',
    '再玩一次',
    '重新委托',
    '回到首页',
  };

  static const _qaScenes = {
    'qa-orders': '我明天有什么单',
    'qa-income': '这周赚了多少',
    'qa-plan': '后续安排',
    'qa-weather': '天气',
  };

  static String? _questionForText(String text) {
    if (text.contains('明天有什么单')) return '我明天有什么单';
    if (text.contains('这周赚') || text.contains('近 30 天收入')) {
      return '这周赚了多少';
    }
    if (text.contains('后续安排')) return '后续安排';
    if (text.contains('天气')) return '天气';
    return null;
  }

  // ---------------------------------------------------------------------------
  // JSON helpers

  http.Response _sse(List<Json> events) => http.Response.bytes(
    utf8.encode(
      [for (final event in events) 'data: ${jsonEncode(event)}\n\n'].join(),
    ),
    200,
    headers: {'content-type': 'text/event-stream; charset=utf-8'},
  );

  http.Response _json(Object? value, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(value)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  http.Response _empty(int status) => http.Response('', status);

  http.Response _notFound() =>
      _json({'error': 'NOT_FOUND', 'message': '这个接口不在演示版里'}, 404);

  http.Response _routeNotFound() =>
      _json({'error': 'ROUTE_NOT_FOUND', 'message': '演示版还没有这份数据'}, 404);

  http.Response _unauthorized() =>
      _json({'error': 'AUTH_EXPIRED', 'message': '请先进入演示'}, 401);

  static Json _jsonBody(http.Request request) {
    if (request.body.isEmpty) return <String, dynamic>{};
    try {
      final value = jsonDecode(request.body);
      return value is Map ? Json.from(value) : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  static Json _body(http.Request request) => _jsonBody(request);

  static Object? _copy(Object? value) =>
      value == null ? null : jsonDecode(jsonEncode(value));

  static String? _lastUserText(Object? messages) {
    if (messages is! List) return null;
    for (final message in messages.reversed) {
      if (message is! Map || message['role'] != 'user') continue;
      final content = message['content'];
      if (content is String) return content;
      if (content is List) {
        return [
          for (final part in content)
            if (part is Map && part['text'] is String) part['text'],
        ].join();
      }
    }
    return null;
  }

  static String _queryFromBody(String body) {
    if (body.isEmpty) return '';
    try {
      final map = jsonDecode(body);
      if (map is! Map) return '';
      return map.entries.map((e) => '${e.key}=${e.value}').join('&');
    } on FormatException {
      return '';
    }
  }

  static String _stripPaging(String query) {
    if (query.isEmpty) return '';
    return query
        .split('&')
        .where(
          (part) => !const {
            'pageNum',
            'pageSize',
            'pageNo',
            'status',
            'category',
            'page',
          }.contains(part.split('=').first),
        )
        .join('&');
  }
}

final Map<String, String> _realToShort = {
  for (final entry in bizRealRoutes.entries) entry.value.$1: entry.key,
  'mini/customer/contractPage': 'contractList',
};

const _postReads = {
  'mini/customer/getCalendarList',
  'api/customer/evaluation/pageListV2',
  'mini/checkin/getScheduleDetail',
  'mini/customer/querySignContractContent',
  'mini/customer/contractPage',
  'mini/message/pa/queryMessageNotificationPageList',
  'insurance/enrollOrder/listByUserId',
  'insurance/claimProcess/listByUserId',
};

const _getWrites = {'v1/pay/method/setDefault', 'v1/pay/method/delete'};
