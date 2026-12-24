import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:ag_ui/ag_ui.dart' as ag;
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../../../../data/repositories/pa_repository.dart';
import '../../../../data/services/gateway.dart';
import '../../../../domain/models/conversation.dart';
import '../../../../domain/models/session.dart';

sealed class _Op {}

class _Pace extends _Op {
  _Pace(this.wait, this.typing, [this.tokenMs, this.label]);
  final Duration wait;
  final bool typing;

  /// What the busy bubble says while this step runs (pa.stage label); null is the default.
  final String? label;

  /// From now on, the pause between the pieces a message arrived in.
  final int? tokenMs;
}

class _Line extends _Op {
  _Line(
    this.id,
    this.fromUser,
    this.text, [
    this.pieces = const [],
    this.segment,
  ]);
  final String id, text;
  final String? segment;
  final bool fromUser;

  /// The deltas as the agent sent them; played one by one when the agent set a pace.
  final List<String> pieces;
}

/// A navigation or data-refresh signal placed in the script (pa.nav / pa.invalidate).
class _Signal extends _Op {
  _Signal(this.name, this.value);
  final String name;
  final Json value;
}

/// The conversation starts over here (pa.clear); with [ids], only those lines and this turn's go.
class _Clear extends _Op {
  _Clear(this.ids);
  final Set<String>? ids;
}

class _Card extends _Op {
  _Card(this.id, this.surfaceId);
  final String id, surfaceId;
}

typedef Failure = ({String message, VoidCallback retry});

/// System-keyboard dictation is delivered by the IME as ordinary composer text.
/// A recognizer that can identify its input may submit its final transcript as voice.
enum InputSource { keyboard, voice }

/// The delegation conversation: everything said and every card tap goes to Agent 服务 as a run;
/// the run's script is played at the agent's pace and its snapshot is what stays on screen.
class ConversationViewModel extends ChangeNotifier {
  ConversationViewModel({
    required this.repository,
    required this.session,
    required this.catalog,
    this.extraCatalogs = const [],
    this.onClientAction,
    this.onSignal,
    Future<void> Function(Duration)? wait,
    DateTime Function()? clock,
  }) : _wait = wait ?? Future<void>.delayed,
       _clock = clock ?? DateTime.now {
    _processor = _newProcessor();
  }

  static const _chunk = 3, _tick = Duration(milliseconds: 35);

  final PaRepository repository;
  final LoginSession session;
  final CatalogImplementation catalog;

  /// More catalogs the agent may draw cards from, such as `zhuanle/v1`.
  final List<CatalogImplementation> extraCatalogs;

  /// A card's `client.*` action (open a page, switch a tab, cancel a task); never sent to the agent.
  /// `client.send` is handled here: it sends its text as the user's message.
  /// [surfaceId] is the card the tap came from.
  final void Function(String name, Json context, String surfaceId)?
  onClientAction;

  /// Where a card sits on screen; set by the page showing this conversation.
  Rect? Function(String surfaceId)? cardRect;

  /// `pa.nav` and `pa.invalidate`, at their place in the script.
  final void Function(String name, Json value)? onSignal;

  /// Cards whose component this client cannot draw: shown as their `fallback`.
  Map<String, Json> fallbacks = {};
  final Future<void> Function(Duration) _wait;
  final DateTime Function() _clock;
  late final MessageProcessor<ComponentImplementation> _processor;
  Map<String, Json> _serverSurfaces = {};

  String? _thread;
  String? get threadId => _thread;
  List<Entry> entries = const [];

  /// Lines that arrived while watching, as opposed to restored ones; they animate in.
  Set<String> fresh = {};
  String? placeholder;

  /// Orders on the top resume bar (fulfillment the user can go back to).
  List<ResumeItem> resume = const [];

  /// New tasks the broker accepted in the background and has not shown yet.
  DelegatedNotice? delegated;

  SystemNotice? systemNotice;
  int _systemNoticeVersion = 0;

  void _syncSystemNotice(SystemNotice? notice, int version) {
    if (version < _systemNoticeVersion) return;
    systemNotice = notice;
    _systemNoticeVersion = version;
  }

  Future<void> showSystemNotice() async {
    final notice = systemNotice;
    if (notice == null || busy || loading || _thread == null) return;
    await _start({'trigger': 'system_notice', 'noticeId': notice.id});
  }

  bool loading = true, typing = false, busy = false;

  /// What the busy bubble says: null is the default (思考分析中...); a step label otherwise.
  String? typingLabel;
  String? loadError;
  Failure? failure;

  /// Bumped when the user acts: the list follows what comes next.
  int turns = 0;

  /// Bumped when the conversation starts over; earlier lines are in the history then.
  int sections = 0;
  String? sceneSection;

  /// Bumped when the composer should take focus.
  int focusRequests = 0;
  bool _disposed = false;
  int _local = 0;

  SurfaceModel<ComponentImplementation>? surface(String id) =>
      _processor.model.getSurface(id);

  MessageProcessor<ComponentImplementation> _newProcessor() =>
      MessageProcessor<ComponentImplementation>(
        catalogs: [catalog, ...extraCatalogs],
        onAction: _onAction,
      );

  /// Catalog id → the component names this client can draw from it.
  late final Map<String, Set<String>> _drawable = {
    for (final c in [catalog, ...extraCatalogs])
      c.id: c.components.keys.toSet(),
  };

  /// The card's root component is one this client draws; otherwise its fallback is kept.
  bool _known(Json message) {
    final body = message['createSurface'];
    if (body is! Map) return true;
    final names = _drawable[body['catalogId']];
    final root = (body['components'] as List?)?.firstOrNull;
    final name = root is Map ? root['component'] : null;
    if (names != null && names.contains(name)) return true;
    debugPrint(
      '[card] 未识别卡片 catalogId=${body['catalogId']} component=$name '
      '客户端目录=${_drawable.keys.toList()}',
    );
    _keepFallback(message);
    return false;
  }

  void _keepFallback(Json message) {
    final body = message['createSurface'] as Map;
    final root = (body['components'] as List?)?.firstOrNull;
    final fallback = root is Map ? root['fallback'] : null;
    fallbacks = {
      ...fallbacks,
      body['surfaceId'] as String: fallback is Map
          ? Map<String, dynamic>.from(fallback)
          : {'title': '这张卡片需要更新 App 后查看'},
    };
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> open() async {
    loading = true;
    loadError = null;
    _changed();
    try {
      final snapshot = await repository.conversation(session);
      if (_disposed) return;
      _restore(snapshot);
    } on GatewayFailure catch (error) {
      loadError = error.message;
    } catch (_) {
      loadError = '会话暂时读不到，请稍后再试。';
    } finally {
      loading = false;
      _changed();
    }
    if (loadError == null && !_disposed) {
      _watchDelegated();
      unawaited(loadHistory());
      // GET restores the checkpoint. Enter re-reads the business version,
      // including edits made from another device since that checkpoint.
      // 找活实名卡等待用户去完成时，不刷新，保留卡片上的按钮与状态。
      final waitingForIdentity = entries.any((entry) {
        final id = entry.surfaceId;
        final root = id == null
            ? null
            : surface(id)?.componentsModel.get('root');
        return root?.properties['variant'] == 'find_work_identity' &&
            root?.properties['action'] != null;
      });
      await _start({
        'trigger': 'enter',
      }, refresh: entries.isNotEmpty && !waitingForIdentity);
    }
  }

  /// 从实名认证页回来后，重新走一遍「enter」或告知演示卡已完成，让会话继续。
  Future<void> recheckFindWorkIdentity({String? completedDemoCard}) async {
    if (busy || loading || _thread == null || _disposed) return;
    await _start(
      completedDemoCard == null
          ? {'trigger': 'enter'}
          : {
              'trigger': 'action',
              'action': {
                'name': 'demoCompleteIdentity',
                'surfaceId': completedDemoCard,
                'sourceComponentId': 'root',
              },
            },
    );
  }

  /// A page changed business data: take the server's cards without replaying anything.
  Future<void> refresh() async {
    if (busy || loading || _thread == null) return;
    try {
      final snapshot = await repository.conversation(session);
      if (_disposed || busy) return;
      _restore(snapshot);
      _changed();
    } catch (_) {
      // The next turn brings the snapshot anyway.
    }
  }

  /// 首次委托没完成前都是同一段对话，不收进「历史会话」。
  bool firstDelegation = false;

  /// Earlier conversations, oldest first; their cards are read-only copies.
  List<Entry> history = const [];
  String? historyBefore;
  bool historyLoading = false, historyFailed = false;
  String? _historyThread;
  MessageProcessor<ComponentImplementation>? _archive;

  SurfaceModel<ComponentImplementation>? archived(String id) =>
      _archive?.model.getSurface(id);

  Future<void> loadHistory({bool older = false}) async {
    final thread = _thread;
    if (thread == null || historyLoading) return;
    if (!older && thread == _historyThread) return;
    historyLoading = true;
    historyFailed = false;
    if (!older) {
      _historyThread = thread;
      history = const [];
      historyBefore = null;
      _archive?.dispose();
      _archive = MessageProcessor<ComponentImplementation>(
        catalogs: [catalog, ...extraCatalogs],
        onAction: (_) {},
      );
    }
    try {
      final page = await repository.history(
        session,
        thread,
        before: historyBefore,
      );
      if (_disposed) return;
      final rows = <Entry>[];
      for (final item in page['entries'] as List<Object?>) {
        final json = Json.from(item! as Map);
        final id = json['id'] as String;
        if (json['surface'] case final Map<Object?, Object?> surface) {
          // Two conversations may reuse a card's id; the entry id is unique.
          final body = {...surface['createSurface']! as Map, 'surfaceId': id};
          try {
            _archive!.processMessages([
              {...surface.cast<String, Object?>(), 'createSurface': body},
            ]);
          } catch (_) {
            continue;
          }
          json['surfaceId'] = id;
        }
        rows.add(Entry.fromJson(json));
      }
      history = [...rows, ...history];
      historyBefore = page['nextBefore'] as String?;
    } catch (error) {
      // 404：服务端没有历史会话，不是没读到，不用留重试入口。
      historyFailed = !(error is GatewayFailure && error.status == 404);
      if (historyFailed && !older) _historyThread = null;
    }
    historyLoading = false;
    _changed();
  }

  void _restore(ConversationSnapshot snapshot) {
    _syncSurfaces(snapshot);
    if (_thread != snapshot.threadId) _systemNoticeVersion = 0;
    entries = snapshot.transcript;
    _thread = snapshot.threadId;
    placeholder = snapshot.placeholder;
    resume = snapshot.resume;
    delegated = snapshot.delegated;
    _syncSystemNotice(snapshot.systemNotice, snapshot.systemNoticeVersion);
    firstDelegation = snapshot.firstDelegation;
    _syncSceneSection(snapshot);
    fresh = {};
  }

  void _syncSceneSection(ConversationSnapshot snapshot) {
    if (sceneSection == snapshot.sceneSection) return;
    sceneSection = snapshot.sceneSection;
    if (sceneSection != null) sections++;
  }

  /// A turn's delta describes its own edits. Another device may have changed
  /// additional cards before this turn, so compare the complete checkpoint.
  /// An identical server definition keeps the live form and its unsubmitted edits.
  Set<String> _syncSurfaces(
    ConversationSnapshot snapshot, {
    bool keepOld = false,
  }) {
    final next = <String, Json>{
      for (final message in snapshot.a2uiMessages)
        if (message['createSurface'] case {'surfaceId': final String id})
          id: message,
    };
    final sameThread = _thread == snapshot.threadId;
    final gone = {
      for (final id in _serverSurfaces.keys)
        if (!sameThread || !next.containsKey(id)) id,
    };
    if (!keepOld) gone.forEach(_processor.model.deleteSurface);
    for (final MapEntry(:key, :value) in next.entries) {
      if (sameThread &&
          const DeepCollectionEquality().equals(_serverSurfaces[key], value)) {
        continue;
      }
      if (surface(key) != null) _processor.model.deleteSurface(key);
      if (!_known(value)) continue;
      try {
        _processor.processMessages([value]);
      } catch (error) {
        // A card that fails its catalog's checks must not stall the turn: show its fallback.
        debugPrint('[card] 卡片校验失败: $error');
        if (surface(key) != null) _processor.model.deleteSurface(key);
        _keepFallback(value);
      }
    }
    _serverSurfaces = next;
    return keepOld ? gone : const {};
  }

  Future<void> send(
    String text, {
    InputSource source = InputSource.keyboard,
  }) async {
    final value = text.trim();
    if (value.isEmpty || busy || _thread == null) return;
    await _start(
      {
        'trigger': 'text',
        if (source == InputSource.voice) 'inputSource': source.name,
      },
      text: value,
      echo: value,
    );
  }

  /// Tapping an order on the resume bar: the agent says where it stands and
  /// brings that step's card to the bottom.
  Future<void> resumeOrder(String orderId) async {
    if (busy || _thread == null) return;
    await _start({'trigger': 'resume', 'orderId': orderId});
  }

  /// Shows the tasks the broker just accepted: it says how many and the
  /// nearest start, then lists what is open.
  Future<void> deliverDelegated() async {
    final notice = delegated;
    if (notice == null || busy || _thread == null) return;
    await _start({'trigger': 'delegated', 'id': notice.id});
  }

  void _onAction(A2uiRendererAction action) {
    // Saved proposal cards may still use the old client-side cancel action.
    final name = action.name == 'client.cancelTask'
        ? 'cancelProposal'
        : action.name;
    if (name.startsWith('client.')) {
      if (action.name == 'client.send') {
        unawaited(send('${action.context['text'] ?? ''}'));
      } else {
        onClientAction?.call(action.name, action.context, action.surfaceId);
      }
      return;
    }
    if (busy || _thread == null) return;
    if (name == 'jobWrite') focusRequests++;
    final payload = action.toJson()..['name'] = name;
    final echo = switch (name) {
      'confirmProposal' || 'cancelProposal' => null,
      _ => action.userMessage,
    };
    if (echo == null) payload.remove('userMessage');
    unawaited(_start({'trigger': 'action', 'action': payload}, echo: echo));
  }

  Future<void> _start(
    Json forwarded, {
    String? text,
    String? echo,
    bool refresh = false,
  }) {
    final models = <String, Object?>{};
    // Action context already contains the submitted form values. Natural
    // language may refer to the current editor or to the review just shown.
    if (text != null) {
      final current = entries.reversed
          .map((entry) => entry.surfaceId)
          .nonNulls
          .firstOrNull;
      final active = current == null ? null : surface(current);
      final root = active?.componentsModel.get('root');
      if (active != null && root != null) {
        if (root.type == 'IntakeReview' && root.properties['state'] == 'open') {
          models['__paReview'] = active.id;
        } else if (active.sendDataModel &&
            root.properties['confirmed'] == false) {
          models[active.id] = active.dataModel.get('/');
        }
      }
    }
    final input = repository.turn(_thread!, {
      ...forwarded,
      if (models.isNotEmpty) 'dataModels': models,
    }, text: text);
    return _perform(input, echo, refresh: refresh);
  }

  Future<void> _perform(
    ag.SimpleRunAgentInput input,
    String? echo, {
    required bool refresh,
  }) async {
    final started = _clock();
    busy = true;
    typing = !refresh;
    failure = null;
    if (!refresh) turns++;
    final before = entries.length;
    final echoId = echo == null || echo.isEmpty ? null : 'local-${_local++}';
    if (echoId != null) {
      entries = [...entries, Entry(id: echoId, fromUser: true, text: echo)];
      fresh = {...fresh, echoId};
    }
    _changed();

    final script = <_Op>[];
    final segments = <String, String?>{};
    // Live playback (pa.effect): ops are played as the agent produces them, up to the first
    // card or clear (their data only comes with the final events). The final replay skips
    // the lines already shown, by message id.
    final live = StreamController<_Op>();
    final played = <String>{};
    Future<void>? player;
    var liveOpen = !refresh;
    var old = <String>{};
    void startPlayer() => player ??= _play(
      live.stream,
      started,
      echoed: echoId != null,
      before: before,
      onClear: () => old.forEach(_processor.model.deleteSurface),
    );
    ConversationSnapshot? snapshot;
    String? error, lineId;
    var fromUser = false;
    final line = StringBuffer();
    final pieces = <String>[];
    for (var attempt = 1; ; attempt++) {
      script.clear();
      segments.clear();
      try {
        await for (final event in repository.run(session, input)) {
          final json = event.toJson();
          final value = json['value'];
          switch (json['type']) {
            case 'CUSTOM' when json['name'] == 'pa.effect' && value is Map:
              final op = _liveOp(value['op']);
              if (!liveOpen || op == null) {
                liveOpen = false;
                continue;
              }
              if (op is _Line) {
                if (played.contains(op.id)) continue;
                played.add(op.id);
              }
              live.add(op);
              startPlayer();
            case 'CUSTOM' when json['name'] == 'pa.pace' && value is Map:
              script.add(
                _Pace(
                  Duration(milliseconds: (value['waitMs'] as num).toInt()),
                  value['typing'] == true,
                  (value['tokenMs'] as num?)?.toInt(),
                ),
              );
            // A step that keeps the agent busy: the typing dots show until the next line or card.
            case 'CUSTOM'
                when json['name'] == 'pa.stage' &&
                    value is Map &&
                    value['status'] == 'running':
              script.add(
                _Pace(Duration.zero, true, null, value['label'] as String?),
              );
            case 'CUSTOM' when json['name'] == 'pa.text' && value is Map:
              segments[value['messageId'] as String] =
                  value['segment'] as String?;
            case 'CUSTOM'
                when (json['name'] == 'pa.nav' ||
                        json['name'] == 'pa.invalidate') &&
                    value is Map:
              script.add(
                _Signal(
                  json['name'] as String,
                  Map<String, dynamic>.from(value),
                ),
              );
            case 'CUSTOM' when json['name'] == 'pa.clear' && value is Map:
              script.add(
                _Clear(
                  (value['ids'] as List<Object?>?)?.whereType<String>().toSet(),
                ),
              );
            case 'CUSTOM' when json['name'] == 'pa.card' && value is Map:
              script.add(
                _Card(value['id'] as String, value['surfaceId'] as String),
              );
            case 'TEXT_MESSAGE_START':
              lineId = json['messageId'] as String;
              fromUser = json['role'] == 'user';
              line.clear();
              pieces.clear();
            case 'TEXT_MESSAGE_CONTENT':
              line.write(json['delta']);
              pieces.add(json['delta'] as String);
            case 'TEXT_MESSAGE_END':
              script.add(
                _Line(
                  lineId!,
                  fromUser,
                  line.toString(),
                  List.of(pieces),
                  segments[lineId],
                ),
              );
            case 'STATE_SNAPSHOT':
              snapshot = ConversationSnapshot.fromJson(
                json['snapshot'] as Json,
              );
            case 'RUN_ERROR':
              error = json['message'] as String?;
          }
        }
      } on GatewayFailure catch (failure) {
        error = failure.message;
      } catch (_) {
        // Whether the agent ran this turn is unknown; the same run replays it if so.
      }
      if (_disposed) return;
      // The stream was cut off: check once more before asking the user to.
      if (snapshot != null || error != null || attempt == 2) break;
      await _wait(const Duration(milliseconds: 500));
      if (_disposed) return;
    }
    if (snapshot == null) {
      unawaited(live.close());
      await player;
      if (_disposed) return;
      entries = [
        for (final entry in entries)
          if (entry.id != echoId && !played.contains(entry.id)) entry,
      ];
      typing = false;
      busy = false;
      failure = (
        message: refresh
            ? '最新委托暂时读不到。当前显示上次的记录。'
            : error ?? '没收到这一步的结果，点重试核对一下。',
        retry: () => unawaited(_perform(input, echo, refresh: refresh)),
      );
      _changed();
      return;
    }
    if (refresh) {
      _restore(snapshot);
    } else {
      // Old cards stay on screen until the script reaches the point where they go.
      final clears = script.any((op) => op is _Clear);
      old = _syncSurfaces(snapshot, keepOld: clears);
      _rest(script, played).forEach(live.add);
      unawaited(live.close());
      startPlayer();
      await player;
      if (_disposed) return;
      entries = snapshot.transcript;
      placeholder = snapshot.placeholder;
      resume = snapshot.resume;
      delegated = snapshot.delegated;
      _syncSystemNotice(snapshot.systemNotice, snapshot.systemNoticeVersion);
      _syncSceneSection(snapshot);
    }
    typing = false;
    typingLabel = null;
    busy = false;
    _watchDelegated();
    unawaited(loadHistory());
    _changed();
  }

  /// A `pa.effect` op the client can play before the run ends: a pause or a line.
  /// Cards and clears return null: their surfaces only arrive with the final events.
  static _Op? _liveOp(Object? op) {
    if (op is! Map) return null;
    switch (op['op']) {
      case 'pace':
        return _Pace(
          Duration(milliseconds: (op['waitMs'] as num).toInt()),
          op['typing'] == true,
        );
      case 'text':
        final text = op['text'] as String;
        return _Line(op['id'] as String, op['role'] == 'user', text, [text]);
    }
    return null;
  }

  /// The final script minus what live playback already showed: everything up to the last
  /// line played live, except cards, clears and signals (never played live).
  static List<_Op> _rest(List<_Op> script, Set<String> played) {
    if (played.isEmpty) return script;
    final last = script.lastIndexWhere(
      (op) => op is _Line && played.contains(op.id),
    );
    return [
      for (final (i, op) in script.indexed)
        if (i > last ||
            op is! _Pace && op is! _Line ||
            op is _Line && !played.contains(op.id))
          op,
    ];
  }

  /// [echoed]: the user's bubble for this turn is already on screen.
  Future<void> _play(
    Stream<_Op> script,
    DateTime started, {
    required bool echoed,
    required int before,
    required VoidCallback onClear,
  }) async {
    var paced = false;
    int? tokenMs;
    // A running step keeps the busy bubble up through its waits until the next line or card.
    var stepRunning = false;
    await for (final op in script) {
      if (_disposed) return;
      switch (op) {
        case _Pace(:final wait, typing: final dots):
          tokenMs = op.tokenMs ?? tokenMs;
          // A pace that only sets the speed neither waits nor changes the dots.
          if (op.tokenMs != null && wait == Duration.zero && !dots) continue;
          // The first wait already began when the user acted.
          final remaining = paced ? wait : wait - _clock().difference(started);
          paced = true;
          if (op.label != null) {
            stepRunning = true;
            typingLabel = op.label;
          }
          typing = dots || stepRunning;
          _changed();
          if (remaining > Duration.zero) await _wait(remaining);
        case _Clear(:final ids):
          typing = stepRunning = false;
          typingLabel = null;
          if (ids == null) {
            entries = const [];
            fresh = {};
            sections++;
            _historyThread = null;
            unawaited(loadHistory());
          } else {
            entries = [
              for (final entry in entries.take(before))
                if (!ids.contains(entry.id)) entry,
            ];
          }
          onClear();
          echoed = false;
          _changed();
        case _Signal(:final name, :final value):
          onSignal?.call(name, value);
        case _Line(fromUser: false, :final pieces)
            when tokenMs != null && pieces.isNotEmpty:
          typing = stepRunning = false;
          typingLabel = null;
          entries = [
            ...entries,
            Entry(id: op.id, fromUser: false, text: '', segment: op.segment),
          ];
          fresh = {...fresh, op.id};
          final shown = StringBuffer();
          for (final (i, piece) in pieces.indexed) {
            shown.write(piece);
            final text = shown.toString();
            entries = [
              for (final e in entries)
                e.id == op.id ? e.copyWith(text: text) : e,
            ];
            _changed();
            if (i < pieces.length - 1 && tokenMs > 0) {
              await _wait(Duration(milliseconds: tokenMs));
            }
            if (_disposed) return;
          }
        case _Line(fromUser: true):
          typing = stepRunning = false;
          typingLabel = null;
          if (echoed) {
            echoed = false;
          } else {
            entries = [
              ...entries,
              Entry(id: op.id, fromUser: true, text: op.text),
            ];
            fresh = {...fresh, op.id};
          }
          _changed();
        case _Line():
          typing = stepRunning = false;
          typingLabel = null;
          entries = [
            ...entries,
            Entry(id: op.id, fromUser: false, text: '', segment: op.segment),
          ];
          fresh = {...fresh, op.id};
          final runes = op.text.runes.toList();
          for (var shown = 0; shown < runes.length;) {
            shown = math.min(runes.length, shown + _chunk);
            final text = String.fromCharCodes(runes.take(shown));
            entries = [
              for (final e in entries)
                e.id == op.id ? e.copyWith(text: text) : e,
            ];
            _changed();
            if (shown < runes.length) await _wait(_tick);
            if (_disposed) return;
          }
        case _Card(:final id, :final surfaceId):
          typing = stepRunning = false;
          typingLabel = null;
          entries = [
            for (final entry in entries)
              if (entry.surfaceId != surfaceId) entry,
            Entry(id: id, fromUser: false, surfaceId: surfaceId),
          ];
          fresh = {...fresh, id};
          _changed();
      }
    }
  }

  Future<PlaceResults> places(String keyword) =>
      repository.places(session, keyword);

  StreamSubscription<ConversationNotices>? _feed;
  String? _feedThread;
  Timer? _feedRetry;

  /// 订阅这个会话的委托动态：后台新接下的单直接推过来，不用等下一轮对话。
  /// 断线 2 秒后重连；服务端没有这条推送（404）就不再连。
  void _watchDelegated() {
    final thread = _thread;
    if (thread == null || _disposed || _feedThread == thread) return;
    unawaited(_feed?.cancel());
    _feedRetry?.cancel();
    _feedThread = thread;
    _feed = repository
        .notificationFeed(session, thread)
        .listen(
          (notices) {
            if (_disposed || _thread != thread) return;
            delegated = notices.delegated;
            _syncSystemNotice(notices.system, notices.systemVersion);
            _changed();
          },
          onError: (Object error) {
            if (error is GatewayFailure && error.status == 404) return;
            _retryFeed(thread);
          },
          onDone: () => _retryFeed(thread),
          cancelOnError: true,
        );
  }

  void _retryFeed(String thread) {
    if (_disposed || _feedThread != thread) return;
    _feedThread = null;
    _feedRetry = Timer(const Duration(seconds: 2), _watchDelegated);
  }

  @override
  void dispose() {
    _disposed = true;
    _feedRetry?.cancel();
    unawaited(_feed?.cancel());
    _processor.dispose();
    _archive?.dispose();
    super.dispose();
  }
}
