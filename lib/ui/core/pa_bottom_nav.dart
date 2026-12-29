import 'package:material_ui/material_ui.dart';

import '../features/conversation/views/conversation_style.dart';
import 'red_dots.dart';
import 'rpx.dart';

/// 底部常驻导航：AI 助理、日程、任务、钱包、我的。
///
/// 图标是这组页面的专属矢量稿：未选中为圆角细线，选中为同形实底。
/// 与常见 Material 图标区分开，和对话流的留白、发线、墨色保持一致。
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
          height: rpx(96),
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

  Widget _item(
    int i, {
    required bool active,
    required bool dot,
    required ConversationStyle style,
  }) {
    final color = active ? style.ink : style.secondary;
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
                _TabIcon(
                  key: ValueKey('bottom-nav-icon-$i'),
                  kind: _TabKind.values[i],
                  active: active,
                  color: color,
                  size: rpx(40),
                  background: style.canvas,
                ),
                if (dot)
                  Positioned(
                    top: -rpx(3),
                    right: -rpx(5),
                    child: const RedDotMark(),
                  ),
              ],
            ),
            SizedBox(height: rpx(5)),
            Text(
              _labels[i],
              style: TextStyle(
                fontSize: rpx(22),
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

enum _TabKind { chat, calendar, tasks, wallet, me }

class _TabIcon extends StatelessWidget {
  const _TabIcon({
    super.key,
    required this.kind,
    required this.active,
    required this.color,
    required this.size,
    required this.background,
  });

  final _TabKind kind;
  final bool active;
  final Color color;
  final double size;
  final Color background;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _TabIconPainter(
          kind: kind,
          active: active,
          color: color,
          background: background,
        ),
      ),
    ),
  );
}

class _TabIconPainter extends CustomPainter {
  const _TabIconPainter({
    required this.kind,
    required this.active,
    required this.color,
    required this.background,
  });

  final _TabKind kind;
  final bool active;
  final Color color;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / 96);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    final clearStroke = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final clearFill = Paint()..blendMode = BlendMode.clear;

    switch (kind) {
      case _TabKind.chat:
        if (active) {
          canvas.drawPath(_tabChat, fill);
        } else {
          canvas.drawPath(_tabChat, stroke);
        }
      case _TabKind.calendar:
        _paintCalendar(canvas, stroke, fill, clearStroke, clearFill);
      case _TabKind.tasks:
        _paintTasks(canvas, stroke, fill, clearStroke);
      case _TabKind.wallet:
        if (active) {
          canvas.saveLayer(const Rect.fromLTWH(0, 0, 96, 96), Paint());
          canvas.drawPath(_tabWallet, fill);
          canvas.drawPath(_tabYen, clearStroke);
          canvas.restore();
        } else {
          canvas.drawPath(_tabWallet, stroke);
          canvas.drawPath(_tabYen, stroke);
        }
      case _TabKind.me:
        _paintMe(canvas, stroke, fill, clearStroke);
    }
    canvas.restore();
  }

  void _paintCalendar(
    Canvas canvas,
    Paint stroke,
    Paint fill,
    Paint clearStroke,
    Paint clearFill,
  ) {
    if (active) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 96, 96), Paint());
      canvas.drawRRect(_tabCalendarBody, fill);
      canvas.drawLine(const Offset(12, 45), const Offset(84, 45), clearStroke);
      _calendarMarks(canvas, clearStroke, clearFill);
      canvas.restore();
    } else {
      canvas.drawRRect(_tabCalendarBody, stroke);
      canvas.drawLine(const Offset(12, 45), const Offset(84, 45), stroke);
      _calendarMarks(canvas, stroke, fill);
    }
    canvas.drawLine(const Offset(32, 6), const Offset(32, 26), stroke);
    canvas.drawLine(const Offset(64, 6), const Offset(64, 26), stroke);
  }

  void _calendarMarks(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawCircle(const Offset(33, 58), 3.1, fill);
    canvas.drawLine(const Offset(44, 58), const Offset(65, 58), stroke);
    canvas.drawLine(const Offset(32, 70), const Offset(52, 70), stroke);
    canvas.drawCircle(const Offset(63, 70), 3.1, fill);
  }

  void _paintTasks(Canvas canvas, Paint stroke, Paint fill, Paint clearStroke) {
    if (active) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 96, 96), Paint());
      canvas.drawRRect(_tabTaskBody, fill);
      canvas.drawRRect(_tabTaskClip, fill);
      canvas.drawLine(const Offset(32, 47), const Offset(64, 47), clearStroke);
      canvas.drawLine(const Offset(32, 61), const Offset(51, 61), clearStroke);
      canvas.restore();
    } else {
      canvas.drawRRect(_tabTaskBody, stroke);
      canvas.drawRRect(_tabTaskClip, Paint()..color = background);
      canvas.drawRRect(_tabTaskClip, stroke);
      canvas.drawLine(const Offset(32, 47), const Offset(64, 47), stroke);
      canvas.drawLine(const Offset(32, 61), const Offset(51, 61), stroke);
    }
  }

  void _paintMe(Canvas canvas, Paint stroke, Paint fill, Paint clearStroke) {
    if (active) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 96, 96), Paint());
      canvas.drawRRect(_tabMeBox, fill);
      canvas.drawCircle(const Offset(48, 39), 11.5, clearStroke);
      canvas.drawPath(_tabMeShoulders, clearStroke);
      canvas.restore();
    } else {
      canvas.drawRRect(_tabMeBox, stroke);
      canvas.drawCircle(const Offset(48, 39), 11.5, stroke);
      canvas.drawPath(_tabMeShoulders, stroke);
    }
  }

  @override
  bool shouldRepaint(_TabIconPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.active != active ||
      oldDelegate.color != color ||
      oldDelegate.background != background;
}

final _tabChat = Path()
  ..moveTo(48, 9)
  ..cubicTo(68, 9, 86, 23, 86, 43)
  ..cubicTo(86, 63, 68, 79, 48, 79)
  ..cubicTo(42, 79, 36, 77, 31, 74)
  ..lineTo(12, 86)
  ..lineTo(19, 68)
  ..cubicTo(13, 62, 10, 53, 10, 43)
  ..cubicTo(10, 23, 28, 9, 48, 9)
  ..close();

final _tabCalendarBody = RRect.fromLTRBR(
  12,
  20,
  84,
  88,
  const Radius.circular(12),
);

final _tabTaskBody = RRect.fromLTRBR(13, 22, 83, 88, const Radius.circular(13));

final _tabTaskClip = RRect.fromLTRBR(31, 8, 65, 31, const Radius.circular(10));

final _tabWallet = Path()
  ..moveTo(31, 36)
  ..cubicTo(25, 33, 27, 24, 34, 22)
  ..cubicTo(37, 15, 44, 17, 48, 23)
  ..cubicTo(51, 17, 58, 15, 62, 22)
  ..cubicTo(70, 24, 72, 33, 65, 37)
  ..cubicTo(62, 39, 62, 41, 66, 43)
  ..cubicTo(79, 50, 86, 60, 84, 71)
  ..cubicTo(81, 84, 66, 91, 48, 91)
  ..cubicTo(30, 91, 15, 84, 12, 71)
  ..cubicTo(10, 60, 17, 50, 30, 43)
  ..cubicTo(34, 41, 34, 39, 31, 36)
  ..close();

final _tabYen = Path()
  ..moveTo(40, 45)
  ..lineTo(48, 57)
  ..lineTo(56, 45)
  ..moveTo(48, 57)
  ..lineTo(48, 73)
  ..moveTo(38, 57)
  ..lineTo(58, 57)
  ..moveTo(41, 65)
  ..lineTo(55, 65);

final _tabMeBox = RRect.fromLTRBR(12, 16, 84, 88, const Radius.circular(13));

final _tabMeShoulders = Path()
  ..moveTo(27, 68)
  ..cubicTo(28, 57, 36, 51, 48, 51)
  ..cubicTo(60, 51, 68, 57, 69, 68);
