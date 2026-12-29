import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// 有余在会话里的六种实时状态。
///
/// 视觉取自 SoloPilot · 有余品牌稿：圆润奶霜团子 + 飞行员风镜 + 珊瑚红领巾。
enum MascotMood { idle, listening, thinking, proposing, celebrating, guarding }

/// 品牌形象的三种使用方式。
enum MascotVariant {
  /// 独立的拟人形象，用于欢迎页与空状态。
  mascot,

  /// 带暖奶油底板的圆角 App Icon，用于会话头像。
  icon,

  /// 图标 + “SoloPilot · 有余” + 副标题的横向组合。
  lockup,
}

enum MascotTheme { light, dark }

/// SoloPilot · 有余的品牌形象组件。
///
/// - [MascotVariant.mascot]：大形象；配合 [interactive] 点击会 Q 弹。
/// - [MascotVariant.icon]：28–48px 的头像也保持清楚（图形按 120 网格矢量绘制）。
/// - [MascotVariant.lockup]：横向品牌组合；[theme] 控制文字配色。
///
/// 动效跟随 [interactive] 开启。只做展示时传入 `interactive: false`，
/// 静态头像不会创建常驻计时器。
class SoloPilotMascot extends StatefulWidget {
  const SoloPilotMascot({
    super.key,
    this.mood = MascotMood.idle,
    this.size = 96,
    this.variant = MascotVariant.mascot,
    this.interactive = true,
    this.theme = MascotTheme.light,
    this.onTap,
    this.semanticLabel = 'SoloPilot 有余',
    this.showIconBackground = true,
  });

  /// Agent 实时状态，控制表情、眼神和肢体动效。
  final MascotMood mood;

  /// 形象尺寸（dp）。lockup 模式下是图标高度。
  final double size;

  final MascotVariant variant;

  /// 是否开启呼吸、眨眼和点击弹跳互动。
  final bool interactive;

  /// 浅色 / 深色背景适配，主要影响 lockup 文字颜色。
  final MascotTheme theme;

  /// 点击回调；[interactive] 为 true 时同时播一次 Q 弹和眨眼。
  final VoidCallback? onTap;

  final String semanticLabel;

  /// icon 变体的浅杏色方底 + 描边。头像要放在自己的纯白圆底上时可关闭。
  final bool showIconBackground;

  @override
  State<SoloPilotMascot> createState() => _SoloPilotMascotState();
}

class _SoloPilotMascotState extends State<SoloPilotMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Timer? _cycleTimer;
  Timer? _blinkTimer;

  /// 每次计时器到点加 1；TweenAnimationBuilder 在相邻两个整数间平滑过渡，
  /// 不运行常驻 Ticker，测试里的 pumpAndSettle 不会被无限动画卡住。
  int _cycle = 0;
  bool _blink = false;

  bool get _animated => widget.interactive;

  int get _cycleMs => switch (widget.mood) {
    MascotMood.idle => 2800,
    MascotMood.listening => 2400,
    MascotMood.thinking => 1700,
    MascotMood.proposing => 1800,
    MascotMood.celebrating => 1550,
    MascotMood.guarding => 3000,
  };

  Duration get _tweenDuration =>
      Duration(milliseconds: (_cycleMs * .56).round());

  @override
  void initState() {
    super.initState();
    _startMotion();
  }

  @override
  void didUpdateWidget(SoloPilotMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.interactive != widget.interactive ||
        oldWidget.mood != widget.mood) {
      _restartMotion();
    }
  }

  void _startMotion() {
    if (!_animated) return;
    _scheduleCycle();
    _scheduleBlink();
  }

  void _restartMotion() {
    _cycleTimer?.cancel();
    _blinkTimer?.cancel();
    _cycle = 0;
    _blink = false;
    _startMotion();
  }

  void _scheduleCycle() {
    _cycleTimer = Timer(Duration(milliseconds: _cycleMs), () {
      if (!mounted || !_animated) return;
      setState(() => _cycle += 1);
      _scheduleCycle();
    });
  }

  void _scheduleBlink() {
    if (!_animated || !_canBlink) return;
    _blinkTimer = Timer(const Duration(milliseconds: 4200), () {
      if (!mounted || !_animated || !_canBlink) return;
      setState(() => _blink = true);
      _blinkTimer = Timer(const Duration(milliseconds: 130), () {
        if (!mounted) return;
        setState(() => _blink = false);
        _scheduleBlink();
      });
    });
  }

  /// 想事情时眼神正在巡视，庆祝时弯成月牙眼，这两态不叠普通眨眼。
  bool get _canBlink =>
      widget.mood != MascotMood.thinking &&
      widget.mood != MascotMood.celebrating;

  void _blinkNow() {
    if (!_canBlink) return;
    _blinkTimer?.cancel();
    setState(() => _blink = true);
    _blinkTimer = Timer(const Duration(milliseconds: 130), () {
      if (!mounted) return;
      setState(() => _blink = false);
      _scheduleBlink();
    });
  }

  void _handleTap() {
    if (widget.interactive) {
      _pop.forward(from: 0);
      _blinkNow();
    }
    widget.onTap?.call();
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    _blinkTimer?.cancel();
    _pop.dispose();
    super.dispose();
  }

  double _popScale(double t) {
    if (t <= 0 || t >= 1) return 1;
    if (t < .35) {
      return 1 + .09 * Curves.easeOut.transform(t / .35);
    }
    if (t < .7) {
      return 1.09 - .13 * Curves.easeInOut.transform((t - .35) / .35);
    }
    return .96 + .04 * Curves.easeOut.transform((t - .7) / .3);
  }

  Widget _buildArt({required bool withIconBackground}) {
    return AnimatedBuilder(
      animation: _pop,
      builder: (context, _) => Transform.scale(
        scale: _popScale(_pop.value),
        alignment: Alignment.center,
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${widget.mood}-${widget.interactive}'),
          tween: Tween<double>(end: _cycle.toDouble()),
          duration: _tweenDuration,
          curve: Curves.easeInOut,
          builder: (context, cycle, _) => SizedBox.square(
            dimension: widget.size,
            child: CustomPaint(
              painter: _MascotPainter(
                mood: widget.mood,
                cycle: cycle,
                blink: _blink,
                withIconBackground: withIconBackground,
              ),
              isComplex: true,
              willChange: widget.interactive,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.variant == MascotVariant.lockup) {
      final light = widget.theme == MascotTheme.light;
      final titleSize = widget.size * .4;
      final subtitleSize = math.max(11.0, widget.size * .21);
      final content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildArt(withIconBackground: true),
          SizedBox(width: widget.size * .24),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'SoloPilot',
                    style: TextStyle(
                      fontSize: titleSize,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -titleSize * .02,
                      color: light
                          ? const Color(0xff181b20)
                          : const Color(0xfff9fafb),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '·',
                    style: TextStyle(
                      fontSize: titleSize * .82,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      color: light
                          ? const Color(0xffd1d5db)
                          : const Color(0xff4b5563),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '有余',
                    style: TextStyle(
                      fontSize: titleSize * .95,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: titleSize * .04,
                      color: const Color(0xffd45743),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '时间归自己，收入更有余',
                style: TextStyle(
                  fontSize: subtitleSize,
                  height: 1.3,
                  letterSpacing: subtitleSize * .02,
                  color: light
                      ? const Color(0xff6b7280)
                      : const Color(0xff9ca3af),
                ),
              ),
            ],
          ),
        ],
      );
      return _wrapInteraction(content, semanticLabel: null, lockup: true);
    }

    return _wrapInteraction(
      _buildArt(
        withIconBackground:
            widget.variant == MascotVariant.icon && widget.showIconBackground,
      ),
      semanticLabel: widget.semanticLabel,
      lockup: false,
    );
  }

  Widget _wrapInteraction(
    Widget content, {
    required String? semanticLabel,
    required bool lockup,
  }) {
    final clickable = widget.interactive || widget.onTap != null;
    Widget out = content;
    if (clickable) {
      out = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          child: out,
        ),
      );
    }
    if (semanticLabel != null) {
      out = Semantics(
        image: true,
        label: semanticLabel,
        child: ExcludeSemantics(child: out),
      );
    } else if (lockup) {
      out = Semantics(container: true, button: clickable, child: out);
    }
    return out;
  }
}

class _MascotPainter extends CustomPainter {
  const _MascotPainter({
    required this.mood,
    required this.cycle,
    required this.blink,
    required this.withIconBackground,
  });

  final MascotMood mood;
  final double cycle;
  final bool blink;
  final bool withIconBackground;

  static const _ink = Color(0xff2b211b);
  static const _grayBrown = Color(0xff6a4936);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 120);
    _paintIconBackground(canvas);

    final local = cycle - cycle.floorToDouble();
    final breath = math.sin(local * math.pi);

    _paintShadow(canvas, breath);
    if (mood == MascotMood.celebrating) _paintConfetti(canvas, local);

    canvas.save();
    final lift = mood == MascotMood.celebrating ? 5.2 * breath : 1.7 * breath;
    if (mood == MascotMood.celebrating) {
      canvas.translate(60, 84);
      canvas.scale(1 - .025 * breath, 1 + .035 * breath);
      canvas.translate(-60, -84);
    } else {
      canvas.translate(60, 66);
      canvas.rotate(.01 * breath);
      canvas.translate(-60, -66);
    }
    canvas.translate(0, -lift);

    _paintStar(canvas, mood == MascotMood.thinking ? cycle * math.pi : 0);
    _paintArms(canvas, breath);
    _paintBody(canvas);
    _paintGoggles(canvas);
    _paintCheeks(canvas);
    _paintEyes(canvas, local);
    _paintMouth(canvas);
    _paintScarf(canvas, breath);
    if (mood == MascotMood.guarding) _paintGuardBadge(canvas);

    canvas.restore();
    canvas.restore();
  }

  void _paintIconBackground(Canvas canvas) {
    if (!withIconBackground) return;
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 4, 112, 112),
      const Radius.circular(28),
    );
    final fill = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(12, 8),
        const Offset(108, 114),
        const [Color(0xfffff9f0), Color(0xfffdeedb), Color(0xfff9dfc2)],
        const [0, .55, 1],
      );
    canvas.drawRRect(rect, fill);
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xfff2d3b1),
    );
  }

  void _paintShadow(Canvas canvas, double breath) {
    final rx = 27 * (1 - .12 * breath);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(60, 108), width: rx * 2, height: 11),
      Paint()..color = Color.fromRGBO(138, 90, 43, .22 * (1 - .27 * breath)),
    );
  }

  void _paintConfetti(Canvas canvas, double local) {
    final a = math.sin(local * math.pi);
    final b = math.sin(((local + .5) % 1) * math.pi);
    _paintConfettiGroup(
      canvas,
      origin: const Offset(22, 30),
      pulse: a,
      star: Path()
        ..moveTo(22, 24)
        ..lineTo(24, 29)
        ..lineTo(29, 31)
        ..lineTo(24, 33)
        ..lineTo(22, 38)
        ..lineTo(20, 33)
        ..lineTo(15, 31)
        ..lineTo(20, 29)
        ..close(),
      starColor: const Color(0xfff5a623),
      dotCenter: const Offset(30, 44),
      dotColor: const Color(0xffee725e),
    );
    _paintConfettiGroup(
      canvas,
      origin: const Offset(98, 28),
      pulse: b,
      star: Path()
        ..moveTo(98, 22)
        ..lineTo(100, 26.5)
        ..lineTo(104.5, 28.5)
        ..lineTo(100, 30.5)
        ..lineTo(98, 35)
        ..lineTo(96, 30.5)
        ..lineTo(91.5, 28.5)
        ..lineTo(96, 26.5)
        ..close(),
      starColor: const Color(0xff4fb8b2),
      dotCenter: const Offset(92, 45),
      dotColor: const Color(0xfff5a623),
    );
  }

  void _paintConfettiGroup(
    Canvas canvas, {
    required Offset origin,
    required double pulse,
    required Path star,
    required Color starColor,
    required Offset dotCenter,
    required Color dotColor,
  }) {
    final scale = .86 + .28 * pulse;
    canvas.save();
    canvas.translate(0, -4.4 * pulse);
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale);
    canvas.translate(-origin.dx, -origin.dy);
    canvas.drawPath(
      star,
      Paint()..color = starColor.withValues(alpha: .62 + .38 * pulse),
    );
    canvas.drawCircle(
      dotCenter,
      2.2 * (.8 + .2 * pulse),
      Paint()..color = dotColor.withValues(alpha: .68 + .32 * pulse),
    );
    canvas.restore();
  }

  void _paintStar(Canvas canvas, double angle) {
    canvas.save();
    canvas.translate(60, 18.2);
    canvas.rotate(angle);
    canvas.translate(-60, -18.2);
    canvas.drawPath(
      Path()
        ..moveTo(60, 11)
        ..lineTo(62.2, 16.2)
        ..lineTo(67.5, 18.2)
        ..lineTo(62.2, 20.2)
        ..lineTo(60, 25.4)
        ..lineTo(57.8, 20.2)
        ..lineTo(52.5, 18.2)
        ..lineTo(57.8, 16.2)
        ..close(),
      Paint()
        ..color = switch (mood) {
          MascotMood.guarding => const Color(0xffd94b3d),
          MascotMood.thinking => const Color(0xff42b5ae),
          _ => const Color(0xfff09b36),
        },
    );
    canvas.restore();
  }

  void _paintArms(Canvas canvas, double breath) {
    final listening = mood == MascotMood.listening;
    final celebrating = mood == MascotMood.celebrating;
    final proposing = mood == MascotMood.proposing;
    final guarding = mood == MascotMood.guarding;

    final leftCenter = Offset(
      celebrating ? 23 : 25,
      celebrating ? 63 : (listening ? 70 : 73),
    );
    final leftAngle = celebrating
        ? 32.0
        : guarding
        ? 18.0
        : -22.0;
    _paintArm(canvas, leftCenter, leftAngle);

    final rightCenter = Offset(
      celebrating ? 97 : (proposing ? 96 : 95),
      celebrating ? 63 : (proposing ? 68 : (listening ? 70 : 73)),
    );
    final rightAngle = celebrating
        ? -32.0
        : proposing
        ? -26.0 - 16.0 * breath
        : 22.0;
    _paintArm(canvas, rightCenter, rightAngle);
  }

  void _paintArm(Canvas canvas, Offset center, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle * math.pi / 180);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: 16.4,
      height: 12.4,
    );
    canvas.drawOval(rect, _bodyFill());
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xffdda249),
    );
    canvas.restore();
  }

  Paint _bodyFill() => Paint()
    ..shader = ui.Gradient.radial(
      const Offset(50.4, 38.4),
      81.6,
      const [
        Color(0xfffffdf8),
        Color(0xffffe9bd),
        Color(0xfff5c369),
        Color(0xffe4a344),
      ],
      const [0, .42, .82, 1],
      ui.TileMode.clamp,
      null,
      const Offset(45.6, 31.2),
      0,
    );

  void _paintBody(Canvas canvas) {
    final body = Path()
      ..moveTo(60, 28)
      ..cubicTo(80, 28, 94, 45, 94, 68)
      ..cubicTo(94, 88, 80, 99, 60, 99)
      ..cubicTo(40, 99, 26, 88, 26, 68)
      ..cubicTo(26, 45, 40, 28, 60, 28)
      ..close();
    canvas.drawPath(body, _bodyFill());
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xffe2a84d),
    );

    // 左上柔光，让身体有软糖 / 奶油陶瓷的触感。
    canvas.save();
    canvas.translate(45, 44);
    canvas.rotate(-28 * math.pi / 180);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 28, height: 18),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-13, -7),
          const Offset(2, 5),
          const [Color(0xd1ffffff), Color(0x00ffffff)],
          const [0, 1],
        ),
    );
    canvas.restore();
  }

  void _paintGoggles(Canvas canvas) {
    canvas.save();
    if (mood == MascotMood.guarding) canvas.translate(0, 3);

    final strap = Path()
      ..moveTo(27.5, 49.5)
      ..cubicTo(37, 44, 83, 44, 92.5, 49.5);
    canvas.drawPath(
      strap,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round
        ..color = _grayBrown,
    );
    canvas.drawLine(
      const Offset(56.5, 45.5),
      const Offset(63.5, 45.5),
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xff8c5b33),
    );

    _paintLens(canvas, const Rect.fromLTWH(35.5, 37, 21.5, 16));
    _paintLens(canvas, const Rect.fromLTWH(63, 37, 21.5, 16));
    _paintLensGlint(canvas, left: true);
    _paintLensGlint(canvas, left: false);

    canvas.restore();
  }

  void _paintLens(Canvas canvas, Rect rect) {
    final lens = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(
      lens,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          rect.bottomRight,
          const [Color(0xffe8fffb), Color(0xff7ad8d1), Color(0xff3b9b9c)],
          const [0, .55, 1],
        ),
    );
    canvas.drawRRect(
      lens,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..color = const Color(0xff9a6132),
    );
  }

  void _paintLensGlint(Canvas canvas, {required bool left}) {
    final paint = Paint()
      ..color = const Color(0xc7ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    if (left) {
      canvas.drawLine(const Offset(40.5, 42), const Offset(45, 39.5), paint);
      canvas.drawLine(const Offset(41, 47), const Offset(49.5, 41.5), paint);
    } else {
      canvas.drawLine(const Offset(68, 42), const Offset(72.5, 39.5), paint);
      canvas.drawLine(const Offset(68.5, 47), const Offset(77, 41.5), paint);
    }
  }

  void _paintCheeks(Canvas canvas) {
    for (final x in [38.5, 81.5]) {
      canvas.save();
      canvas.translate(x, 71.5);
      canvas.scale(7.8 / 4.5, 1);
      canvas.drawCircle(
        Offset.zero,
        4.5,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            4.5,
            const [Color(0x9eff7e6b), Color(0x00ff7e6b)],
            const [0, 1],
          ),
      );
      canvas.restore();
    }
  }

  void _paintEyes(Canvas canvas, double local) {
    canvas.save();
    if (mood == MascotMood.thinking) {
      canvas.translate(
        2.2 * math.sin(local * math.pi * 2),
        -.8 * (1 - math.cos(local * math.pi * 2)) / 2,
      );
    } else if (blink && mood != MascotMood.celebrating) {
      canvas.translate(60, 68);
      canvas.scale(1, .08);
      canvas.translate(-60, -68);
    }

    switch (mood) {
      case MascotMood.celebrating:
        _paintHappyEyes(canvas);
      case MascotMood.proposing:
        _paintProposingEyes(canvas);
      case MascotMood.guarding:
        _paintGuardingEyes(canvas);
      case MascotMood.idle:
      case MascotMood.listening:
      case MascotMood.thinking:
        _paintOpenEyes(canvas, taller: mood == MascotMood.listening);
    }
    canvas.restore();
  }

  void _paintHappyEyes(Canvas canvas) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = _ink;
    canvas.drawPath(
      Path()
        ..moveTo(42.5, 66)
        ..cubicTo(44.5, 61, 50.5, 61, 52.5, 66),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(67.5, 66)
        ..cubicTo(69.5, 61, 75.5, 61, 77.5, 66),
      paint,
    );
  }

  void _paintProposingEyes(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 60, 7.2, 10.5),
        const Radius.circular(3.6),
      ),
      Paint()..color = _ink,
    );
    canvas.drawCircle(
      const Offset(46.4, 63.1),
      1.8,
      Paint()..color = const Color(0xffffffff),
    );
    canvas.drawCircle(
      const Offset(49, 67),
      .9,
      Paint()..color = const Color(0xd9ffffff),
    );
    canvas.drawPath(
      Path()
        ..moveTo(67.5, 65.3)
        ..cubicTo(69.8, 61.7, 74.8, 61.7, 77, 65.3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..color = _ink,
    );
  }

  void _paintGuardingEyes(Canvas canvas) {
    for (final x in [44.0, 68.8]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 61, 7.2, 9.2),
          const Radius.circular(3.6),
        ),
        Paint()..color = _ink,
      );
      canvas.drawCircle(
        Offset(x + 2.25, 63.7),
        1.6,
        Paint()..color = const Color(0xffffffff),
      );
    }
    final brow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = _grayBrown;
    canvas.drawLine(const Offset(43, 57.5), const Offset(51, 59.5), brow);
    canvas.drawLine(const Offset(77, 57.5), const Offset(69, 59.5), brow);
  }

  void _paintOpenEyes(Canvas canvas, {required bool taller}) {
    final y = taller ? 59.0 : 60.0;
    final h = taller ? 11.4 : 10.4;
    _paintOpenEye(
      canvas,
      x: 43.8,
      y: y,
      h: h,
      highlight: const Offset(46.3, 62.9),
    );
    _paintOpenEye(
      canvas,
      x: 68.8,
      y: y,
      h: h,
      highlight: const Offset(71.3, 62.9),
    );
  }

  void _paintOpenEye(
    Canvas canvas, {
    required double x,
    required double y,
    required double h,
    required Offset highlight,
  }) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, 7.4, h),
        const Radius.circular(3.7),
      ),
      Paint()..color = _ink,
    );
    canvas.drawCircle(highlight, 1.9, Paint()..color = const Color(0xffffffff));
    canvas.drawCircle(
      Offset(highlight.dx + 2.8, highlight.dy + 4.2),
      .9,
      Paint()..color = const Color(0xd9ffffff),
    );
  }

  void _paintMouth(Canvas canvas) {
    switch (mood) {
      case MascotMood.celebrating:
        final mouth = Path()
          ..moveTo(54.5, 71)
          ..cubicTo(56, 76.5, 64, 76.5, 65.5, 71)
          ..close();
        canvas.drawPath(mouth, Paint()..color = const Color(0xffd85b48));
        canvas.drawPath(
          mouth,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeJoin = StrokeJoin.round
            ..color = _ink,
        );
      case MascotMood.thinking:
        canvas.drawCircle(const Offset(60, 72.5), 2.2, Paint()..color = _ink);
      case MascotMood.guarding:
        canvas.drawPath(
          Path()
            ..moveTo(56.5, 73)
            ..quadraticBezierTo(60, 71.3, 63.5, 73),
          _mouthStroke(2.2),
        );
      case MascotMood.idle:
      case MascotMood.listening:
      case MascotMood.proposing:
        canvas.drawPath(
          Path()
            ..moveTo(55.2, 71.2)
            ..cubicTo(57.2, 74.4, 62.8, 74.4, 64.8, 71.2),
          _mouthStroke(2.3),
        );
    }
  }

  Paint _mouthStroke(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..color = _ink;

  void _paintScarf(Canvas canvas, double breath) {
    canvas.save();
    canvas.translate(78, 86);
    canvas.rotate(5 * breath * math.pi / 180);
    canvas.translate(-78, -86);
    canvas.drawPath(
      Path()
        ..moveTo(72, 90)
        ..lineTo(79, 89)
        ..lineTo(83, 101)
        ..cubicTo(80, 102.5, 75.5, 102, 72.5, 100.5)
        ..close(),
      Paint()..color = const Color(0xffc44234),
    );
    canvas.restore();

    canvas.drawPath(
      Path()
        ..moveTo(32, 84.5)
        ..cubicTo(44, 91.5, 76, 91.5, 88, 84.5)
        ..cubicTo(86.5, 91.5, 76, 97, 60, 97)
        ..cubicTo(44, 97, 33.5, 91.5, 32, 84.5)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(32, 82),
          const Offset(94, 96),
          const [Color(0xffee725e), Color(0xffcc4738)],
        ),
    );
    canvas.drawPath(
      Path()
        ..moveTo(38, 89.5)
        ..cubicTo(48, 93.5, 72, 93.5, 82, 89.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xb8fad2a7),
    );

    final knot = RRect.fromRectAndRadius(
      const Rect.fromLTWH(69.5, 86.5, 9.5, 6.8),
      const Radius.circular(3.4),
    );
    canvas.drawRRect(knot, Paint()..color = const Color(0xfff28572));
    canvas.drawRRect(
      knot,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..color = const Color(0xffc44234),
    );
  }

  void _paintGuardBadge(Canvas canvas) {
    canvas.save();
    canvas.translate(82, 74);
    final shield = Path()
      ..moveTo(12, 2)
      ..lineTo(21, 5.5)
      ..lineTo(21, 12.5)
      ..cubicTo(21, 18.2, 17, 22.4, 12, 24.5)
      ..cubicTo(7, 22.4, 3, 18.2, 3, 12.5)
      ..lineTo(3, 5.5)
      ..close();
    canvas.drawPath(shield, Paint()..color = const Color(0xffd94b3d));
    canvas.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xffffffff),
    );
    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffffffff);
    canvas.drawLine(const Offset(12, 8), const Offset(12, 13.5), mark);
    canvas.drawLine(const Offset(12, 16.8), const Offset(12, 17.2), mark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MascotPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.cycle != cycle ||
      oldDelegate.blink != blink ||
      oldDelegate.withIconBackground != withIconBackground;
}
