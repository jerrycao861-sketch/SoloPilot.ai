import 'dart:async';
import 'dart:convert';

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

  // ---- progressive reveal -------------------------------------------------
  // The Store stays the single source of truth (messages are written at once).
  // The chat view reveals them like a real conversation: loading -> greeting
  // typewriter -> onboarding card -> restored history -> new reply/cards one
  // by one. Every timer is cancelled on dispose.
  final Set<String> _revealed = <String>{};
  final Set<String> _queued = <String>{};
  final List<String> _queue = <String>[];
  final Set<String> _initialIds = <String>{};
  String? _typingId;
  int _typingRunes = 0;
  Timer? _entranceTimer;
  Timer? _revealTimer;
  Timer? _typingTimer;
  bool _entranceLoading = true;
  bool _onboardingShown = false;
  bool _needOnboarding = true;
  bool _entranceDone = false;
  bool _revealBusy = false;

  // Card content is held at its previous snapshot while a freshly added
  // assistant bubble is still revealing; the card updates only after the agent
  // has spoken. This covers confirm / keep / reminder / guardrail-script actions.
  final Map<String, Map<String, dynamic>> _cardSnapshots = {};
  final Set<String> _heldCards = <String>{};

  SoloStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.deferOnboardingVisuals = true;
    store.addListener(_onStore);
    _input.addListener(_onInput);
    for (final m in store.chat) {
      _queue.add(m.id);
      _queued.add(m.id);
      _initialIds.add(m.id);
    }
    _needOnboarding = store.chat.isNotEmpty || !store.onboarded;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // This is content loading (not a decorative transition), so it is kept
      // even when the OS asks for reduced motion.
      // A short "connecting" beat makes the login -> chat handoff feel real
      // instead of dropping a fully rendered page on top of the user.
      _entranceTimer = Timer(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        setState(() => _entranceLoading = false);
        _advanceReveal();
      });
    });
  }

  void _onInput() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    store.deferOnboardingVisuals = false;
    store.removeListener(_onStore);
    _input.removeListener(_onInput);
    _hintTimer?.cancel();
    _entranceTimer?.cancel();
    _revealTimer?.cancel();
    _typingTimer?.cancel();
    if (_listening) _speech.finish();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    _syncRevealWithStore();
    _toEndSoon();
  }

  Map<String, dynamic> _copyCardData(Map<String, dynamic> data) =>
      Map<String, dynamic>.from(jsonDecode(jsonEncode(data)) as Map);

  void _syncCardSnapshots({required bool pendingAssistant}) {
    final cards = store.chat
        .where((m) => m.isCard && _revealed.contains(m.id))
        .toList();
    if (pendingAssistant) {
      for (final m in cards) {
        if (_heldCards.contains(m.id)) continue;
        final snapshot = _cardSnapshots[m.id];
        if (snapshot == null) {
          _cardSnapshots[m.id] = _copyCardData(m.data);
        } else if (jsonEncode(snapshot) != jsonEncode(m.data)) {
          // Something changed the card in the same tick as a new assistant
          // bubble: keep showing the old snapshot until that bubble has spoken.
          _heldCards.add(m.id);
        }
      }
    } else if (!_revealBusy && _typingId == null) {
      // No assistant reveal in flight: card changes (market quote, reason
      // chips, dismiss state) are direct interactions and show immediately.
      for (final m in cards) {
        _cardSnapshots[m.id] = _copyCardData(m.data);
      }
      final ids = cards.map((m) => m.id).toSet();
      final before = _heldCards.length;
      _heldCards.removeWhere((id) => !ids.contains(id));
      if (before != _heldCards.length && mounted) setState(() {});
    }
  }

  void _releaseHeldCards() {
    if (_heldCards.isEmpty) return;
    final ids = _heldCards.toList();
    _heldCards.clear();
    for (final m in store.chat) {
      if (m.isCard && ids.contains(m.id)) {
        _cardSnapshots[m.id] = _copyCardData(m.data);
      }
    }
    if (mounted) setState(() {});
  }

  void _commitPendingOnboardingVisuals() {
    if (store.commitPendingOnboardingVisuals()) _toEndSoon();
  }

  void _syncRevealWithStore() {
    final fresh = <SoloChatMessage>[];
    for (final m in store.chat) {
      if (_revealed.contains(m.id) ||
          _queued.contains(m.id) ||
          m.id == _typingId) {
        continue;
      }
      fresh.add(m);
    }
    if (fresh.isEmpty) {
      final pendingAssistant =
          _queue.isNotEmpty || _typingId != null || _revealBusy;
      _syncCardSnapshots(pendingAssistant: pendingAssistant);
      if (!_entranceLoading && !_revealBusy && _queue.isNotEmpty) {
        _advanceReveal();
      }
      return;
    }
    // A user send interrupts any intro/reveal tail. Reveal everything already
    // written so the new user bubble can never land above an older hidden row.
    if (fresh.any((m) => m.fromUser)) {
      _flushRevealForUser();
      return;
    }
    final pendingAssistant =
        _queue.isNotEmpty ||
        _typingId != null ||
        _revealBusy ||
        fresh.any((m) => !m.fromUser);
    _syncCardSnapshots(pendingAssistant: pendingAssistant);
    for (final m in fresh) {
      _queue.add(m.id);
      _queued.add(m.id);
    }
    if (!_entranceLoading && !_revealBusy && _queue.isNotEmpty) {
      _advanceReveal();
    }
  }

  void _flushRevealForUser() {
    _entranceTimer?.cancel();
    _revealTimer?.cancel();
    _typingTimer?.cancel();
    _entranceTimer = null;
    _revealTimer = null;
    _typingTimer = null;
    _typingId = null;
    _typingRunes = 0;
    _queue.clear();
    _queued.clear();
    _heldCards.clear();
    _revealed.addAll(store.chat.map((m) => m.id));
    for (final m in store.chat) {
      if (m.isCard) _cardSnapshots[m.id] = _copyCardData(m.data);
    }
    _entranceLoading = false;
    _entranceDone = true;
    _revealBusy = false;
    _needOnboarding = false;
    _onboardingShown = true;
    if (mounted) setState(() {});
    // Any onboarding visual waiting for an interrupted bubble must be applied
    // now, otherwise the next turn would see stale skills / gaps.
    _commitPendingOnboardingVisuals();
  }

  void _advanceReveal() {
    if (!mounted || _entranceLoading || _revealBusy || _typingId != null) {
      return;
    }
    if (_queue.isEmpty) {
      if (_needOnboarding) {
        _needOnboarding = false;
        _revealBusy = true;
        setState(() => _onboardingShown = true);
        _toEndSoon();
        _revealTimer = Timer(const Duration(milliseconds: 260), () {
          if (!mounted) return;
          _revealBusy = false;
          _entranceDone = true;
          _advanceReveal();
        });
        return;
      }
      _releaseHeldCards();
      _commitPendingOnboardingVisuals();
      if (!_entranceDone) {
        _entranceDone = true;
        setState(() {});
      }
      return;
    }

    String? nextId;
    while (_queue.isNotEmpty) {
      final candidate = _queue.removeAt(0);
      _queued.remove(candidate);
      if (store.chat.any((m) => m.id == candidate)) {
        nextId = candidate;
        break;
      }
    }
    if (nextId == null) {
      _advanceReveal();
      return;
    }
    final m = store.chat.firstWhere((m) => m.id == nextId);
    _revealBusy = true;
    _revealed.add(nextId);
    if (m.isCard) _cardSnapshots[nextId] = _copyCardData(m.data);
    // Seed welcome and freshly generated replies type out; restored old
    // assistant turns just fade in so replaying a long history stays quick.
    final typewriter =
        m.kind == 'assistant' &&
        (!_initialIds.contains(nextId) || nextId == 'welcome') &&
        m.text.runes.isNotEmpty;
    setState(() {});
    _toEndSoon();
    if (typewriter) {
      _startTyping(m);
    } else {
      _scheduleAfterReveal(
        m.kind == 'assistant' ? 150 : (m.fromUser ? 90 : 210),
      );
    }
  }

  void _afterReveal() {
    if (!mounted) return;
    if (_needOnboarding) {
      _needOnboarding = false;
      setState(() => _onboardingShown = true);
      _toEndSoon();
      _revealTimer = Timer(const Duration(milliseconds: 260), () {
        if (!mounted) return;
        _revealBusy = false;
        _advanceReveal();
      });
      return;
    }
    _revealBusy = false;
    _advanceReveal();
  }

  void _scheduleAfterReveal(int milliseconds) {
    _revealTimer?.cancel();
    _revealTimer = Timer(Duration(milliseconds: milliseconds), () {
      if (!mounted) return;
      _afterReveal();
    });
  }

  void _startTyping(SoloChatMessage m) {
    _typingTimer?.cancel();
    final total = m.text.runes.length;
    _typingId = m.id;
    _typingRunes = 0;
    if (total == 0) {
      _finishTyping();
      return;
    }
    final durationMs = (total * 9).clamp(360, 1600).toInt();
    const tickMs = 20;
    final ticks = (durationMs / tickMs).ceil().clamp(1, 120).toInt();
    final step = (total / ticks).ceil().clamp(1, total).toInt();
    _typingTimer = Timer.periodic(const Duration(milliseconds: tickMs), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final candidate = _typingRunes + step;
      final next = candidate > total ? total : candidate;
      setState(() => _typingRunes = next);
      _jumpToEndSoon();
      if (next >= total) {
        timer.cancel();
        _finishTyping();
      }
    });
  }

  void _finishTyping() {
    if (_typingId == null) return;
    setState(() {
      _typingId = null;
      _typingRunes = 0;
    });
    _toEndSoon();
    _scheduleAfterReveal(170);
  }

  void _jumpToEndSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _jumpToEnd();
    });
  }

  void _toEndSoon() {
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
    var onboardingAdded = false;
    for (final m in store.chat) {
      if (!_revealed.contains(m.id)) continue;
      final typing = _typingId == m.id;
      final partial = typing
          ? String.fromCharCodes(m.text.runes.take(_typingRunes))
          : null;
      final held = m.isCard && _heldCards.contains(m.id);
      final snapshot = held ? _cardSnapshots[m.id] : null;
      final shown = snapshot == null
          ? m
          : SoloChatMessage(
              id: m.id,
              kind: m.kind,
              text: m.text,
              data: snapshot,
            );
      rows.add(
        KeyedSubtree(
          key: ValueKey('row-${m.id}'),
          child: _RevealIn(
            key: ValueKey('reveal-${m.id}'),
            child: IgnorePointer(
              ignoring: held,
              child: _message(shown, textOverride: partial, partial: typing),
            ),
          ),
        ),
      );
      if (!onboardingAdded && _onboardingShown) {
        rows.add(_onboardingRow());
        onboardingAdded = true;
      }
    }
    if (!onboardingAdded && _onboardingShown) {
      rows.add(_onboardingRow());
      onboardingAdded = true;
    }
    if (store.chatBusy || _entranceLoading) {
      rows.add(_TypingRow(label: _entranceLoading ? '正在接入你的经营数据…' : '正在整理…'));
    }

    return Column(
      children: [
        SizedBox(height: top + 16),
        Column(
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDF8),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color.fromRGBO(24, 26, 31, 0.05),
                  width: 0.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(32, 28, 22, 0.08),
                    blurRadius: 18,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: SoloPilotMascot(
                variant: MascotVariant.icon,
                size: 46,
                showIconBackground: false,
                interactive: false,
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
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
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

  Widget _assistantMessage(
    SoloChatMessage m, {
    String? textOverride,
    bool partial = false,
  }) {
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
          textOverride ?? m.text,
          style: const TextStyle(
            fontSize: 15,
            height: 1.62,
            color: SoloColor.ink,
          ),
        ),
        if (!partial && sources.isNotEmpty) _sourcesStrip(sources),
        if (!partial && remembered != null) _memoryHint(m, remembered),
      ],
    );
  }

  Widget _onboardingRow() => Padding(
    padding: EdgeInsets.only(top: rpx(4), bottom: rpx(24)),
    child: _RevealIn(
      key: const ValueKey('onboarding-reveal'),
      child: store.onboarded
          ? OnboardingSummaryCard(store: store)
          : OnboardingCard(store: store),
    ),
  );

  Widget _message(
    SoloChatMessage m, {
    String? textOverride,
    bool partial = false,
  }) {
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
        child: _assistantMessage(
          m,
          textOverride: textOverride,
          partial: partial,
        ),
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
    margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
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
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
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
              border: Border.all(
                color: const Color.fromRGBO(24, 26, 31, 0.06),
                width: 0.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(32, 28, 22, 0.075),
                  blurRadius: 22,
                  offset: Offset(0, 6),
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

/// Fade + tiny upward slide used whenever a message / onboarding card enters.
/// Keyed by message id so later store updates (card state, market data) never
/// replay the entrance animation.
class _RevealIn extends StatefulWidget {
  const _RevealIn({super.key, required this.child});

  final Widget child;

  @override
  State<_RevealIn> createState() => _RevealInState();
}

class _RevealInState extends State<_RevealIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, .035),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}

class _TypingRow extends StatelessWidget {
  const _TypingRow({this.label = '正在整理…'});

  final String label;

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
          label,
          style: TextStyle(fontSize: rpx(23), color: SoloColor.secondary),
        ),
      ],
    ),
  );
}
