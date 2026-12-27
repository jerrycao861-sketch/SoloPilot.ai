import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/solo_pilot_mascot.dart';

/// 开屏的两种使用方式。
enum SplashMode {
  /// 首次进入 / Demo 首屏：带打招呼和进入按钮。
  welcome,

  /// 日常冷启动自动闪屏：播放进度并自动结束。
  launch,
}

/// SoloPilot · 有余 — 移动端 / 响应式开屏页。
///
/// 统一复用复古领航风镜品牌形象，支持「欢迎开屏」和「自动闪屏」两种模式。
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.mode = SplashMode.welcome,
    this.theme = MascotTheme.light,
    this.durationMs = 2200,
    this.onComplete,
  });

  /// welcome：首次进入 / Demo 首屏；launch：日常冷启动自动闪屏。
  final SplashMode mode;

  /// 浅色暖杏或深色夜航。
  final MascotTheme theme;

  /// launch 模式下自动结束时长（ms），默认 2200ms。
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
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.hardEdge,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(gradient: palette.background),
                ),
                Positioned(
                  left: constraints.maxWidth / 2 - 160,
                  top: constraints.maxHeight * .34 - 160,
                  child: IgnorePointer(
                    child: AnimatedScale(
                      scale: _auraExpanded ? 1.1 : 1,
                      duration: const Duration(milliseconds: 1800),
                      curve: Curves.easeInOut,
                      child: AnimatedOpacity(
                        opacity: _auraExpanded ? .95 : .72,
                        duration: const Duration(milliseconds: 1800),
                        curve: Curves.easeInOut,
                        child: SizedBox.square(
                          dimension: 320,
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
                if (widget.mode == SplashMode.welcome)
                  _content(palette)
                else
                  SafeArea(child: _content(palette)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(_SplashPalette palette) => LayoutBuilder(
    builder: (context, constraints) {
      if (widget.mode == SplashMode.welcome && constraints.maxHeight >= 760) {
        return _welcomeLayout(palette, constraints);
      }
      final children = [
        _Reveal(
          animation: _intro,
          startMs: 250,
          endMs: 800,
          child: _BrandBadge(palette: palette),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: _stage(palette),
        ),
        _Reveal(
          animation: _intro,
          startMs: 740,
          endMs: 1290,
          child: _actions(palette),
        ),
      ];

      if (constraints.maxHeight >= 760) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(26, 56, 26, 38),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: children,
          ),
        );
      }

      return SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(26, 28, 26, 24),
        child: Column(children: children),
      );
    },
  );

  /// 欢迎页按品牌参考图的比例落位（而不是 spaceBetween 顶底撑开）：
  /// 390 宽基准：顶标 8.7%、mascot 顶部 20.7%、标题 44.4%、主张 49.9%、
  /// 卖点 54.2%、气泡 59.6%、主按钮 82.4%、脚注距底 7%。所有尺寸随宽度缩放。
  Widget _welcomeLayout(_SplashPalette palette, BoxConstraints box) {
    final w = math.min(box.maxWidth, 430.0);
    final h = box.maxHeight;
    final scale = w / 390.0;
    final side = (box.maxWidth - w) / 2;
    Widget at({
      required double top,
      required Widget child,
      double left = 0,
      double right = 0,
    }) => Positioned(
      top: top,
      left: side + left,
      right: side + right,
      child: child,
    );
    Widget centered({required double top, required Widget child}) => Positioned(
      top: top,
      left: side,
      right: side,
      child: Center(child: child),
    );

    return Stack(
      children: [
        centered(
          top: h * .087,
          child: _Reveal(
            animation: _intro,
            startMs: 250,
            endMs: 800,
            child: _BrandBadge(palette: palette, welcomeScale: scale),
          ),
        ),
        centered(
          top: h * .219,
          child: _MascotIntro(
            animation: _intro,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoloPilotMascot(
                mood: MascotMood.proposing,
                size: w * .49,
                variant: MascotVariant.mascot,
                interactive: true,
                semanticLabel: 'SoloPilot 有余',
              ),
            ),
          ),
        ),
        centered(
          top: h * .444,
          child: _Reveal(
            animation: _intro,
            startMs: 250,
            endMs: 800,
            child: _title(palette, scale: scale),
          ),
        ),
        centered(
          top: h * .499,
          child: _Reveal(
            animation: _intro,
            startMs: 420,
            endMs: 970,
            child: Text(
              '把自由时间，经营成有余收入',
              style: TextStyle(
                color: palette.subText,
                fontSize: w * .043,
                fontWeight: FontWeight.w600,
                letterSpacing: .2,
              ),
            ),
          ),
        ),
        centered(
          top: h * .542,
          child: _Reveal(
            animation: _intro,
            startMs: 420,
            endMs: 970,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 7 * scale,
              runSpacing: 7 * scale,
              children: [
                for (final tag in const ['跨渠道机会', '有效时薪最优', '确认才改动日程'])
                  _GlassPill(
                    palette: palette,
                    padding: EdgeInsets.symmetric(
                      horizontal: 11 * scale,
                      vertical: 5 * scale,
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        color: palette.pillText,
                        fontSize: 12.3 * scale,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        at(
          top: h * .596,
          left: w * .078,
          right: w * .078,
          child: _Reveal(
            animation: _intro,
            startMs: 580,
            endMs: 1130,
            child: _GreetingCard(palette: palette, welcomeScale: scale),
          ),
        ),
        at(
          top: h * .824,
          left: w * .075,
          right: w * .075,
          child: _Reveal(
            animation: _intro,
            startMs: 740,
            endMs: 1290,
            child: _EnterButton(
              palette: palette,
              onPressed: _handleEnter,
              welcomeScale: scale,
            ),
          ),
        ),
        Positioned(
          bottom: h * .07,
          left: side,
          right: side,
          child: _Reveal(
            animation: _intro,
            startMs: 740,
            endMs: 1290,
            child: Text(
              '独立第三方 · 只站在你的收益一边',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.footer,
                fontSize: w * .0333,
                letterSpacing: .23,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stage(_SplashPalette palette) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MascotIntro(
            animation: _intro,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoloPilotMascot(
                mood: widget.mode == SplashMode.welcome
                    ? MascotMood.proposing
                    : MascotMood.idle,
                size: widget.mode == SplashMode.launch ? 168 : 154,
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
            child: _title(palette),
          ),
          _Reveal(
            animation: _intro,
            startMs: 420,
            endMs: 970,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: widget.mode == SplashMode.welcome ? 18 : 0,
              ),
              child: Text(
                '把自由时间，经营成有余收入',
                style: TextStyle(
                  color: palette.subText,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  letterSpacing: .3,
                ),
              ),
            ),
          ),
          if (widget.mode == SplashMode.welcome) ...[
            _Reveal(
              animation: _intro,
              startMs: 420,
              endMs: 970,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final tag in const ['跨渠道机会', '有效时薪最优', '确认才改动日程'])
                      _GlassPill(
                        palette: palette,
                        child: Text(
                          tag,
                          style: TextStyle(
                            color: palette.pillText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _Reveal(
              animation: _intro,
              startMs: 580,
              endMs: 1130,
              child: _GreetingCard(palette: palette),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _title(_SplashPalette palette, {double scale = 1}) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'SoloPilot',
          style: TextStyle(
            color: palette.title,
            fontSize: 30 * scale,
            fontWeight: FontWeight.w800,
            letterSpacing: -.9 * scale,
            height: 1.15,
          ),
        ),
        SizedBox(width: 8 * scale),
        Text(
          '·',
          style: TextStyle(
            color: palette.dot,
            fontSize: 24 * scale,
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
        SizedBox(width: 8 * scale),
        Text(
          '有余',
          style: TextStyle(
            color: palette.accent,
            fontSize: 28 * scale,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.12 * scale,
            height: 1.15,
          ),
        ),
      ],
    ),
  );

  Widget _actions(_SplashPalette palette) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.mode == SplashMode.welcome)
            _EnterButton(palette: palette, onPressed: _handleEnter)
          else
            _LaunchProgress(palette: palette, started: _barStarted),
          const SizedBox(height: 12),
          Text(
            '独立第三方 · 只站在你的收益一边',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.footer,
              fontSize: 11.5,
              letterSpacing: .23,
            ),
          ),
        ],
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

class _BrandBadge extends StatelessWidget {
  const _BrandBadge({required this.palette, this.welcomeScale});
  final _SplashPalette palette;
  final double? welcomeScale;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.pillBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: palette.pillBorder),
        ),
        child: Padding(
          padding: welcomeScale == null
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 5)
              : EdgeInsets.symmetric(
                  horizontal: 15 * welcomeScale!,
                  vertical: 7 * welcomeScale!,
                ),
          child: Text(
            'PERSONAL EARNINGS AGENT',
            style: TextStyle(
              color: palette.topBadgeText,
              fontSize: welcomeScale == null ? 11 : 13 * welcomeScale!,
              fontWeight: FontWeight.w600,
              letterSpacing: welcomeScale == null ? .88 : 1.1 * welcomeScale!,
              height: 1.2,
            ),
          ),
        ),
      ),
    ),
  );
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.palette, required this.child, this.padding});
  final _SplashPalette palette;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.pillBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: palette.pillBorder),
        ),
        child: Padding(
          padding:
              padding ??
              const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: child,
        ),
      ),
    ),
  );
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.palette, this.welcomeScale});
  final _SplashPalette palette;
  final double? welcomeScale;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: welcomeScale == null
        ? const EdgeInsets.symmetric(horizontal: 16, vertical: 13)
        : EdgeInsets.symmetric(
            horizontal: 17 * welcomeScale!,
            vertical: 15 * welcomeScale!,
          ),
    decoration: BoxDecoration(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(
        welcomeScale == null ? 18 : 20 * welcomeScale!,
      ),
      border: Border.all(color: palette.cardBorder),
      boxShadow: [
        BoxShadow(
          color: palette.cardShadow,
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Text.rich(
      TextSpan(
        style: TextStyle(
          color: palette.cardText,
          fontSize: welcomeScale == null ? 13 : 14.6 * welcomeScale!,
          height: 1.6,
        ),
        children: [
          const TextSpan(text: '嗨，我是你的领航经营副驾 '),
          TextSpan(
            text: '有余',
            style: TextStyle(
              color: palette.accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          const TextSpan(text: '。告诉我你的空闲时段与收入目标，我来帮你算清每一小时值多少钱。'),
        ],
      ),
    ),
  );
}

class _EnterButton extends StatelessWidget {
  const _EnterButton({
    required this.palette,
    required this.onPressed,
    this.welcomeScale,
  });
  final _SplashPalette palette;
  final VoidCallback onPressed;
  final double? welcomeScale;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: palette.buttonGradient,
      borderRadius: BorderRadius.circular(
        welcomeScale == null ? 16 : 26 * welcomeScale!,
      ),
      boxShadow: [
        BoxShadow(
          color: palette.buttonShadow,
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(
        welcomeScale == null ? 16 : 26 * welcomeScale!,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: double.infinity,
          height: welcomeScale == null ? 50 : 53 * welcomeScale!,
          child: Center(
            child: Text(
              '开启我的有余经营 →',
              style: TextStyle(
                color: const Color(0xffffffff),
                fontSize: welcomeScale == null ? 15.5 : 17.5 * welcomeScale!,
                fontWeight: FontWeight.w700,
                letterSpacing: .31,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _LaunchProgress extends StatelessWidget {
  const _LaunchProgress({required this.palette, required this.started});
  final _SplashPalette palette;
  final bool started;

  @override
  Widget build(BuildContext context) => Container(
    width: 148,
    height: 3.5,
    decoration: BoxDecoration(
      color: palette.progressTrack,
      borderRadius: BorderRadius.circular(999),
    ),
    clipBehavior: Clip.antiAlias,
    child: started
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1900),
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
          ? const Color(0xff231d1a)
          : const Color(0xfff7e8d5);

  final MascotTheme theme;
  final bool dark;
  final Color backgroundEnd;

  LinearGradient get background => LinearGradient(
    begin: const Alignment(-.2, -1),
    end: const Alignment(.2, 1),
    stops: const [0, .54, 1],
    colors: dark
        ? const [Color(0xff16181e), Color(0xff1c1b20), Color(0xff231d1a)]
        : const [Color(0xfffffdf9), Color(0xfffbf3e7), Color(0xfff7e8d5)],
  );

  RadialGradient get aura => RadialGradient(
    colors: dark
        ? const [Color(0x33f09b46), Color(0x14d45743), Color(0x00d45743)]
        : const [Color(0x85ffd68e), Color(0x29f4ad8a), Color(0x00f4ad8a)],
    stops: const [0, .45, .72],
  );

  Color get title => dark ? const Color(0xfffaf8f5) : const Color(0xff1b1e24);
  Color get subText => dark ? const Color(0xffa6a39d) : const Color(0xff6a655e);
  Color get accent => dark ? const Color(0xfff07865) : const Color(0xffd45743);
  Color get dot => dark ? const Color(0xff52555e) : const Color(0xffd4c6b5);
  Color get topBadgeText =>
      dark ? const Color(0xff9e8d7b) : const Color(0xff9e7858);
  Color get footer => dark ? const Color(0xff767984) : const Color(0xff9a8f82);
  Color get pillBg => dark ? const Color(0x0fffffff) : const Color(0xb8ffffff);
  Color get pillBorder =>
      dark ? const Color(0x1affffff) : const Color(0xbfe5cdb0);
  Color get pillText =>
      dark ? const Color(0xffe5ddd3) : const Color(0xff6b4f39);
  Color get cardBg => dark ? const Color(0x0fffffff) : const Color(0xdbffffff);
  Color get cardBorder =>
      dark ? const Color(0x17ffffff) : const Color(0xccebd6be);
  Color get cardText =>
      dark ? const Color(0xffdcd7d0) : const Color(0xff3e3a35);
  Color get cardShadow =>
      dark ? const Color(0x47000000) : const Color(0x128a5a2b);
  Color get buttonShadow =>
      dark ? const Color(0x52d45743) : const Color(0x2e15171b);
  Color get progressTrack =>
      dark ? const Color(0x1affffff) : const Color(0x2ea07348);

  LinearGradient get buttonGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xffee7460), Color(0xffd45743)]
        : const [Color(0xff24262c), Color(0xff15171b)],
  );

  SystemUiOverlayStyle get overlayStyle => dark
      ? SystemUiOverlayStyle.light.copyWith(
          statusBarColor: const Color(0x00000000),
        )
      : SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: const Color(0x00000000),
        );
}
