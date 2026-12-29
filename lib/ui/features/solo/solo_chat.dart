import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/rpx.dart';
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
  bool _menu = false;

  SoloStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToEnd());
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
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

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || store.chatBusy) return;
    if (preset == null) _input.clear();
    setState(() => _menu = false);
    unawaited(store.submitText(text));
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final rows = <Widget>[];
    for (var i = 0; i < store.chat.length; i++) {
      rows.add(_message(store.chat[i]));
      if (i == 0 && !store.onboarded) {
        rows.add(
          Padding(
            padding: EdgeInsets.only(top: rpx(4), bottom: rpx(24)),
            child: OnboardingCard(store: store),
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
        SizedBox(height: top + rpx(10)),
        Padding(
          padding: EdgeInsets.only(bottom: rpx(6)),
          child: Column(
            children: [
              Container(
                width: rpx(72),
                height: rpx(72),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14201c16),
                      offset: Offset(0, 5),
                      blurRadius: 18,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: SoloPilotMascot(
                  variant: MascotVariant.icon,
                  size: rpx(60),
                  interactive: false,
                ),
              ),
              SizedBox(height: rpx(6)),
              Text(
                '有余',
                style: TextStyle(
                  fontSize: rpx(26),
                  fontWeight: FontWeight.w800,
                  color: SoloColor.ink,
                ),
              ),
              SizedBox(height: rpx(1)),
              Text(
                '你的个人经营副驾',
                style: TextStyle(fontSize: rpx(18), color: SoloColor.muted),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(rpx(32), rpx(10), rpx(32), rpx(22)),
            children: rows,
          ),
        ),
        if (_menu) _quickMenu(),
        _composer(),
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
        child: Text(
          m.text,
          style: TextStyle(
            fontSize: rpx(26),
            height: 1.68,
            color: SoloColor.ink,
          ),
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
        onOpenTask: () {
          if (taskId.isNotEmpty) widget.onOpenTask(taskId);
        },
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
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: SoloColor.hairline)),
      ),
      padding: EdgeInsets.fromLTRB(rpx(20), rpx(10), rpx(18), rpx(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Container(
              constraints: BoxConstraints(minHeight: rpx(82)),
              padding: EdgeInsets.symmetric(horizontal: rpx(18)),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(rpx(41)),
                border: Border.all(color: SoloColor.hairline),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0a201c16),
                    offset: Offset(0, 4),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: TextField(
                controller: _input,
                focusNode: _focus,
                enabled: enabled,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(fontSize: rpx(24), color: SoloColor.ink),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: rpx(14)),
                  hintText: '直接回答有余，或点右侧快捷对话',
                  hintStyle: TextStyle(
                    fontSize: rpx(23),
                    color: SoloColor.muted,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: rpx(6)),
          Semantics(
            button: true,
            label: _menu ? '收起快捷对话' : '快捷对话',
            child: InkWell(
              borderRadius: BorderRadius.circular(rpx(24)),
              onTap: () => setState(() => _menu = !_menu),
              child: Container(
                width: rpx(72),
                height: rpx(72),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _menu ? SoloColor.soft : Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _menu ? Icons.close_rounded : Icons.menu_rounded,
                  size: rpx(30),
                  color: SoloColor.secondary,
                ),
              ),
            ),
          ),
          SizedBox(width: rpx(4)),
          Semantics(
            button: true,
            enabled: enabled,
            label: '发送',
            child: InkWell(
              borderRadius: BorderRadius.circular(rpx(34)),
              onTap: enabled ? () => _send() : null,
              child: Container(
                width: rpx(70),
                height: rpx(70),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: enabled ? SoloColor.ink : SoloColor.hairline,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_upward_rounded,
                  size: rpx(30),
                  color: enabled ? Colors.white : SoloColor.muted,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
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
