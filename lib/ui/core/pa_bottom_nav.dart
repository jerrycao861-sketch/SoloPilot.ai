import 'package:material_ui/material_ui.dart';

import '../features/conversation/views/conversation_style.dart';
import '../features/conversation/views/cards/card_style.dart' show YuanIcon;
import 'pa_icon.dart';
import 'red_dots.dart';
import 'rpx.dart';

/// 底部常驻导航：AI 助理、日程、任务、钱包、我的。
class PaBottomNav extends StatelessWidget {
  const PaBottomNav({
    super.key,
    required this.index,
    required this.onTap,
    this.dots,
  });

  final int index;
  final ValueChanged<int> onTap;
  final RedDots? dots;

  static const _labels = ['有余', '日程', '任务', '钱包', '我的'];

  @override
  Widget build(BuildContext context) {
    final d = dots;
    if (d == null) return _bar(context);
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) => _bar(context),
    );
  }

  Widget _bar(BuildContext context) {
    final dots = this.dots;
    final style = ConversationStyle.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: style.canvas,
        border: Border(
          top: BorderSide(color: style.hairline, width: rpx(1)),
        ),
      ),
      child: SafeArea(
        top: false,
        // 桌面官网把 H5 放进手机外框时没有系统安全区；给底部圆角留出
        // 呼吸空间，避免最下面的 tab 文字贴住边框。有系统安全区的
        // 真机仍按系统值走，不会被额外垫高。
        minimum: EdgeInsets.only(bottom: rpx(32)),
        child: SizedBox(
          height: rpx(108),
          child: Row(
            children: [
              for (var i = 0; i < _labels.length; i++)
                Expanded(
                  child: _item(
                    i,
                    active: i == index,
                    style: style,
                    dot: switch (i) {
                      2 => dots?.lit(RedDot.orders) ?? false,
                      3 => dots?.lit(RedDot.wallet) ?? false,
                      _ => false,
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData? _icon(int i, bool active) => switch (i) {
    0 => active ? Icons.chat_bubble : Icons.chat_bubble_outline,
    1 => active ? Icons.calendar_today : Icons.calendar_today_outlined,
    2 => active ? Icons.assignment : Icons.assignment_outlined,
    4 => active ? Icons.person : Icons.person_outline,
    _ => null,
  };

  Widget _item(
    int i, {
    required bool active,
    required bool dot,
    required ConversationStyle style,
  }) {
    final color = active ? style.ink : style.muted;
    final icon = _icon(i, active);
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: _labels[i],
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                i == 3
                    ? YuanIcon(size: rpx(34), color: color)
                    : PaIcon(icon!, size: rpx(32), color: color),
                if (dot)
                  const Positioned(top: -2, right: -6, child: RedDotMark()),
              ],
            ),
            SizedBox(height: rpx(6)),
            Text(
              _labels[i],
              style: TextStyle(
                fontSize: rpx(24),
                height: 1.2,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
