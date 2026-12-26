import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../../core/solo_pilot_mascot.dart';

const _slides = [
  (
    image: 'restaurant-find-work-v2.jpg',
    chapter: '我 24 小时帮忙接单，你',
    title: '不用再到处找活了',
    description: '只要告诉我，你会什么，什么时候能干\n剩下的就交给我，机会主动来找你',
  ),
  (
    image: 'retail-two-people-v4.jpg',
    chapter: '干活时，我全程都在，你',
    title: '不用再怕搞砸了',
    description: '干活前帮你准备，遇到问题帮你想办法\n干完帮你攒好口碑，让下一次找活更容易',
  ),
  (
    image: 'repair-3c-soft-focus-v4.jpg',
    chapter: '结算时，我全程在盯，你',
    title: '不用再催账了',
    description: '你把活干好，结算就交给我\n交付完成后，我会确保足额到账',
  ),
];

class LoginPosters extends StatefulWidget {
  const LoginPosters({super.key, required this.onLogin, required this.onDemo});
  final VoidCallback onLogin;
  final VoidCallback onDemo;
  @override
  State<LoginPosters> createState() => _LoginPostersState();
}

class _LoginPostersState extends State<LoginPosters> {
  final controller = PageController();
  int page = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // The reference posters occupy a full phone screen. Let short landscape
      // viewports scroll vertically so that every scene and its CTA remain usable.
      final height = math.max(540.0, box.maxHeight);
      final safe = MediaQuery.viewPaddingOf(context);
      return SingleChildScrollView(
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              PageView.builder(
                controller: controller,
                itemCount: _slides.length,
                onPageChanged: (value) => setState(() => page = value),
                itemBuilder: (_, index) => _Poster(
                  index: index,
                  onLogin: widget.onLogin,
                  onDemo: widget.onDemo,
                ),
              ),
              Positioned(
                top: math.max(23, safe.top),
                left: 26,
                right: 16,
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SoloPilotMascot(
                          variant: MascotVariant.lockup,
                          size: rpx(82),
                          interactive: false,
                        ),
                      ),
                    ),
                    SizedBox(width: rpx(8)),
                    TextButton(
                      key: const ValueKey('demo-login'),
                      onPressed: widget.onDemo,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xff6043d6),
                        minimumSize: const Size(48, 36),
                        visualDensity: VisualDensity.standard,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        '直接体验',
                        style: TextStyle(
                          fontSize: rpx(26),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('open-login'),
                      onPressed: widget.onLogin,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xff585e53),
                        minimumSize: const Size(48, 36),
                        visualDensity: VisualDensity.standard,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text('登录', style: TextStyle(fontSize: rpx(30))),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: height <= 700
                    ? math.max(20, safe.bottom + 12)
                    : math.max(29, safe.bottom + 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      Semantics(
                        button: true,
                        selected: i == page,
                        label: '第${i + 1}屏，${_slides[i].title}',
                        child: InkResponse(
                          onTap: () => controller.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeOut,
                          ),
                          child: SizedBox(
                            width: rpx(60),
                            height: rpx(56),
                            child: Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                height: rpx(10),
                                width: page == i ? 23 : 5,
                                decoration: BoxDecoration(
                                  color: page == i
                                      ? const Color(0xff4b5843)
                                      : const Color(0xffc2c5b8),
                                  borderRadius: BorderRadius.circular(rpx(8)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Poster extends StatelessWidget {
  const _Poster({
    required this.index,
    required this.onLogin,
    required this.onDemo,
  });
  final int index;
  final VoidCallback onLogin, onDemo;

  static const _washes = [
    LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, .18, .25, .43, .65, .84, .93],
      colors: [
        Colors.white,
        Colors.white,
        Color(0xebffffff),
        Color(0x00ffffff),
        Color(0x00ffffff),
        Color(0xe6ffffff),
        Colors.white,
      ],
    ),
    LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, .18, .25, .4, .75, .87, .94],
      colors: [
        Colors.white,
        Colors.white,
        Color(0xe6ffffff),
        Color(0x00ffffff),
        Color(0x00ffffff),
        Color(0xd9ffffff),
        Colors.white,
      ],
    ),
    LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, .18, .24, .32, .36, .41, .46, .65, .84, .93],
      colors: [
        Colors.white,
        Colors.white,
        Color(0xfaffffff),
        Color(0xf0ffffff),
        Color(0xbfffffff),
        Color(0x47ffffff),
        Color(0x00ffffff),
        Color(0x00ffffff),
        Color(0xe6ffffff),
        Colors.white,
      ],
    ),
  ];
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final slide = _slides[index], short = box.maxHeight <= 700;
      final safe = MediaQuery.viewPaddingOf(context);
      return ColoredBox(
        color: Colors.white,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Transform.translate(
              offset: Offset(
                0,
                index == 1 ? 0 : (box.maxHeight * .05).clamp(24, 44),
              ),
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => (switch (index) {
                  0 => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black],
                    stops: [0, .12],
                  ),
                  2 => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black,
                      Colors.black,
                      Colors.transparent,
                    ],
                    stops: [.17, .31, .74, .84],
                  ),
                  _ => const LinearGradient(
                    colors: [Colors.black, Colors.black],
                  ),
                }).createShader(bounds),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix([
                    .94,
                    .09,
                    .01,
                    0,
                    0,
                    .03,
                    1.04,
                    .01,
                    0,
                    0,
                    .03,
                    .09,
                    .96,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ]),
                  child: Image.asset(
                    'assets/onboarding/${slide.image}',
                    fit: index == 2 ? BoxFit.contain : BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            if (index == 1)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0x80ffffff),
                      Color(0x6bffffff),
                      Color(0x38ffffff),
                      Color(0x0fffffff),
                      Color(0x00ffffff),
                    ],
                    stops: [0, .30, .48, .65, .82],
                  ),
                ),
              ),
            DecoratedBox(decoration: BoxDecoration(gradient: _washes[index])),
            Positioned(
              top: short
                  ? math.max(85, safe.top + 60)
                  : math.max(110, safe.top + 80),
              left: 26,
              right: 26,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slide.chapter,
                    style: TextStyle(
                      fontSize: rpx(18),
                      fontWeight: FontWeight.w500,
                      letterSpacing: 2,
                      color: Color(0xff777a69),
                    ),
                  ),
                  SizedBox(height: short ? 10 : 17),
                  Text(
                    slide.title,
                    style: TextStyle(
                      fontSize: (box.maxWidth * .095).clamp(32, 40),
                      fontWeight: FontWeight.w900,
                      color: const Color(0xff252b28),
                      letterSpacing: -1.5,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: short ? 10 : 16),
                  Text(
                    slide.description,
                    style: TextStyle(
                      fontSize: (box.maxWidth * .035).clamp(12, 14),
                      height: 1.95,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xff5b6056),
                    ),
                  ),
                ],
              ),
            ),
            if (index == 0)
              Positioned(
                left: 26,
                right: 26,
                bottom: (short ? 155 : 185) + safe.bottom,
                child: _Bubble(
                  child: Row(
                    children: [
                      SoloPilotMascot(
                        variant: MascotVariant.icon,
                        mood: MascotMood.proposing,
                        size: rpx(68),
                        interactive: false,
                      ),
                      SizedBox(width: rpx(22)),
                      Expanded(
                        child: Text(
                          '帮你找到「餐厅迎宾」的活了，明天 16:00-20:00 ...',
                          style: TextStyle(
                            fontSize: rpx(22),
                            fontWeight: FontWeight.w600,
                            color: Color(0xff343c30),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.north_east,
                        size: rpx(34),
                        color: Color(0xff848c79),
                      ),
                    ],
                  ),
                ),
              ),
            if (index == 1)
              Positioned(
                left: 26,
                top: box.maxHeight <= 600
                    ? 211
                    : short
                    ? 228
                    : 288,
                right: 26,
                bottom:
                    (box.maxHeight <= 600
                        ? 123
                        : short
                        ? 136
                        : 164) +
                    safe.bottom,
                child: _WorkStages(compact: short),
              ),
            if (index == 2) ...[
              Positioned(
                left: 26,
                right: 26,
                bottom: (short ? 170 : 205) + safe.bottom,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Bubble(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SoloPilotMascot(
                            variant: MascotVariant.icon,
                            mood: MascotMood.celebrating,
                            size: rpx(68),
                            interactive: false,
                          ),
                          SizedBox(width: rpx(16)),
                          Text('交付结果已确认'),
                        ],
                      ),
                    ),
                    SizedBox(height: rpx(22)),
                    Padding(
                      padding: EdgeInsets.only(left: rpx(38)),
                      child: _Bubble(child: Text('本次服务款，10 分钟内足额到账')),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 26,
                right: 26,
                bottom: (short ? 81 : 97) + safe.bottom,
                child: FilledButton(
                  onPressed: onDemo,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff6043d6),
                    textStyle: TextStyle(
                      fontSize: rpx(28),
                      fontWeight: FontWeight.w600,
                    ),
                    visualDensity: VisualDensity.standard,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size.fromHeight(55),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(rpx(30)),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('直接体验'),
                      SizedBox(width: rpx(28)),
                      Icon(Icons.arrow_forward),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xf5ffffff),
      borderRadius: BorderRadius.circular(rpx(30)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x09202820),
          blurRadius: 18,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Padding(
      padding: EdgeInsets.all(rpx(18)),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          fontSize: rpx(22),
          fontWeight: FontWeight.w600,
          color: Color(0xff3f4d35),
        ),
        child: child,
      ),
    ),
  );
}

class _WorkStages extends StatelessWidget {
  const _WorkStages({required this.compact});
  final bool compact;
  static const stages = [
    ('干活前', '要做什么、注意什么，提前帮你理清', ['✓ 任务清单', '✓ 注意事项']),
    ('开干时', '帮你启动「意外保险」，干活多一份保障', ['意外保险']),
    ('进行中', '遇到拿不准的，随时问我', ['你问', '我来帮你']),
    ('干完后', '帮你预审交付结果，拿到好评', ['更多机会', '↗']),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final rowHeight = box.maxHeight / stages.length;
      final showTags = !compact;
      return Stack(
        children: [
          Positioned(
            left: 14,
            top: 31,
            bottom: rowHeight - 31,
            width: 1,
            child: const ColoredBox(color: Color(0x55a4ad94)),
          ),
          for (final (i, stage) in stages.indexed)
            Positioned(
              top: i * rowHeight,
              left: 0,
              right: 0,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: rpx(32)),
                    child: SizedBox.square(
                      dimension: 29,
                      child: Center(
                        child: i == 0
                            ? OverflowBox(
                                maxWidth: 40,
                                maxHeight: 40,
                                child: SoloPilotMascot(
                                  variant: MascotVariant.icon,
                                  mood: MascotMood.listening,
                                  size: rpx(74),
                                  interactive: false,
                                ),
                              )
                            : Container(
                                width: rpx(22),
                                height: rpx(22),
                                decoration: BoxDecoration(
                                  color: const Color(0xff8b997b),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    width: rpx(6),
                                    color: const Color(0xf2ffffff),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                  SizedBox(width: rpx(18)),
                  Flexible(
                    child: SizedBox(
                      width: rpx(444),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(left: rpx(4)),
                            child: Text(
                              stage.$1,
                              style: TextStyle(
                                fontSize: rpx(22),
                                height: 1.4,
                                color: Color(0xff34432d),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            margin: EdgeInsets.only(top: rpx(8)),
                            padding: EdgeInsets.symmetric(
                              horizontal: rpx(18),
                              vertical: compact ? 5 : 8,
                            ),
                            decoration: BoxDecoration(
                              color: Color(0xf0ffffff),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(rpx(4)),
                                topRight: Radius.circular(rpx(26)),
                                bottomLeft: Radius.circular(rpx(26)),
                                bottomRight: Radius.circular(rpx(26)),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stage.$2,
                                  style: TextStyle(
                                    fontSize: rpx(20),
                                    height: 1.55,
                                    color: Color(0xff45533b),
                                  ),
                                ),
                                if (showTags)
                                  Padding(
                                    padding: EdgeInsets.only(top: rpx(12)),
                                    child: Row(
                                      mainAxisAlignment: i == 3
                                          ? MainAxisAlignment.spaceBetween
                                          : MainAxisAlignment.start,
                                      children: [
                                        for (final tag in stage.$3)
                                          Container(
                                            padding: EdgeInsets.symmetric(
                                              vertical: rpx(4),
                                              horizontal: rpx(10),
                                            ),
                                            margin: EdgeInsets.only(
                                              right: rpx(12),
                                            ),
                                            decoration: BoxDecoration(
                                              color: i == 3
                                                  ? Colors.transparent
                                                  : const Color(0xffeff1e8),
                                              borderRadius:
                                                  BorderRadius.circular(rpx(8)),
                                            ),
                                            child: Text(
                                              tag,
                                              style: TextStyle(
                                                fontSize: rpx(14),
                                                color: Color(0xff637a4c),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
