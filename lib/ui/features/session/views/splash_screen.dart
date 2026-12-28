import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/solo_pilot_mascot.dart';

/// 开屏的两种使用方式。
enum SplashMode {
  /// 首次进入 / Demo 首屏：品牌开屏 + 进入按钮。
  welcome,

  /// 日常冷启动自动闪屏：播放进度并自动结束。
  launch,
}

/// SoloPilot · 有余 — 移动端 / 响应式开屏页。
///
/// 方案 A 极致留白：品牌形象、SoloPilot · 有余、主张、进入按钮，
/// 支持「欢迎开屏」和「自动闪屏」两种模式。
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.mode = SplashMode.welcome,
    this.theme = MascotTheme.light,
    this.durationMs = 1600,
    this.onComplete,
  });

  /// welcome：首次进入 / Demo 首屏；launch：日常冷启动自动闪屏。
  final SplashMode mode;

  /// 浅色暖杏或深色夜航。
  final MascotTheme theme;

  /// launch 模式下自动结束时长（ms），默认 1600ms。
  final int durationMs;

  /// 点击进入或自动闪屏结束后的回调。
  final VoidCallback? onComplete;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _introDuration = Duration(milliseconds: 1400);
  static const _exitDuration = Duration(milliseconds: 280);

  late final AnimationController _intro;
  Timer? _exitTimer;
  Timer? _completeTimer;
  Timer? _auraTimer;
  Timer? _barTimer;
  bool _exiting = false;
  bool _completed = false;
  bool _auraExpanded = false;
  bool _barStarted = false;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(vsync: this, duration: _introDuration)
      ..forward();
    _auraTimer = Timer.periodic(const Duration(milliseconds: 2600), (_) {
      if (!mounted || _exiting) return;
      setState(() => _auraExpanded = !_auraExpanded);
    });
    _armTimers();
  }

  @override
  void didUpdateWidget(SplashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode ||
        oldWidget.durationMs != widget.durationMs) {
      _cancelTimers();
      _exiting = false;
      _completed = false;
      _barStarted = false;
      _intro.forward(from: 0);
      _armTimers();
    }
  }

  void _armTimers() {
    if (widget.mode != SplashMode.launch) return;
    final total = math.max(800, widget.durationMs);
    final exitAt = math.max(800, total - 320);
    _exitTimer = Timer(Duration(milliseconds: exitAt), () {
      if (!mounted || _exiting) return;
      setState(() => _exiting = true);
    });
    _completeTimer = Timer(Duration(milliseconds: total), _complete);
    _barTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      setState(() => _barStarted = true);
    });
  }

  void _handleEnter() {
    if (_exiting) return;
    setState(() => _exiting = true);
    _exitTimer?.cancel();
    _exitTimer = Timer(const Duration(milliseconds: 260), _complete);
  }

  void _complete() {
    if (_completed || !mounted) return;
    _completed = true;
    widget.onComplete?.call();
  }

  void _cancelTimers() {
    _exitTimer?.cancel();
    _completeTimer?.cancel();
    _barTimer?.cancel();
  }

  @override
  void dispose() {
    _cancelTimers();
    _auraTimer?.cancel();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _SplashPalette(widget.theme);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.overlayStyle,
      child: Scaffold(
        backgroundColor: palette.backgroundEnd,
        body: AnimatedOpacity(
          opacity: _exiting ? 0 : 1,
          duration: _exitDuration,
          curve: Curves.ease,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final auraSize = constraints.maxWidth * 1.12;
              return Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.hardEdge,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(gradient: palette.background),
                  ),
                  Positioned(
                    left: (constraints.maxWidth - auraSize) / 2,
                    top: constraints.maxHeight * .37 - auraSize / 2,
                    child: IgnorePointer(
                      child: AnimatedScale(
                        scale: _auraExpanded ? 1.08 : 1,
                        duration: const Duration(milliseconds: 1800),
                        curve: Curves.easeInOut,
                        child: AnimatedOpacity(
                          opacity: _auraExpanded ? 1 : .82,
                          duration: const Duration(milliseconds: 1800),
                          curve: Curves.easeInOut,
                          child: SizedBox.square(
                            dimension: auraSize,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: palette.aura,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SafeArea(child: _content(palette)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// 方案 A：极致留白。只保留 mascot、品牌字标、主张与底部主操作，
  /// 通过上下弹性留白把视觉重心放在画面中上部。
  Widget _content(_SplashPalette palette) => LayoutBuilder(
    builder: (context, box) {
      final w = math.min(box.maxWidth, 430.0);
      final k = w / 356.0;
      return Center(
        child: SizedBox(
          width: w,
          height: box.maxHeight,
          child: Column(
            children: [
              const Spacer(flex: 78),
              _stage(palette, k),
              const Spacer(flex: 108),
              _footer(palette, w, k),
              SizedBox(height: 12 * k),
            ],
          ),
        ),
      );
    },
  );

  Widget _stage(_SplashPalette palette, double k) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _MascotIntro(
        animation: _intro,
        child: Padding(
          padding: EdgeInsets.only(bottom: 10 * k),
          child: SoloPilotMascot(
            mood: widget.mode == SplashMode.welcome
                ? MascotMood.proposing
                : MascotMood.idle,
            size: 208 * k,
            variant: MascotVariant.mascot,
            interactive: widget.mode == SplashMode.welcome,
            semanticLabel: 'SoloPilot 有余',
          ),
        ),
      ),
      _Reveal(
        animation: _intro,
        startMs: 250,
        endMs: 800,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8 * k),
          child: FittedBox(fit: BoxFit.scaleDown, child: _brandRow(palette, k)),
        ),
      ),
      SizedBox(height: 10 * k),
      _Reveal(
        animation: _intro,
        startMs: 420,
        endMs: 970,
        child: Text(
          '时间归自己，收入更有余',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.subText,
            fontSize: 15.5 * k,
            fontWeight: FontWeight.w500,
            letterSpacing: 15.5 * k * .04,
            height: 1.4,
          ),
        ),
      ),
    ],
  );

  Widget _brandRow(_SplashPalette palette, double k) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Text(
        'SoloPilot',
        style: TextStyle(
          color: palette.title,
          fontSize: 32 * k,
          fontWeight: FontWeight.w800,
          letterSpacing: -32 * k * .03,
          height: 1.1,
        ),
      ),
      SizedBox(width: 10 * k),
      Container(
        width: 5 * k,
        height: 5 * k,
        decoration: BoxDecoration(color: palette.dot, shape: BoxShape.circle),
      ),
      SizedBox(width: 10 * k),
      Text(
        '有余',
        style: TextStyle(
          color: palette.accent,
          fontSize: 29 * k,
          fontWeight: FontWeight.w800,
          letterSpacing: 29 * k * .03,
          height: 1.1,
        ),
      ),
    ],
  );

  Widget _footer(_SplashPalette palette, double w, double k) => SizedBox(
    width: w - 56 * k,
    height: 58 * k,
    child: Center(
      child: _Reveal(
        animation: _intro,
        startMs: 740,
        endMs: 1290,
        child: widget.mode == SplashMode.welcome
            ? _EnterButton(palette: palette, onPressed: _handleEnter, k: k)
            : _LaunchProgress(palette: palette, started: _barStarted, k: k),
      ),
    ),
  );
}

/// 同一时间轴上的淡入 + 上移。
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.animation,
    required this.startMs,
    required this.endMs,
    required this.child,
  });

  final Animation<double> animation;
  final int startMs;
  final int endMs;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final t = ((animation.value * 1400 - startMs) / (endMs - startMs)).clamp(
        0.0,
        1.0,
      );
      final p = Curves.easeOutCubic.transform(t);
      return Opacity(
        opacity: p,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - p)),
          child: child,
        ),
      );
    },
  );
}

/// 主形象入场：20px 上移 + 0.84 缩放，中间略微过冲再回到 1。
class _MascotIntro extends StatelessWidget {
  const _MascotIntro({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final t = (animation.value * 1400 / 780).clamp(0.0, 1.0);
      final first = t / .65;
      double y;
      double scale;
      double opacity;
      if (t < .65) {
        final p = Curves.easeOutCubic.transform(first);
        y = 20 - 24 * p;
        scale = .84 + .19 * p;
        opacity = Curves.easeOut.transform(first);
      } else {
        final p = Curves.easeOutCubic.transform((t - .65) / .35);
        y = -4 + 4 * p;
        scale = 1.03 - .03 * p;
        opacity = 1;
      }
      return Opacity(
        opacity: opacity,
        child: Transform.translate(
          offset: Offset(0, y),
          child: Transform.scale(scale: scale, child: child),
        ),
      );
    },
  );
}

class _EnterButton extends StatelessWidget {
  const _EnterButton({
    required this.palette,
    required this.onPressed,
    required this.k,
  });

  final _SplashPalette palette;
  final VoidCallback onPressed;
  final double k;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(999);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: palette.dark
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xff23252c), Color(0xff15171c)],
              ),
        color: palette.dark ? const Color(0xfff5f4f0) : null,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: palette.dark
                ? const Color(0x57000000)
                : const Color(0x28181a1f),
            blurRadius: 28,
            offset: Offset(0, palette.dark ? 10 : 12),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 54 * k,
            width: double.infinity,
            child: Center(
              child: Text(
                '开启有余',
                style: TextStyle(
                  color: palette.dark ? const Color(0xff141519) : Colors.white,
                  fontSize: 16 * k,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 16 * k * .04,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LaunchProgress extends StatelessWidget {
  const _LaunchProgress({
    required this.palette,
    required this.started,
    required this.k,
  });

  final _SplashPalette palette;
  final bool started;
  final double k;

  @override
  Widget build(BuildContext context) => Container(
    width: 112 * k,
    height: 3 * k,
    decoration: BoxDecoration(
      color: palette.progressTrack,
      borderRadius: BorderRadius.circular(999),
    ),
    clipBehavior: Clip.antiAlias,
    child: started
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1200),
            curve: const Cubic(.25, .8, .25, 1),
            builder: (context, value, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xfff09b36), palette.accent],
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          )
        : const SizedBox.shrink(),
  );
}

class _SplashPalette {
  _SplashPalette(this.theme)
    : dark = theme == MascotTheme.dark,
      backgroundEnd = theme == MascotTheme.dark
          ? const Color(0xff221c18)
          : const Color(0xfff6e7d3);

  final MascotTheme theme;
  final bool dark;
  final Color backgroundEnd;

  LinearGradient get background => LinearGradient(
    begin: const Alignment(-.15, -1),
    end: const Alignment(.15, 1),
    stops: const [0, .58, 1],
    colors: dark
        ? const [Color(0xff14161b), Color(0xff19191f), Color(0xff221c18)]
        : const [Color(0xfffffdfb), Color(0xfffcf5ea), Color(0xfff6e7d3)],
  );

  RadialGradient get aura => RadialGradient(
    colors: dark
        ? const [Color(0x2ef2a64e), Color(0x0dd45743), Color(0x00d45743)]
        : const [Color(0x61ffd68e), Color(0x1ff8c284), Color(0x00f8c284)],
    stops: const [0, .44, .72],
  );

  Color get title => dark ? const Color(0xfff5f4f0) : const Color(0xff181a1f);
  Color get subText => dark ? const Color(0xffaeaba5) : const Color(0xff6d6257);
  Color get accent => dark ? const Color(0xfff07865) : const Color(0xffd45743);
  Color get dot => dark ? const Color(0xff76716b) : const Color(0xffc9b6a0);
  Color get progressTrack =>
      dark ? const Color(0x29ffffff) : const Color(0x29a07348);

  SystemUiOverlayStyle get overlayStyle => dark
      ? SystemUiOverlayStyle.light.copyWith(
          statusBarColor: const Color(0x00000000),
        )
      : SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: const Color(0x00000000),
        );
}
