import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/rpx.dart';
import '../../../data/services/open_url.dart';
import '../../../data/services/platform_speech.dart';
import '../../core/solo_pilot_mascot.dart';
import '../../../data/solo_store.dart';
import 'solo_cards.dart';
import 'solo_onboarding.dart';
import 'solo_ui.dart';

/// The P0 conversation: gallery-white canvas, unframed AI text and warm-grey
/// user bubbles. All three scripted outcomes render as structured cards whose
/// buttons write the single Store; onboarding sits inline as a 3-step card.
class SoloChatPage extends StatefulWidget {
  const SoloChatPage({
    super.key,
    required this.store,
    required this.onOpenTask,
    required this.onOpenSchedule,
  });

  final SoloStore store;
  final void Function(String taskId) onOpenTask;
  final VoidCallback onOpenSchedule;

  @override
  State<SoloChatPage> createState() => _SoloChatPageState();
}

class _SoloChatPageState extends State<SoloChatPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final SpeechInput _speech = platformSpeech();
  bool _menu = false;
  bool _listening = false;
  String? _hint;
  Timer? _hintTimer;

  SoloStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
    _input.addListener(_onInput);
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToEnd());
  }

  void _onInput() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
    _input.removeListener(_onInput);
    _hintTimer?.cancel();
    if (_listening) _speech.finish();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _toEnd();
    });
  }

  void _jumpToEnd() {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  void _toEnd() {
    if (!_scroll.hasClients) return;
    final target = _scroll.position.maxScrollExtent;
    if ((target - _scroll.position.pixels).abs() < 4) return;
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  void _showHint(String text) {
    _hintTimer?.cancel();
    if (!mounted) return;
    setState(() => _hint = text);
    _hintTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _hint = null);
    });
  }

  /// Reference-style mic: browser speech recognition fills the composer so the
  /// transcript stays editable before sending. Unsupported browsers get a
  /// small inline hint instead of a dead control.
  Future<void> _voice() async {
    if (_listening) {
      _speech.finish();
      return;
    }
    if (!_speech.available) {
      _showHint('当前浏览器不支持语音输入，可以直接用文字输入');
      return;
    }
    if (store.chatBusy) return;
    setState(() {
      _listening = true;
      _menu = false;
      _hint = '正在听，请直接说话…';
    });
    try {
      final heard = await _speech.listen();
      if (!mounted) return;
      if (heard != null && heard.trim().isNotEmpty) {
        _input.text = heard.trim();
        _input.selection = TextSelection.collapsed(offset: _input.text.length);
        _focus.requestFocus();
        setState(() => _hint = null);
      } else {
        _showHint('没有听清，再说一次，或直接输入文字');
      }
    } on SpeechFailure catch (e) {
      if (mounted) _showHint(e.message);
    } catch (_) {
      if (mounted) _showHint('语音识别暂不可用，请使用文字输入');
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || store.chatBusy) return;
    if (_listening) _speech.finish();
    if (preset == null) _input.clear();
    setState(() {
      _menu = false;
      _hint = null;
    });
    unawaited(store.submitText(text));
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final rows = <Widget>[];
    for (var i = 0; i < store.chat.length; i++) {
      rows.add(_message(store.chat[i]));
      if (i == 0) {
        rows.add(
          Padding(
            padding: EdgeInsets.only(top: rpx(4), bottom: rpx(24)),
            child: store.onboarded
                ? OnboardingSummaryCard(store: store)
                : OnboardingCard(store: store),
          ),
        );
      }
    }
    if (store.chat.isEmpty && !store.onboarded) {
      rows.add(OnboardingCard(store: store));
    }
    if (store.chatBusy) rows.add(const _TypingRow());

    return Column(
      children: [
        SizedBox(height: top + 16),
        Padding(
          padding: EdgeInsets.only(bottom: rpx(4)),
          child: Column(
            children: [
              SizedBox.square(
                dimension: 56,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x10201c16),
                        offset: Offset(0, 4),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: SoloPilotMascot(
                    variant: MascotVariant.icon,
                    size: 56,
                    showIconBackground: false,
                    interactive: false,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '有余',
                    style: TextStyle(
                      fontSize: rpx(26),
                      fontWeight: FontWeight.w800,
                      color: SoloColor.ink,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xff2d9b95),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
            children: rows,
          ),
        ),
        if (_menu) _quickMenu(),
        _composer(),
      ],
    );
  }

  List<Map<String, dynamic>> _sourcesOf(SoloChatMessage m) {
    final raw = m.data['sources'];
    if (raw is! List) return const [];
    final out = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final index = map['index'] is num ? (map['index'] as num).toInt() : 0;
      final url = '${map['url'] ?? ''}';
      final uri = Uri.tryParse(url);
      if (index <= 0 ||
          uri == null ||
          !(uri.scheme == 'http' || uri.scheme == 'https')) {
        continue;
      }
      out.add(map);
    }
    out.sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
    return out;
  }

  SoloMemory? _memoryById(String id) {
    for (final memory in store.learnedMemory) {
      if (memory.id == id) return memory;
    }
    return null;
  }

  String _shortSourceTitle(String raw) {
    final text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    final runes = text.runes.toList();
    if (runes.length <= 10) return text;
    return '${String.fromCharCodes(runes.take(10))}…';
  }

  Widget _sourcesStrip(List<Map<String, dynamic>> sources) => Padding(
    padding: EdgeInsets.only(top: rpx(8)),
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: rpx(10), vertical: rpx(7)),
      decoration: BoxDecoration(
        color: SoloColor.soft,
        borderRadius: BorderRadius.circular(rpx(10)),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: rpx(2),
        runSpacing: rpx(2),
        children: [
          Text(
            '参考：',
            style: TextStyle(fontSize: rpx(21), color: SoloColor.muted),
          ),
          for (var i = 0; i < sources.length; i++) ...[
            if (i > 0)
              Text(
                '·',
                style: TextStyle(fontSize: rpx(21), color: SoloColor.muted),
              ),
            Semantics(
              button: true,
              label: '参考来源：${sources[i]['title'] ?? ''}',
              child: InkWell(
                onTap: () => openExternal('${sources[i]['url']}'),
                child: Text(
                  '[${sources[i]['index']}] ${_shortSourceTitle('${sources[i]['title'] ?? ''}')}',
                  style: TextStyle(
                    fontSize: rpx(21),
                    height: 1.25,
                    color: SoloColor.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _memoryHint(SoloChatMessage m, SoloMemory memory) => Padding(
    padding: EdgeInsets.only(top: rpx(8)),
    child: Container(
      padding: EdgeInsets.fromLTRB(rpx(11), rpx(5), rpx(6), rpx(5)),
      decoration: BoxDecoration(
        color: SoloColor.tealSoft,
        borderRadius: BorderRadius.circular(rpx(10)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: '✦ 已记住：${memory.content}',
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: rpx(17),
                    color: SoloColor.teal,
                  ),
                  SizedBox(width: rpx(5)),
                  Expanded(
                    child: Text(
                      '已记住：${memory.content}',
                      style: TextStyle(
                        fontSize: rpx(21),
                        height: 1.35,
                        color: SoloColor.teal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Semantics(
            button: true,
            label: '撤销已记住：${memory.content}',
            child: InkWell(
              onTap: () => store.undoMemoryAdded(m.id),
              borderRadius: BorderRadius.circular(rpx(8)),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: rpx(10),
                  vertical: rpx(5),
                ),
                child: Text(
                  '撤销',
                  style: TextStyle(
                    fontSize: rpx(21),
                    fontWeight: FontWeight.w700,
                    color: SoloColor.teal,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _assistantMessage(SoloChatMessage m) {
    final sources = _sourcesOf(m);
    SoloMemory? remembered;
    final added = m.data['memoryAdded'];
    if (added is Map) {
      remembered = _memoryById('${added['id'] ?? ''}');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          m.text,
          style: const TextStyle(
            fontSize: 15,
            height: 1.62,
            color: SoloColor.ink,
          ),
        ),
        if (sources.isNotEmpty) _sourcesStrip(sources),
        if (remembered != null) _memoryHint(m, remembered),
      ],
    );
  }

  Widget _message(SoloChatMessage m) {
    if (m.fromUser) {
      return Padding(
        padding: EdgeInsets.only(bottom: rpx(22)),
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .82,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: rpx(24),
                vertical: rpx(17),
              ),
              decoration: BoxDecoration(
                color: SoloColor.userBubble,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(rpx(34)),
                  topRight: Radius.circular(rpx(34)),
                  bottomLeft: Radius.circular(rpx(34)),
                  bottomRight: Radius.circular(rpx(12)),
                ),
              ),
              child: Text(
                m.text,
                style: TextStyle(
                  fontSize: rpx(26),
                  height: 1.6,
                  color: SoloColor.ink,
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (m.kind == 'assistant') {
      return Padding(
        padding: EdgeInsets.only(bottom: rpx(22)),
        child: _assistantMessage(m),
      );
    }
    final taskId = '${m.data['taskId'] ?? ''}';
    final task = store.taskById(taskId);
    final paid = task?.status == taskSettled;
    final card = switch (m.kind) {
      'opportunity' => OpportunityCard(
        message: m,
        onConfirm: () {
          store.confirmOpportunity(m.id);
        },
        onDismiss: () {
          store.dismissOpportunity(m.id);
        },
        onDismissReason: (reason) {
          store.addDismissReason(m.id, reason);
        },
        onSkipDismiss: () {
          store.skipDismissReason(m.id);
        },
        onOpenTask: () {
          if (taskId.isNotEmpty) widget.onOpenTask(taskId);
        },
        onRefreshMarket: () => store.refreshMarketQuote(m.id),
      ),
      'guardrail' => GuardrailCard(
        message: m,
        onGenerateScript: () {
          store.showGuardrailScript(m.id);
        },
        onKeep: () {
          store.keepGuardrail(m.id);
        },
      ),
      'arrears' => ArrearsCard(
        message: m,
        paid: paid,
        onSetReminder: () {
          store.addArrearsReminder(m.id);
        },
        onOpenTask: () {
          if (taskId.isNotEmpty) widget.onOpenTask(taskId);
        },
        onOpenSchedule: () => widget.onOpenSchedule(),
      ),
      _ => const SizedBox.shrink(),
    };
    return Padding(
      padding: EdgeInsets.only(bottom: rpx(24)),
      child: card,
    );
  }

  Widget _quickMenu() => Container(
    margin: EdgeInsets.fromLTRB(rpx(24), 0, rpx(24), rpx(8)),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(rpx(22)),
      border: Border.all(color: SoloColor.hairline),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14201c16),
          offset: Offset(0, 6),
          blurRadius: 22,
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(20), rpx(12), rpx(10), rpx(4)),
          child: Row(
            children: [
              Text(
                '快捷对话',
                style: TextStyle(
                  fontSize: rpx(21),
                  color: SoloColor.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Semantics(
                button: true,
                label: '收起快捷对话',
                child: InkWell(
                  borderRadius: BorderRadius.circular(rpx(12)),
                  onTap: () => setState(() => _menu = false),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: rpx(8),
                      vertical: rpx(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '收起快捷对话',
                          style: TextStyle(
                            fontSize: rpx(20),
                            color: SoloColor.secondary,
                          ),
                        ),
                        SizedBox(width: rpx(2)),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: rpx(22),
                          color: SoloColor.secondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final (i, phrase) in const [
          '看看本周排期',
          '本月赚了多少',
          '有哪笔尾款待收',
          '帮我体检一个报价',
        ].indexed)
          Semantics(
            button: true,
            enabled: !store.chatBusy,
            child: InkWell(
              onTap: store.chatBusy ? null : () => _send(phrase),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: rpx(20),
                  vertical: rpx(17),
                ),
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : Border(top: BorderSide(color: SoloColor.hairline)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        phrase,
                        style: TextStyle(
                          fontSize: rpx(24),
                          color: SoloColor.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.north_east_rounded,
                      size: rpx(19),
                      color: SoloColor.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _composer() {
    final enabled = !store.chatBusy;
    final hasText = _input.text.trim().isNotEmpty;
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(rpx(28), rpx(6), rpx(28), rpx(10)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_hint != null)
            Padding(
              padding: EdgeInsets.only(bottom: rpx(8)),
              child: Text(
                _hint!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: rpx(20),
                  color: SoloColor.secondary,
                  height: 1.4,
                ),
              ),
            ),
          Container(
            constraints: BoxConstraints(minHeight: rpx(104)),
            padding: EdgeInsets.only(left: rpx(24), right: rpx(8)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(rpx(52)),
              border: Border.all(color: SoloColor.hairline),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0c201c16),
                  offset: Offset(0, 3),
                  blurRadius: 16,
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    focusNode: _focus,
                    enabled: enabled,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    cursorColor: SoloColor.ink,
                    style: TextStyle(fontSize: rpx(25), color: SoloColor.ink),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: rpx(14)),
                      hintText: '问问有余，或说说想接的活...',
                      hintStyle: TextStyle(
                        fontSize: rpx(25),
                        color: const Color(0xffaaa69e),
                      ),
                    ),
                  ),
                ),
                if (hasText)
                  _pillButton(
                    icon: Icons.arrow_upward_rounded,
                    label: '发送',
                    color: enabled ? SoloColor.ink : SoloColor.muted,
                    iconColor: Colors.white,
                    filled: true,
                    onTap: enabled ? () => _send() : null,
                  )
                else
                  _pillButton(
                    icon: _listening
                        ? Icons.mic_rounded
                        : Icons.mic_none_rounded,
                    label: _listening ? '停止语音输入' : '语音输入',
                    color: _listening ? SoloColor.coral : SoloColor.secondary,
                    onTap: enabled ? _voice : null,
                  ),
                _pillButton(
                  icon: _menu ? Icons.close_rounded : Icons.menu_rounded,
                  label: _menu ? '收起快捷对话' : '快捷对话',
                  color: SoloColor.secondary,
                  onTap: () => setState(() => _menu = !_menu),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    required Color color,
    Color? iconColor,
    bool filled = false,
  }) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    child: InkWell(
      borderRadius: BorderRadius.circular(rpx(34)),
      onTap: onTap,
      child: Container(
        width: rpx(72),
        height: rpx(72),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? color : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: rpx(40), color: iconColor ?? color),
      ),
    ),
  );
}

class _TypingRow extends StatelessWidget {
  const _TypingRow();

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: rpx(22)),
    child: Row(
      children: [
        SizedBox(
          width: rpx(28),
          height: rpx(28),
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: SoloColor.ink,
          ),
        ),
        SizedBox(width: rpx(12)),
        Text(
          '正在整理…',
          style: TextStyle(fontSize: rpx(23), color: SoloColor.secondary),
        ),
      ],
    ),
  );
}
