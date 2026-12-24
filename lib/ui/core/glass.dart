import 'dart:ui';

import 'package:flutter/widgets.dart';

/// 磨砂玻璃（backdrop-filter: blur + saturate）：透出下面的内容并模糊。
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    required this.color,
    this.gradient,
    this.radius = 0,
    this.blur = 24,
    this.border,
    this.shadows = const [],
  });

  const Glass.header({super.key, required this.child})
    : color = const Color(0x8cffffff),
      gradient = null,
      radius = 0,
      blur = 24,
      border = const Border(
        bottom: BorderSide(color: Color(0x99ffffff), width: .5),
      ),
      shadows = const [
        BoxShadow(
          color: Color(0x14546e8b),
          offset: Offset(0, 6),
          blurRadius: 20,
        ),
      ];
  final Widget child;
  final Color color;

  /// 叠在 [color] 上的高光。
  final Gradient? gradient;
  final double radius, blur;
  final BoxBorder? border;
  final List<BoxShadow> shadows;

  /// saturate(180%)。
  static const _saturate = ColorFilter.matrix([
    1.63, -.572, -.058, 0, 0, //
    -.17, 1.228, -.058, 0, 0,
    -.17, -.572, 1.742, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    return CustomPaint(
      painter: _OuterShadow(corners, shadows),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: _saturate,
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: border is Border && !(border! as Border).isUniform
                  ? null
                  : corners,
              border: border,
            ),
            child: gradient == null
                ? child
                : DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: gradient,
                      borderRadius: corners,
                    ),
                    child: child,
                  ),
          ),
        ),
      ),
    );
  }
}

/// 阴影只画在外面，半透明的底才不会被自己的阴影压暗（和 CSS box-shadow 一样）。
class _OuterShadow extends CustomPainter {
  const _OuterShadow(this.corners, this.shadows);
  final BorderRadius corners;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadows.isEmpty) return;
    final box = corners.toRRect(Offset.zero & size);
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect((Offset.zero & size).inflate(80))
          ..addRRect(box),
      );
    for (final shadow in shadows) {
      canvas.drawRRect(
        box.shift(shadow.offset).inflate(shadow.spreadRadius),
        shadow.toPaint(),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadow old) =>
      old.corners != corners || old.shadows != shadows;
}
