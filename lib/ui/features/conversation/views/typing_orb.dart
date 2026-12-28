import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// 处理中气泡左边的小球（AssistantTyping.vue）：不规则起伏、转动的立体球，
/// 思考时是经线，执行时是点阵。切换时接着转，不从头开始。
class TypingOrb extends StatefulWidget {
  const TypingOrb({
    super.key,
    required this.executing,
    this.color = const Color(0xff181a1f),
  });
  final bool executing;
  final Color color;

  @override
  State<TypingOrb> createState() => _TypingOrbState();
}

class _TypingOrbState extends State<TypingOrb>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier(0.0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _time.value = elapsed.inMicroseconds / 1000,
    )..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size.square(28),
      painter: _OrbPainter(
        _time,
        executing: widget.executing,
        color: widget.color,
      ),
    ),
  );
}

typedef _Point = (double x, double y, double z);

/// 起伏：几组不成倍数的正弦叠加，看不出规律。
double _wob(double t, double seed) =>
    (sin(t * 1.13 + seed) +
        .6 * sin(t * 2.31 + seed * 1.7) +
        .4 * sin(t * 3.73 + seed * .6)) /
    2;

_Point _rotate(_Point p, double ry, double rx) {
  final (x, y, z) = p;
  final z1 = -x * sin(ry) + z * cos(ry);
  return (
    x * cos(ry) + z * sin(ry),
    y * cos(rx) - z1 * sin(rx),
    y * sin(rx) + z1 * cos(rx),
  );
}

/// 球面上均匀分布的 140 个点，各带一个起伏的种子。
final List<(_Point, double)> _dots = [
  for (var i = 0; i < 140; i++)
    () {
      final y = 1 - i / 139 * 2;
      final r = sqrt(1 - y * y);
      final a = pi * (3 - sqrt(5)) * i;
      return ((cos(a) * r, y, sin(a) * r), i * .37 + 1.3);
    }(),
];

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.time, {required this.executing, required this.color})
    : super(repaint: time);

  /// 出现以来的毫秒数。
  final ValueNotifier<double> time;
  final bool executing;
  final Color color;

  Color _ink(double alpha) => color.withValues(alpha: alpha.clamp(.05, 1));

  @override
  void paint(Canvas canvas, Size size) {
    // 按 32 的画布设计，球心在原点。
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 32);
    executing
        ? _paintDots(canvas, time.value)
        : _paintLines(canvas, time.value);
  }

  void _paintDots(Canvas canvas, double t) {
    final ry = t * .0007 + _wob(t * .0013, .5) * 1.6;
    final rx = .35 + _wob(t * .0009, 2.1) * .6;
    final radius = 9.5 + _wob(t * .0011, 4) * 1.5;
    final paint = Paint();
    for (final ((x, y, z), seed) in _dots) {
      final j = 1 + _wob(t * .0021 + seed, seed) * .3;
      final (qx, qy, qz) = _rotate((x * j, y * j, z * j), ry, rx);
      final depth = (qz + 1) / 2;
      final dot = (.3 + depth * .6) * (1 + _wob(t * .003, seed) * .5);
      canvas.drawCircle(
        Offset(qx, qy) * radius,
        max(.2, dot),
        paint..color = _ink(.15 + depth * .85),
      );
    }
  }

  void _paintLines(Canvas canvas, double t) {
    const lines = 16, steps = 44;
    final ry = t * .0011 + _wob(t * .0012, 1.9) * 2;
    final rx = .35 + _wob(t * .0008, 3.3) * .5;
    final radius = 9.5 + _wob(t * .001, .8) * 1.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6;
    for (var m = 0; m < lines; m++) {
      final lon = m / lines * pi * 2;
      final phase = m * .9;
      final points = <Offset>[];
      for (var s = 0; s <= steps; s++) {
        final lat = -pi / 2 + s / steps * pi;
        final warp = 1 + _wob(t * .0024 + lat * 2 + phase, phase) * .35;
        final (x, y, _) = _rotate(
          (
            cos(lat) * cos(lon) * warp,
            sin(lat) * (1 + _wob(t * .0018 + phase, lat) * .15),
            cos(lat) * sin(lon) * warp,
          ),
          ry,
          rx,
        );
        points.add(Offset(x, y) * radius);
      }
      final (_, _, z) = _rotate((cos(lon), 0, sin(lon)), ry, rx);
      canvas.drawPath(
        Path()..addPolygon(points, false),
        paint..color = _ink(.1 + (z + 1) / 2 * .8 + _wob(t * .002, phase) * .2),
      );
    }
  }

  @override
  bool shouldRepaint(_OrbPainter old) =>
      old.time != time || old.executing != executing || old.color != color;
}
