import 'dart:async';

import 'package:flutter/widgets.dart';

import 'rpx.dart';

/// The white dumpling used in the product's conversation and onboarding artwork.
class AssistantAvatar extends StatefulWidget {
  const AssistantAvatar({super.key, this.size, this.live = false});
  final double? size;

  /// 会眨眼（AiAvatar 的 live）。
  final bool live;

  @override
  State<AssistantAvatar> createState() => _AssistantAvatarState();
}

class _AssistantAvatarState extends State<AssistantAvatar> {
  /// 5.6 秒一轮里睁眼、闭眼各停多久（毫秒）：眨一次，隔一会儿连眨两次。
  static const _beats = [2408, 392, 2016, 112, 280, 112, 280];
  Timer? _timer;
  var _beat = 0;

  @override
  void initState() {
    super.initState();
    if (widget.live) _next();
  }

  void _next() {
    _timer = Timer(Duration(milliseconds: _beats[_beat]), () {
      setState(() => _beat = (_beat + 1) % _beats.length);
      _next();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(widget.size ?? rpx(82)),
      painter: _Dumpling(shut: _beat.isOdd),
    ),
  );
}

class _Dumpling extends CustomPainter {
  const _Dumpling({required this.shut});
  final bool shut;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    final body = Path()
      ..moveTo(50, 5)
      ..cubicTo(80, 5, 98, 36, 98, 60)
      ..cubicTo(98, 85, 80, 96, 50, 96)
      ..cubicTo(20, 96, 2, 85, 2, 60)
      ..cubicTo(2, 36, 20, 5, 50, 5);
    canvas.drawShadow(body, const Color(0x440c0c17), 4, false);
    final paint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.32, -.55),
        radius: 1,
        colors: [
          Color(0xffffffff),
          Color(0xfffbfbfc),
          Color(0xffececf1),
          Color(0xffdcdce3),
        ],
        stops: [0, .42, .78, 1],
      ).createShader(const Rect.fromLTWH(0, 0, 100, 100));
    canvas.drawPath(body, paint);
    paint.shader = null;
    for (final x in [34.0, 66.0]) {
      if (shut) {
        canvas.drawArc(
          Rect.fromCenter(center: Offset(x, 40), width: 12, height: 7),
          0,
          3.1416,
          false,
          Paint()
            ..color = const Color(0xff17171b)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 3,
        );
        continue;
      }
      paint.color = const Color(0xff17171b);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 41), width: 12, height: 15.5),
        paint,
      );
      paint.color = const Color(0xffffffff);
      canvas.drawCircle(Offset(x - 2, 37.5), 1.6, paint);
    }
    paint.color = const Color(0xfff2b544);
    for (final x in [16.0, 76.0]) {
      for (final p in [Offset(x, 48), Offset(x + 7, 48), Offset(x + 3.5, 53)]) {
        canvas.drawCircle(p, 1.35, paint);
      }
    }
    final mouth = RRect.fromRectAndCorners(
      const Rect.fromLTWH(40, 50, 20, 23),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
      bottomLeft: const Radius.elliptical(10, 14),
      bottomRight: const Radius.elliptical(10, 14),
    );
    canvas.drawRRect(mouth, paint..color = const Color(0xffb3102a));
    canvas.clipRRect(mouth);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(45.75, 49, 8.5, 5),
        const Radius.circular(2),
      ),
      paint..color = const Color(0xffffffff),
    );
    canvas.drawOval(
      const Rect.fromLTWH(41, 62, 18, 15),
      paint..color = const Color(0xfffa5363),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dumpling oldDelegate) => oldDelegate.shut != shut;
}
