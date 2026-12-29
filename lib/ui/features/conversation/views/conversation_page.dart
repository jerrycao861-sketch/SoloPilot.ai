import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/glass.dart';
import '../../../core/page_kit.dart' show toast;
import '../../../core/rpx.dart';
import '../../../core/solo_pilot_mascot.dart';
import '../../../../data/services/speech.dart';
import '../../../../data/services/speech_native.dart'
    if (dart.library.js_interop) '../../../../data/services/speech_web.dart';
import '../../../../data/services/tencent_asr.dart';
import 'voice_input_panel.dart'
    if (dart.library.js_interop) 'voice_input_web.dart';

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/conversation.dart';

import '../view_models/conversation_view_model.dart';
import 'cards/card_style.dart';
import 'cards/pa_catalog.dart';
import 'cards/zhuanle/zhuanle_catalog.dart';
import '../../../core/pa_icon.dart';
import '../../../core/red_dots.dart';
import 'conversation_style.dart';
import 'typing_orb.dart';
import 'workbench_panel.dart';

class ConversationPage extends StatefulWidget {
  const ConversationPage({
    super.key,
    required this.vm,
    this.onOpenPanel,
    this.onOpenMessages,
    this.dots,
    this.realname,
  });
  final RedDots? dots;

  /// 读本人的实名资料，交给会话里的实名卡（认证通过后脱敏显示）。
  final Future<Map<String, dynamic>> Function()? realname;
  final ValueChanged<String>? onOpenPanel;
  final VoidCallback? onOpenMessages;
  final ConversationViewModel vm;

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

/// 会话里每条之间的间距（assistantPanel.vue 的 --assistant-turn-gap）。
const _turnGap = 12.0;

/// 一条吸顶胶囊占的高度（CAPSULE_ROW）。
const _capsuleRow = 52.0;

class _ConversationPageState extends State<ConversationPage> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late int _focusSeen = widget.vm.focusRequests;

  /// Off while the user reads further up, so new lines don't pull the list away.
  bool _following = true;
  bool _menu = false, _listening = false;
  bool _workbench = false;
  late int _turnsSeen = widget.vm.turns;

  /// 标题栏收起的进度：0 完整，1 只剩一行名字。
  final _collapse = ValueNotifier<double>(0);

  /// 刷新、从后台回来：只留最后一屏，前面的收进「历史会话」（refreshFold.ts）。
  Set<String> _folded = const {};
  final _rows = <String, GlobalKey>{};
  String? _rowsSig;
  bool? _restored;
  late int _sectionSeen = widget.vm.sections;
  late final AppLifecycleListener _life;

  /// 这张卡现在的位置，不含它下面的间距；没摆出来时为空。
  Rect? _cardRect(String surfaceId) {
    final entry = vm.entries
        .where((entry) => entry.surfaceId == surfaceId)
        .lastOrNull;
    final box = _rows[entry?.id]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.height <= _turnGap) {
      return null;
    }
    final size = box.size;
    return box.localToGlobal(Offset.zero) &
        Size(size.width, size.height - _turnGap);
  }

  void _foldRestored() {
    if (vm.sections != _sectionSeen) {
      _sectionSeen = vm.sections;
      _heldDelegated = null;
      _folded = const {};
      _restored = vm.sceneSection != null;
      _revealed = false;
    }
    if (vm.loading) return;
    _restored ??= vm.entries.isNotEmpty;
    if (_restored! && !vm.busy) {
      _restored = false;
      unawaited(_foldEarlier());
    }
  }

  /// 没做完的履约卡要留在外面。
  bool _unfinished(Entry entry) {
    if (entry.archived) return false;
    final id = entry.surfaceId;
    final root = id == null
        ? null
        : vm.surface(id)?.componentsModel.get('root');
    final rail = root?.properties['rail'];
    return rail is Map && rail['current'] != null;
  }

  Future<void> _foldEarlier() async {
    if (vm.firstDelegation && vm.sceneSection == null) return;
    final turns = vm.turns, sections = vm.sections;
    for (var settled = 0, i = 0; settled < 2 && i < 12; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_scroll.hasClients || vm.turns != turns) return;
      final position = _scroll.position;
      if (position.pixels >= position.maxScrollExtent) {
        settled++;
      } else {
        _scroll.jumpTo(position.maxScrollExtent);
      }
    }
    if (vm.sections != sections || _scroll.position.maxScrollExtent <= 0) {
      return;
    }
    final cut =
        MediaQuery.paddingOf(context).top +
        rpx(188) +
        (_hasTopCapsule ? _capsuleRow : 0);
    final page = context.findRenderObject();
    final lines = vm.entries;
    var first = lines.length - 1;
    while (first > 0) {
      final row = _rows[lines[first - 1].id]?.currentContext
          ?.findRenderObject();
      if (row is! RenderBox || !row.attached) break;
      if (row.localToGlobal(Offset.zero, ancestor: page).dy < cut - 1) break;
      first--;
    }
    final order = lines.lastIndexWhere(_unfinished);
    if (order >= 0) first = min(first, order);
    if (first <= 0) return;
    final inDemoScene = vm.sceneSection != null;
    setState(() {
      _folded = {
        for (final entry in lines.take(first))
          if (!inDemoScene || entry.archived) entry.id,
      };
    });
    _following = true;
    _toEnd();
  }

  /// 底部悬浮区（快捷入口 + 输入框）的高度，会话要在它上面停住。
  final _dockKey = GlobalKey();
  double _dock = rpx(88 + 4 + 104 + 36);
  InputSource _source = InputSource.keyboard;
  final SpeechInput _browser = platformSpeech();
  late final TencentAsr _asr = TencentAsr(
    () => widget.vm.repository.gateway.base,
    () => widget.vm.session.token,
  );

  /// H5: the browser recognises speech (D5); the transcript lands in the composer to edit.
  Future<void> _browserVoice() async {
    if (_listening) {
      _browser.finish();
      return;
    }
    setState(() {
      _listening = true;
      _menu = false;
    });
    try {
      final transcript = await _browser.listen();
      if (mounted && transcript != null && transcript.trim().isNotEmpty) {
        _text.value = TextEditingValue(
          text: transcript,
          selection: TextSelection.collapsed(offset: transcript.length),
        );
        _source = InputSource.voice;
      }
    } on SpeechFailure catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _voice() async {
    if (_browser.available) return _browserVoice();
    setState(() => _menu = false);
    final transcript = await showVoiceInputPanel(context, recognizer: _asr);
    if (!mounted) return;
    final text = transcript?.trim() ?? '';
    if (text.isEmpty) return;
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _source = InputSource.voice;
    _send();
  }

  void _notice(String text) => toast(context, text);

  /// 内容超出一屏之后，再往上推一个标题栏的距离就收成一行（AppScrollView 的 header 收起）。
  void _scrollHeader() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final position = _scroll.position;
    final distance = rpx(188);
    var next = 0.0;
    if (position.pixels > 0 && position.maxScrollExtent >= distance) {
      final first =
          position.viewportDimension -
          MediaQuery.paddingOf(context).top -
          distance -
          _dock;
      final end = min(first + distance, position.maxScrollExtent);
      next = clampDouble((position.pixels - (end - distance)) / distance, 0, 1);
    }
    if (next == _collapse.value) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle ||
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.transientCallbacks) {
      _collapse.value = next;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _collapse.value = next;
      });
    }
  }

  void _measureDock() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final height = _dockKey.currentContext?.size?.height;
    if (!mounted || height == null || height == _dock) return;
    setState(() => _dock = height);
    if (_following) _toEnd();
  });

  ConversationViewModel get vm => widget.vm;

  DelegatedNotice? get _visibleNotice {
    final notice = vm.delegated;
    if (notice == null) return null;
    return !notice.auto ||
            _heldDelegated == notice.id ||
            (_takingAction && !vm.busy)
        ? notice
        : null;
  }

  bool get _hasTopCapsule =>
      vm.resume.isNotEmpty || _visibleNotice != null || vm.systemNotice != null;

  @override
  void initState() {
    super.initState();
    vm.cardRect = _cardRect;
    _scroll.addListener(_scrollHeader);
    vm.addListener(_changed);
    _life = AppLifecycleListener(
      onShow: () {
        if (!vm.loading && !vm.busy) unawaited(_foldEarlier());
      },
    );
    _focus.addListener(_toggleShortcuts);
    _text.addListener(_typed);
  }

  bool _hadText = false;

  /// 输入框从空到有字、从有字到空：新任务提示在「胶囊」和「直接放进会话」之间切换。
  void _typed() {
    final has = _text.text.isNotEmpty;
    if (has == _hadText) return;
    _hadText = has;
    if (vm.delegated != null) setState(() {});
    _maybeDeliver();
  }

  void _toggleShortcuts() {
    setState(() {
      if (_focus.hasFocus) _menu = _workbench = false;
    });
    _maybeDeliver();
  }

  void _toggleWorkbench() {
    _focus.unfocus();
    setState(() => _workbench = !_workbench);
  }

  int? _requestedDelegated, _heldDelegated;

  /// 空闲时收到新任务：没在输入、没在等回复，就直接要来放进会话；正在操作时留在顶部胶囊，点了再看。
  bool get _takingAction =>
      _focus.hasFocus || _text.text.isNotEmpty || _listening || vm.busy;

  void _maybeDeliver() {
    final notice = vm.delegated;
    if (notice == null) {
      _requestedDelegated = _heldDelegated = null;
      return;
    }
    // 双胶囊已经亮相时，接回履约或退出输入都不抢走右边的未读通知。
    if (vm.resume.isNotEmpty &&
        (_heldDelegated != null || (_takingAction && !vm.busy))) {
      _heldDelegated = notice.id;
    }
    if (!notice.auto || _takingAction || _heldDelegated == notice.id) return;
    if (_requestedDelegated == notice.id || _deliverQueued) return;
    _deliverQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _deliverQueued = false;
      // 排队这一帧里可能已开始了别的一轮（如进入会话时的 enter）：那一轮结束后 _changed 会再来。
      if (!mounted ||
          vm.delegated?.id != notice.id ||
          _heldDelegated == notice.id ||
          _takingAction) {
        return;
      }
      _requestedDelegated = notice.id;
      unawaited(vm.deliverDelegated());
    });
  }

  bool _deliverQueued = false;

  @override
  void didUpdateWidget(ConversationPage old) {
    super.didUpdateWidget(old);
    if (old.vm == vm) return;
    old.vm.removeListener(_changed);
    vm.cardRect = _cardRect;
    vm.addListener(_changed);
    _focusSeen = vm.focusRequests;
    _turnsSeen = vm.turns;
    _following = true;
    _requestedDelegated = _heldDelegated = null;
  }

  void _changed() {
    _foldRestored();
    _maybeDeliver();
    if (vm.focusRequests != _focusSeen) {
      _focusSeen = vm.focusRequests;
      _focus.requestFocus();
    }
    // 用户点了卡片或发了话：哪怕正翻在上面，也要回到最新一句，不然像没反应。
    if (vm.turns != _turnsSeen) {
      _turnsSeen = vm.turns;
      _following = true;
    }
    if (_following) _toEnd();
  }

  /// Rows report their height only once laid out, so the end moves as the list nears it.
  void _toEnd([int tries = 8]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients || tries == 0) return;
      final position = _scroll.position;
      if (position.pixels >= position.maxScrollExtent) return;
      _scroll.jumpTo(position.maxScrollExtent);
      _toEnd(tries - 1);
    });
  }

  /// 会盖住「历史会话」的吸顶胶囊有几行。续接条自己留了空位，只有新任务提示会盖住。
  int get _covering => vm.resume.isEmpty && _hasTopCapsule ? 1 : 0;

  /// 「历史会话」被盖住时，在最顶上往下拉，把入口露在胶囊下面。
  bool _revealed = false;
  double _pulled = 0;

  void _pullTop(double by) {
    if (_revealed || _covering == 0) return;
    if ((_pulled += by) >= 48) setState(() => _revealed = true);
  }

  /// 往下翻走后收回空位，会话内容不跳。
  void _coverHistory() {
    final height = _covering * _capsuleRow;
    if (!_revealed || _scroll.position.pixels <= height + 240) return;
    setState(() => _revealed = false);
    _scroll.position.correctBy(-height);
  }

  bool _scrolled(ScrollNotification notification) {
    // 只看会话本身，不管卡片里横着滑的列表。
    if (notification.depth != 0) return false;
    switch (notification) {
      case ScrollStartNotification():
        _pulled = 0;
      case OverscrollNotification(:final overscroll, dragDetails: _?)
          when overscroll < 0:
        _pullTop(-overscroll);
      case ScrollUpdateNotification(:final metrics, dragDetails: _?)
          when metrics.pixels < -48:
        _pullTop(48);
      case ScrollEndNotification():
        _coverHistory();
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _following = false;
    } else if (notification is ScrollEndNotification) {
      _following = notification.metrics.extentAfter < 120;
    }
    return false;
  }

  void _send() {
    final text = _text.text;
    if (text.trim().isEmpty || vm.busy) return;
    _text.clear();
    _focus.unfocus();
    _following = true;
    vm.send(text, source: _source);
    _source = InputSource.keyboard;
    setState(() => _menu = false);
  }

  MascotMood get _headerMood {
    if (_listening) return MascotMood.listening;
    if (vm.busy || vm.typing) return MascotMood.thinking;
    return MascotMood.idle;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: vm,
    builder: (context, _) {
      final style = ConversationStyle.of(context);
      // 大段 transcript 被新快照整体替换（新用户委托 → 确认履约）时，
      // 旧 GlobalKey 会被复用到不同位置的条目；sliver 曾因此留下未布局子项
      // 并在绘制/命中时炸 `layoutOffset!`。条目集合变了就换一批 key。
      final rowsSig =
          '${vm.sections}:${vm.entries.map((entry) => entry.id).join('|')}';
      if (_rowsSig != rowsSig) {
        _rows.clear();
        _rowsSig = rowsSig;
      }
      if (vm.loadError case final error?) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error,
                style: TextStyle(fontSize: rpx(26), color: Pa.secondary),
              ),
              SizedBox(height: rpx(22)),
              PaButton(label: '重新读取', onPressed: vm.open),
            ],
          ),
        );
      }
      _measureDock();
      final top = MediaQuery.paddingOf(context).top;
      final bottom = rpx(24) + MediaQuery.paddingOf(context).bottom;
      final notice = _visibleNotice;
      if (_covering == 0) _revealed = false;
      return ColoredBox(
        color: style.canvas,
        child: CardScope(
          busy: vm.busy,
          search: vm.places,
          realname: widget.realname,
          child: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  onPointerSignal: (event) {
                    if (event is PointerScrollEvent &&
                        event.scrollDelta.dy < 0 &&
                        _scroll.position.pixels <= 2) {
                      _pullTop(48);
                    }
                  },
                  // 内容变短（切场景、收起卡片）时位置在布局里被改小，不会通知滚动监听，这里补算标题栏。
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (notification) {
                      if (notification.depth == 0) _scrollHeader();
                      return false;
                    },
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _scrolled,
                      child: ListView(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        // 标题栏和底部输入区都浮在会话上面，首尾要让出来。
                        padding: EdgeInsets.fromLTRB(
                          16,
                          top +
                              rpx(188) +
                              (vm.resume.isEmpty ? 0 : _capsuleRow) +
                              (_revealed ? _covering * _capsuleRow : 0),
                          16,
                          _dock + _turnGap,
                        ),
                        children: [
                          _History(
                            vm,
                            folded: [
                              for (final entry in vm.entries)
                                if (_folded.contains(entry.id)) entry,
                            ],
                            line: (entry) => _turn(entry, _line(entry)),
                          ),
                          for (final entry in vm.entries)
                            if (!_folded.contains(entry.id))
                              _Enter(
                                key: _rows[entry.id] ??= GlobalKey(),
                                animate: vm.fresh.contains(entry.id),
                                child: _turn(entry, _line(entry)),
                              ),
                          if (vm.typing || vm.loading)
                            Padding(
                              key: const ValueKey('typing'),
                              padding: EdgeInsets.only(bottom: _turnGap),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: _AssistantTyping(label: vm.typingLabel),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // v2.1 渐隐遮罩：与画布同色，避免顶部玻璃头像和底部语音条
              // 与滚动内容之间出现灰边接缝。
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top + rpx(188) + rpx(12),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          style.canvas,
                          style.canvas.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: _dock - 1,
                height: rpx(28),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          style.canvas.withValues(alpha: 0),
                          style.canvas,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_workbench)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _workbench = false),
                    child: const SizedBox.expand(),
                  ),
                ),
              ValueListenableBuilder(
                valueListenable: _collapse,
                builder: (context, collapse, _) => Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(collapse: collapse, mood: _headerMood),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: rpx(30)),
                        child: _TopCapsules(
                          key: ValueKey(vm.sections),
                          items: vm.resume,
                          notice: notice?.notice,
                          system: vm.systemNotice,
                          onSystem: vm.busy ? null : _toggleWorkbench,
                          onOpen: vm.busy ? null : vm.resumeOrder,
                          onNotice: vm.busy ? null : _toggleWorkbench,
                        ),
                      ),
                      if (_workbench)
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            rpx(30),
                            rpx(10),
                            rpx(30),
                            0,
                          ),
                          child: WorkbenchPanel(
                            delegated: vm.delegated,
                            system: vm.systemNotice,
                            resume: vm.resume,
                            busy: vm.busy,
                            onDelegated: () {
                              setState(() => _workbench = false);
                              unawaited(vm.deliverDelegated());
                            },
                            onSystem: () {
                              setState(() => _workbench = false);
                              unawaited(vm.showSystemNotice());
                            },
                            onResume: (item) {
                              setState(() => _workbench = false);
                              unawaited(vm.resumeOrder(item.orderId));
                            },
                            onMessages: widget.onOpenMessages == null
                                ? null
                                : () {
                                    setState(() => _workbench = false);
                                    widget.onOpenMessages!();
                                  },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ColoredBox(
                  color: style.canvas,
                  child: Column(
                    key: _dockKey,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (vm.failure case final failure?)
                        _FailureBar(
                          message: failure.message,
                          onRetry: failure.retry,
                        ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          rpx(24),
                          rpx(12),
                          rpx(24),
                          bottom,
                        ),
                        child: _composer(),
                      ),
                    ],
                  ),
                ),
              ),
              if (_menu)
                Positioned(
                  left: rpx(24),
                  right: rpx(24),
                  top: top,
                  bottom: bottom + _composerHeight + rpx(16),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SingleChildScrollView(
                      primary: false,
                      child: _phrases(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  /// 卡下面带「修改…」入口的，入口的点击区已经含了这段间距。
  Widget _turn(Entry entry, Widget child) {
    final id = entry.surfaceId;
    final root = id == null
        ? null
        : (vm.surface(id) ?? vm.archived(id))?.componentsModel.get('root');
    final chip = root?.properties['chip'];
    return _Turn(
      gap: chip is Map && chip['label'] is String ? 0 : _turnGap,
      child: child,
    );
  }

  Widget _line(Entry entry) {
    if (entry.surfaceId case final id?) {
      final surface = vm.surface(id);
      if (surface != null) {
        final card = A2uiSurface(surface: surface);
        if (vm.fresh.contains(entry.id) &&
            surface.componentsModel.get('root')?.type == 'SystemNotice') {
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Pa.primary.withValues(alpha: .22),
                  blurRadius: 16,
                ),
              ],
            ),
            child: card,
          );
        }
        return entry.archived ? AbsorbPointer(child: card) : card;
      }
      return switch (vm.fallbacks[id]) {
        final fallback? => FallbackCard(
          fallback: fallback,
          onCta: vm.busy || entry.archived ? null : (text) => vm.send(text),
        ),
        null => const SizedBox.shrink(),
      };
    }
    return entry.fromUser
        ? _UserBubble(entry.text ?? '')
        : _AssistantBubble(
            entry.text ?? '',
            summary: _summarySegments.contains(entry.segment),
          );
  }

  /// 快捷对话浮层位于输入框上方，盖住底部导航。
  Widget _phrases() => Container(
    padding: EdgeInsets.symmetric(horizontal: rpx(24), vertical: rpx(8)),
    decoration: BoxDecoration(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(24)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          offset: Offset(0, 4),
          blurRadius: 16,
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(16), rpx(16), rpx(16), rpx(8)),
          child: Text(
            '快捷对话',
            style: TextStyle(fontSize: rpx(22), color: Pa.muted),
          ),
        ),
        for (final (i, phrase) in const [
          '我明天有什么单',
          '这周赚了多少',
          '后续安排',
          '天气',
        ].indexed)
          Semantics(
            container: true,
            button: true,
            enabled: !vm.busy,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: vm.busy
                  ? null
                  : () {
                      setState(() => _menu = false);
                      vm.send(phrase);
                    },
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: rpx(16),
                  vertical: rpx(24),
                ),
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : Border(
                          top: BorderSide(color: Pa.divider, width: rpx(1)),
                        ),
                ),
                child: Row(
                  spacing: rpx(24),
                  children: [
                    PaIcon(
                      Icons.chat_bubble_outline,
                      size: rpx(30),
                      color: Pa.primary,
                    ),
                    Expanded(
                      child: Text(
                        phrase,
                        style: TextStyle(
                          fontSize: rpx(28),
                          height: 1.5,
                          color: Pa.text,
                        ),
                      ),
                    ),
                    PaIcon(Icons.arrow_upward, size: rpx(26), color: Pa.muted),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _round({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    double size = 64,
    Color? background,
    Color color = Pa.secondary,
  }) => Tooltip(
    message: tooltip,
    child: Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: rpx(size),
          height: rpx(size),
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: PaIcon(icon, size: rpx(34), color: color),
        ),
      ),
    ),
  );

  double get _composerHeight => rpx(104);

  ConversationStyle get _style => ConversationStyle.of(context);

  Widget _composer() => SizedBox(
    height: _composerHeight,
    child: Glass(
      color: _style.composerTint,
      radius: rpx(52),
      border: Border.all(color: _style.chromeBorder, width: rpx(1)),
      shadows: [
        BoxShadow(
          color: _style.chromeShadow,
          offset: Offset(0, rpx(6)),
          blurRadius: rpx(22),
        ),
      ],
      child: Padding(
        padding: EdgeInsets.only(left: rpx(32), right: rpx(16)),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('composer'),
                controller: _text,
                focusNode: _focus,
                readOnly: _listening,
                onChanged: (_) => _source = InputSource.keyboard,
                maxLength: 500,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(fontSize: rpx(28), color: _style.ink),
                decoration: InputDecoration(
                  hintText: _listening
                      ? '正在聆听，请说话…'
                      : vm.placeholder ?? '在这里输入你想跟 有余 说的话',
                  hintStyle: TextStyle(
                    fontSize: rpx(28),
                    color: _style.placeholder,
                  ),
                  // 提示只占一行，放不下就截断（旧版 App 的 input placeholder）。
                  hintMaxLines: 1,
                  border: InputBorder.none,
                  counterText: '',
                  isDense: true,
                ),
              ),
            ),
            SizedBox(width: rpx(8)),
            _round(
              tooltip: _listening ? '结束语音输入' : '语音输入',
              icon: _listening ? Icons.stop_circle_outlined : Icons.mic_none,
              onPressed: vm.busy ? null : _voice,
              color: _style.secondary,
            ),
            SizedBox(width: rpx(8)),
            ValueListenableBuilder(
              valueListenable: _text,
              builder: (context, value, _) => value.text.trim().isEmpty
                  ? _round(
                      tooltip: _menu ? '收起快捷对话' : '快捷对话',
                      icon: _menu ? Icons.close : Icons.menu,
                      onPressed: () {
                        _focus.unfocus();
                        setState(() => _menu = !_menu);
                      },
                      background: _menu ? _style.ink : null,
                      color: _menu ? _style.canvas : _style.secondary,
                    )
                  : _round(
                      tooltip: '发送',
                      icon: Icons.arrow_upward,
                      size: rpx(134),
                      onPressed: vm.busy ? null : _send,
                      background: vm.busy
                          ? _style.sendDisabledBackground
                          : _style.sendBackground,
                      color: vm.busy
                          ? _style.sendDisabledForeground
                          : _style.onSend,
                    ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _asr.close();
    vm.removeListener(_changed);
    _life.dispose();
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    _collapse.dispose();
    super.dispose();
  }
}

/// 磨砂标题栏：盖在会话上，往上翻时头像淡出，收成一行名字。
class _Header extends StatelessWidget {
  const _Header({required this.collapse, required this.mood});
  final double collapse;
  final MascotMood mood;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final shown = 1 - collapse;
    final style = ConversationStyle.of(context);
    return SizedBox(
      height: top + rpx(188 - 100 * collapse),
      child: Glass(
        color: style.headerTint,
        radius: 0,
        blur: 24,
        border: Border(bottom: BorderSide(color: style.hairline, width: .6)),
        shadows: [
          BoxShadow(
            color: style.chromeShadow,
            offset: const Offset(0, 6),
            blurRadius: 22,
          ),
        ],
        child: Padding(
          padding: EdgeInsets.only(top: top),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: rpx((84 + 8) * shown),
                child: OverflowBox(
                  minHeight: 0,
                  maxHeight: rpx(92),
                  alignment: Alignment.topCenter,
                  child: Opacity(
                    opacity: shown,
                    child: Transform.scale(
                      scale: shown,
                      alignment: Alignment.topCenter,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: style.chromeShadow,
                              offset: const Offset(0, 6),
                              blurRadius: 22,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: SizedBox.square(
                            dimension: rpx(84),
                            child: SoloPilotMascot(
                              variant: MascotVariant.icon,
                              showIconBackground: false,
                              mood: mood,
                              size: rpx(84),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                '有余',
                style: TextStyle(
                  color: style.ink,
                  fontSize: rpx(26),
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FailureBar extends StatelessWidget {
  const _FailureBar({required this.message, required this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      margin: EdgeInsets.symmetric(horizontal: rpx(24)),
      padding: EdgeInsets.fromLTRB(rpx(30), rpx(8), rpx(14), rpx(8)),
      decoration: BoxDecoration(
        color: const Color(0xfffff0ed),
        borderRadius: BorderRadius.circular(rpx(24)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: rpx(24), color: Color(0xff8f261b)),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    ),
  );
}

/// 会话里的一条：下面留 [gap]；不显示内容的卡不占位置。
class _Turn extends SingleChildRenderObjectWidget {
  const _Turn({super.key, required this.gap, required super.child});
  final double gap;

  @override
  _RenderTurn createRenderObject(BuildContext context) => _RenderTurn(gap);

  @override
  void updateRenderObject(BuildContext context, _RenderTurn turn) =>
      turn.gap = gap;
}

class _RenderTurn extends RenderProxyBox {
  _RenderTurn(this._gap);
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  Size _pad(Size size) =>
      size.height == 0 ? size : Size(size.width, size.height + _gap);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_pad(child!.getDryLayout(constraints)));

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(_pad(child!.size));
  }
}

/// 「历史会话」：之前各段对话，默认收起，卡片只能看。
class _History extends StatefulWidget {
  const _History(this.vm, {required this.folded, required this.line});
  final ConversationViewModel vm;

  /// 这一段里收起来的内容：展开时原样放回，仍可以操作。
  final List<Entry> folded;
  final Widget Function(Entry entry) line;
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> with AutomaticKeepAliveClientMixin {
  var _open = false;
  late int _count = widget.folded.length;

  @override
  bool get wantKeepAlive => _open;

  late int _section = widget.vm.sections;

  /// 会话重新开始（切场景）：刚收进来的内容跟着折起来。
  void _fold() {
    final count = widget.folded.length;
    if (_section == widget.vm.sections && count <= _count) return;
    _section = widget.vm.sections;
    _count = count;
    _open = false;
  }

  Widget _line(Entry entry) {
    return switch (entry.surfaceId) {
      final id? => switch (widget.vm.archived(id)) {
        final surface? => AbsorbPointer(child: A2uiSurface(surface: surface)),
        null => const SizedBox.shrink(),
      },
      null =>
        entry.fromUser
            ? _UserBubble(entry.text ?? '')
            : _AssistantBubble(entry.text ?? ''),
    };
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final vm = widget.vm;
    _fold();
    if (vm.history.isEmpty && !vm.historyFailed && widget.folded.isEmpty) {
      return SizedBox(height: rpx(16));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          button: true,
          expanded: _open,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() => _open = !_open);
              updateKeepAlive();
              if (_open && vm.history.isEmpty) vm.loadHistory();
            },
            child: SizedBox(
              height: rpx(82),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: rpx(12),
                children: [
                  Text(
                    '历史会话',
                    style: TextStyle(
                      fontSize: rpx(24),
                      color: Color(0xff919191),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? .5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const CustomPaint(
                      size: Size(8, 5),
                      painter: _Caret(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open) ...[
          if (vm.historyLoading || vm.historyFailed || vm.historyBefore != null)
            TextButton(
              onPressed: vm.historyLoading
                  ? null
                  : () => vm.loadHistory(older: vm.historyBefore != null),
              child: Text(
                vm.historyLoading
                    ? '正在加载历史'
                    : vm.historyFailed
                    ? '历史加载失败，点这里重试'
                    : '查看更早的',
                style: TextStyle(fontSize: rpx(22), color: Pa.muted),
              ),
            ),
          for (final entry in vm.history)
            _Turn(key: ValueKey(entry.id), gap: _turnGap, child: _line(entry)),
          for (final entry in widget.folded)
            KeyedSubtree(key: ValueKey(entry.id), child: widget.line(entry)),
        ],
      ],
    );
  }
}

class _Caret extends CustomPainter {
  const _Caret();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0),
    Paint()
      ..color = const Color(0xff919191)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2,
  );

  @override
  bool shouldRepaint(_Caret old) => false;
}

/// 用总结气泡（AssistantSummaryBubble.vue）的那几句：挑活结果、首批锁定提醒、福利任务、承诺超时。
const _summarySegments = {
  'bundle',
  'bundle-lock',
  'welfare',
  'promise-expired',
};

/// 总结气泡里要突出的数：金额用主色、18 号；「3 个活」「2 小时」这类数字照常（AssistantSummaryBubble.vue）。
final _summaryParts = RegExp(
  r'(¥\d+(?:\.\d+)?|\d+(?:\.\d+)?\s*(?:单已全部开放|个活|个任务|小时|分钟))',
);

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble(this.text, {this.summary = false});
  final String text;
  final bool summary;

  @override
  Widget build(BuildContext context) {
    final style = ConversationStyle.of(context);
    final base = TextStyle(fontSize: rpx(26), height: 1.6, color: style.ink);
    return Align(
      alignment: Alignment.centerLeft,
      child: summary
          ? Text.rich(
              TextSpan(
                style: base,
                children: [
                  for (final part in _split(text))
                    TextSpan(
                      text: part,
                      style: part.startsWith('¥')
                          ? TextStyle(
                              color: style.accentCoral,
                              fontSize: rpx(32),
                            )
                          : null,
                    ),
                ],
              ),
            )
          : Text(text, style: base),
    );
  }

  static List<String> _split(String text) {
    final out = <String>[];
    var at = 0;
    for (final m in _summaryParts.allMatches(text)) {
      if (m.start > at) out.add(text.substring(at, m.start));
      out.add(m[0]!);
      at = m.end;
    }
    if (at < text.length) out.add(text.substring(at));
    return out;
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = ConversationStyle.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .82,
        ),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: rpx(26), vertical: rpx(18)),
          decoration: BoxDecoration(
            color: style.userBubble,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(rpx(38)),
              topRight: Radius.circular(rpx(38)),
              bottomLeft: Radius.circular(rpx(38)),
              bottomRight: Radius.circular(rpx(12)),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(fontSize: rpx(26), height: 1.6, color: style.ink),
          ),
        ),
      ),
    );
  }
}

/// 通知共用一行。系统消息到达后，左侧已有入口先收合，再从右侧切入。
class _TopCapsules extends StatefulWidget {
  const _TopCapsules({
    super.key,
    required this.items,
    required this.notice,
    required this.onOpen,
    required this.onNotice,
    required this.system,
    required this.onSystem,
  });

  final List<ResumeItem> items;
  final String? notice;
  final void Function(String orderId)? onOpen;
  final VoidCallback? onNotice;
  final SystemNotice? system;
  final VoidCallback? onSystem;

  bool get paired => items.isNotEmpty && notice != null;

  @override
  State<_TopCapsules> createState() => _TopCapsulesState();
}

class _TopCapsulesState extends State<_TopCapsules>
    with TickerProviderStateMixin {
  static const _size = 46.0;
  static const _gap = 8.0;
  static const _shrinkDuration = Duration(milliseconds: 260);
  static const _slideDuration = Duration(milliseconds: 280);
  static const _split = 260 / (260 + 280);
  late final _motion = AnimationController(
    vsync: this,
    duration: _shrinkDuration + _slideDuration,
  );
  late final _systemMotion = AnimationController(
    vsync: this,
    duration: _shrinkDuration + _slideDuration,
  );
  bool _picking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate();
    _animateSystem();
  }

  @override
  void didUpdateWidget(_TopCapsules oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length < 2) _picking = false;
    if (widget.paired != oldWidget.paired) _animate();
    if ((widget.system == null) != (oldWidget.system == null)) {
      _animateSystem();
    }
  }

  void _animate() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = widget.paired ? 1 : 0;
    } else if (widget.paired) {
      _motion.forward();
    } else {
      // 通知读完后只剩左边这一条，直接开始展开。
      _motion.value = min(_motion.value, _split);
      _motion.animateBack(0, duration: _shrinkDuration);
    }
  }

  void _animateSystem() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _systemMotion.value = widget.system == null ? 0 : 1;
    } else if (widget.system != null) {
      _systemMotion.forward();
    } else {
      _systemMotion.value = min(_systemMotion.value, _split);
      _systemMotion.animateBack(0, duration: _shrinkDuration);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _systemMotion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final notice = widget.notice;
    final system = widget.system;
    if (items.isEmpty && notice == null && system == null) {
      return const SizedBox.shrink();
    }
    final single = items.length == 1 ? items.single : null;
    final onOpen = widget.onOpen;
    final leftCount = (items.isEmpty ? 0 : 1) + (notice == null ? 0 : 1);
    return Padding(
      padding: EdgeInsets.only(top: rpx(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: Listenable.merge([_motion, _systemMotion]),
              builder: (context, _) {
                final shrink = const Interval(
                  0,
                  _split,
                  curve: Curves.easeOutCubic,
                ).transform(_motion.value);
                final slide = const Interval(
                  _split,
                  1,
                  curve: Curves.easeOutCubic,
                ).transform(_motion.value);
                final gather = const Interval(
                  0,
                  _split,
                  curve: Curves.easeOutCubic,
                ).transform(_systemMotion.value);
                final systemSlide = leftCount == 0
                    ? 1.0
                    : const Interval(
                        _split,
                        1,
                        curve: Curves.easeOutCubic,
                      ).transform(_systemMotion.value);
                final fulfillmentWidth =
                    box.maxWidth * (1 - shrink) + _size * shrink;
                final orderStart = items.isEmpty ? 0.0 : _size + _gap;
                final gatheredOrderStart = items.isEmpty ? 0.0 : _size;
                final orderLeft =
                    orderStart + (gatheredOrderStart - orderStart) * gather;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const SizedBox(height: _size, width: double.infinity),
                    if (items.isNotEmpty)
                      SizedBox(
                        width: fulfillmentWidth * (1 - gather) + _size * gather,
                        child: _ResumeEntry(
                          glow: true,
                          item: single,
                          count: items.length,
                          compact: max(shrink, gather) > .2,
                          overlap: 4 * gather,
                          onTap: onOpen == null
                              ? null
                              : () => single != null
                                    ? onOpen(single.orderId)
                                    : setState(() => _picking = !_picking),
                        ),
                      ),
                    if (notice != null && (items.isEmpty || slide > 0))
                      Positioned(
                        left: orderLeft,
                        width:
                            (box.maxWidth - orderStart) * (1 - gather) +
                            _size * gather,
                        top: 0,
                        child: IgnorePointer(
                          ignoring: items.isNotEmpty && slide < 1,
                          child: ExcludeSemantics(
                            excluding: items.isNotEmpty && slide < 1,
                            child: FractionalTranslation(
                              translation: Offset(
                                items.isEmpty ? 0 : 1.12 * (1 - slide),
                                0,
                              ),
                              child: Opacity(
                                opacity: items.isEmpty ? 1 : slide,
                                child: _ResumeEntry(
                                  glow: true,
                                  label: notice,
                                  compact: gather > .2,
                                  overlap: 4 * gather,
                                  onTap: widget.onNotice,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (system != null && systemSlide > 0)
                      Positioned(
                        left: leftCount * _size,
                        right: 0,
                        top: 0,
                        child: IgnorePointer(
                          ignoring: systemSlide < 1,
                          child: ExcludeSemantics(
                            excluding: systemSlide < 1,
                            child: FractionalTranslation(
                              translation: Offset(1.12 * (1 - systemSlide), 0),
                              child: Opacity(
                                opacity: systemSlide,
                                child: _ResumeEntry(
                                  glow: true,
                                  label: system.title,
                                  system: true,
                                  overlap: leftCount == 0 ? 0 : 4,
                                  onTap: widget.onSystem,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          if (_picking)
            for (final item in items)
              Padding(
                padding: EdgeInsets.only(top: rpx(12)),
                child: _ResumeEntry(
                  item: item,
                  onTap: onOpen == null
                      ? null
                      : () {
                          setState(() => _picking = false);
                          onOpen(item.orderId);
                        },
                ),
              ),
        ],
      ),
    );
  }
}

class _ResumeEntry extends StatelessWidget {
  const _ResumeEntry({
    this.item,
    this.count = 0,
    this.glow = false,
    this.compact = false,
    this.label,
    this.system = false,
    this.overlap = 0,
    this.onTap,
  });

  /// 整行一句话（新任务提示）；没有时按 [item] 显示「标题 · 时段 · 状态」。
  final String? label;
  final ResumeItem? item;
  final int count;
  final bool glow;
  final bool compact;
  final bool system;
  final double overlap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final item = this.item;
    final notice = label != null && !system;
    final style = ConversationStyle.of(context);
    final meta = item == null
        ? '$count 单'
        : '${item.schedule == null ? '' : '· ${item.schedule} '}· ${item.status}';
    return Semantics(
      button: true,
      enabled: onTap != null,
      excludeSemantics: compact || system,
      onTap: compact || system ? onTap : null,
      label: compact || system
          ? label ??
                (item == null ? '接回履约，$count 单' : '接回履约，${item.title} $meta')
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // 收起成圆球时不再向外扩：口径和胶囊一样高（46），否则白底会比胶囊大一圈。
            Positioned(
              left: compact ? 0 : -overlap,
              right: compact || system ? 0 : -overlap,
              top: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: style.chrome,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: style.chromeBorder, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: style.chromeShadow,
                      blurRadius: 22,
                      offset: const Offset(0, 6),
                    ),
                    if (glow)
                      BoxShadow(
                        color: style.chromeShadow,
                        blurRadius: 28,
                        offset: const Offset(0, 8),
                      ),
                  ],
                ),
              ),
            ),
            Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: EdgeInsets.fromLTRB(7, 5, compact ? 7 : 12, 5),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: notice ? style.goldTint : style.subtle,
                      shape: BoxShape.circle,
                    ),
                    child: PaIcon(
                      system
                          ? Icons.notifications_none
                          : notice
                          ? Icons.lightbulb_outline
                          : Icons.assignment_outlined,
                      size: 15,
                      color: notice ? style.goldInk : style.ink,
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 8),
                    // 标题能放多长放多长，时段和状态不折行；剩下的空白留在箭头前。
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              label ?? item?.title ?? '履约中的任务',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: style.ink,
                              ),
                            ),
                          ),
                          if (label == null) ...[
                            const SizedBox(width: 8),
                            Text(
                              meta,
                              style: TextStyle(
                                fontSize: 13,
                                color: style.secondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (system)
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: style.accentCoral,
                          shape: BoxShape.circle,
                        ),
                      ),
                    PaIcon(
                      Icons.keyboard_arrow_down,
                      size: 18,
                      color: style.secondary,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 处理中气泡（AssistantTyping.vue）：一个 28px 的小球加一句话。平时是「思考分析中...」（条纹球），
/// 服务端给了步骤名（如挑活的「执行操作中...」）就显示它，球换成点阵。剧本默认的「处理中」按平时算。
class _AssistantTyping extends StatelessWidget {
  const _AssistantTyping({this.label});
  final String? label;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    final executing = label != null && label != '处理中';
    final text = executing ? label : '思考分析中...';
    final style = ConversationStyle.of(context);
    return Semantics(
      label: text,
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingOrb(executing: executing, color: style.typingOrb),
          SizedBox(width: rpx(14)),
          Text(
            text,
            style: TextStyle(
              fontSize: rpx(24),
              height: 1.6,
              color: style.secondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// New lines rise in once; restored ones are simply there.
class _Enter extends StatefulWidget {
  const _Enter({super.key, required this.animate, required this.child});
  final bool animate;
  final Widget child;

  @override
  State<_Enter> createState() => _EnterState();
}

class _EnterState extends State<_Enter> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: widget.animate ? 0 : 1,
  )..forward();

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _controller,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, .06),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut)),
      child: widget.child,
    ),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
