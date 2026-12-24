import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// 和 旧版 App（uview-plus 的细线图标）同样式的图标，自己画的矢量，不依赖图标字体。
/// 用法同 [Icon]；没画过的图标照常显示 Material 的。
class PaIcon extends Icon {
  const PaIcon(super.icon, {super.key, super.size, super.color});

  @override
  Widget build(BuildContext context) {
    final glyph = _glyphs[icon];
    if (glyph == null) return super.build(context);
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    return ExcludeSemantics(
      // 外层给了更大的固定尺寸时，图标居中、不跟着放大（同 Icon）。
      child: SizedBox.square(
        dimension: side,
        child: Center(
          child: CustomPaint(
            size: Size.square(side),
            painter: _GlyphPainter(
              glyph,
              color ?? theme.color ?? const Color(0xff000000),
            ),
          ),
        ),
      ),
    );
  }
}

/// 96×96 的画布：[line] 描边，[fill] 填实，[cut] 在填实的底上镂空。
class _Glyph {
  const _Glyph(this.line, {this.fill = '', this.cut = ''});
  final String line, fill, cut;
}

const _ring = 'M9.5 48 A38.5 38.5 0 1 1 86.5 48 A38.5 38.5 0 1 1 9.5 48 Z';
const _disc = 'M6.5 48 A41.5 41.5 0 1 1 89.5 48 A41.5 41.5 0 1 1 6.5 48 Z';
const _tick = 'M28 50 L42 64 L68 38.5';
const _cross = 'M36 36 L60 60 M60 36 L36 60';
const _starPath =
    'M48 16 L60 37 L82 41.5 L65 58 L70 80 L48 70.5 L26 80 L31 58 L14 41.5 L36 37 Z';
const _file =
    'M61 15.5 H28.5 A4 4 0 0 0 24.5 19.5 V72 A4 4 0 0 0 28.5 76 H73 A4 4 0 0 0 77 72 V31 Z '
    'M61 16 V31 H76 M34.5 31.5 H48 M34.5 45.5 H62 M34.5 59.5 H62';
const _left = _Glyph('M65.5 14 L31 47.5 L65.5 81.5');
const _right = _Glyph('M30.5 14 L65 47.5 L30.5 81.5');
const _down = _Glyph('M14 31 L48 65 L82 31');
const _up = _Glyph('M14 65 L48 31 L82 65');
const _document = _Glyph(_file);
const _camera = _Glyph(
  'M36 30 L41 21.5 H55 L60 30 H75 A5 5 0 0 1 80 35 V68.5 A5 5 0 0 1 75 73.5 H21.5 '
  'A5 5 0 0 1 16.5 68.5 V35 A5 5 0 0 1 21.5 30 Z '
  'M34.5 50.5 A13.5 13.5 0 1 1 61.5 50.5 A13.5 13.5 0 1 1 34.5 50.5 Z',
);
const _lock = _Glyph(
  'M25.5 43 H70 A5 5 0 0 1 75 48 V73.5 A5 5 0 0 1 70 78.5 H25.5 A5 5 0 0 1 20.5 73.5 V48 '
  'A5 5 0 0 1 25.5 43 Z M35 43 V31 A13.5 13.5 0 0 1 62 31 V43 M47.5 52 V60',
);
const _chat = _Glyph(
  'M36 71 A32.5 27.5 0 1 0 26 66 L23.5 78 Z',
  fill:
      'M30 45.5 A3.5 3.5 0 1 1 37 45.5 A3.5 3.5 0 1 1 30 45.5 Z '
      'M45 45.5 A3.5 3.5 0 1 1 52 45.5 A3.5 3.5 0 1 1 45 45.5 Z '
      'M60.5 45.5 A3.5 3.5 0 1 1 67.5 45.5 A3.5 3.5 0 1 1 60.5 45.5 Z',
);
const _money = _Glyph(
  '$_ring M31.5 28 L48 43.5 L65 28 M48 43.5 V69 M32 46 H65 M32 58.5 H65',
);
const _star = _Glyph(_starPath);
const _starFill = _Glyph(_starPath, fill: _starPath);

final _glyphs = <IconData, _Glyph>{
  Icons.arrow_back_ios_new: _left,
  Icons.arrow_forward_ios: _right,
  Icons.chevron_right: _right,
  Icons.expand_more: _down,
  Icons.keyboard_arrow_down: _down,
  Icons.expand_less: _up,
  Icons.keyboard_arrow_up: _up,
  Icons.arrow_upward: const _Glyph('M15.5 46 L48.5 14.5 L81.5 46 M48.5 15 V81'),
  Icons.arrow_forward: const _Glyph('M50 15 L82.5 48 L50 81 M15 48 H82'),
  Icons.location_on_outlined: const _Glyph(
    'M48 86 C40 82 17 62 17 41 A31 31 0 0 1 79 41 C79 62 56 82 48 86 Z '
    'M37.5 42 A10.5 10.5 0 1 1 58.5 42 A10.5 10.5 0 1 1 37.5 42 Z',
  ),
  // 定位关闭：定位点加一道斜杠。
  Icons.location_off_outlined: const _Glyph(
    'M48 86 C40 82 17 62 17 41 A31 31 0 0 1 79 41 C79 62 56 82 48 86 Z '
    'M37.5 42 A10.5 10.5 0 1 1 58.5 42 A10.5 10.5 0 1 1 37.5 42 Z M14 14 L82 82',
  ),
  // 当前位置：准星。
  Icons.my_location: const _Glyph(
    'M22 48 A26 26 0 1 1 74 48 A26 26 0 1 1 22 48 Z '
    'M48 10 V22 M48 74 V86 M10 48 H22 M74 48 H86',
    fill: 'M39 48 A9 9 0 1 1 57 48 A9 9 0 1 1 39 48 Z',
  ),
  // 常用出发地：小房子。
  Icons.home_outlined: const _Glyph(
    'M14 45 L48 16 L82 45 M24 37 V78 A3 3 0 0 0 27 81 H69 A3 3 0 0 0 72 78 V37 '
    'M40 81 V58 H56 V81',
  ),
  Icons.edit_outlined: const _Glyph(
    'M61 20 L75 33 L40 67 L25 70 L28 55 Z M53 28.5 L67 41 M17 74 H79',
  ),
  Icons.check: const _Glyph('M16.5 46.5 L38 68.5 L79.5 27.5'),
  Icons.close: const _Glyph('M20 19.5 L76.5 76 M76.5 19.5 L20 76'),
  Icons.add: const _Glyph('M48 10 V86 M10 48 H86'),
  Icons.photo_camera_outlined: _camera,
  Icons.add_a_photo_outlined: _camera,
  Icons.description_outlined: _document,
  Icons.receipt_long_outlined: _document,
  Icons.shield_outlined: _lock,
  Icons.lock_outline: _lock,
  Icons.schedule: const _Glyph('$_ring M48 25.5 V48 L64 55.5'),
  Icons.notifications_none: const _Glyph(
    'M19 73 C19 66 22 61 27 58 V41 A21 21 0 0 1 69 41 V58 C74 61 77 66 77 73 Z '
    'M41 20 A7 7 0 0 1 55 20 M39.5 76 A8.5 8.5 0 0 0 56.5 76',
  ),
  Icons.chat_bubble_outline: _chat,
  Icons.headset_mic_outlined: _chat,
  Icons.calendar_today_outlined: const _Glyph(
    'M24 25.5 H71 A4 4 0 0 1 75 29.5 V71.5 A4 4 0 0 1 71 75.5 H24 A4 4 0 0 1 20 71.5 V29.5 '
    'A4 4 0 0 1 24 25.5 Z M20 44.5 H75 M35 20 V31 M60 20 V31 M32 59 H38 M50 59 H62',
  ),
  Icons.account_balance_wallet_outlined: _money,
  Icons.currency_yen: _money,
  Icons.workspace_premium_outlined: const _Glyph(
    '',
    fill:
        'M12.5 19.5 H44 V22 C39.5 22 38 24 39.5 28 C42 36 47 46 52.5 57 C58 46 62 36 64 29 '
        'C65 24 62 22 59 22 V19.5 H83 V22 C78.5 22.5 75 26 72 32 L53 73 C51.5 77.5 44.5 77.5 43 73 '
        'L24 33 C20 26 17 22.5 12.5 22 Z',
  ),
  Icons.star_outline: _star,
  Icons.star_outline_rounded: _star,
  Icons.auto_awesome_outlined: _star,
  Icons.star_rounded: _starFill,
  Icons.info_outline: const _Glyph(
    '$_ring M48 44.5 V66',
    fill: 'M44 30 A4 4 0 1 1 52 30 A4 4 0 1 1 44 30 Z',
  ),
  Icons.help_outline: const _Glyph(
    '$_ring M33.5 40 A14.5 14.5 0 1 1 55 52.5 C50 55 48 56 48 60',
    fill: 'M44.3 69 A3.7 3.7 0 1 1 51.7 69 A3.7 3.7 0 1 1 44.3 69 Z',
  ),
  Icons.check_circle_outline: const _Glyph('$_ring $_tick'),
  Icons.highlight_off: const _Glyph('$_ring $_cross'),
  Icons.cancel: const _Glyph('', fill: _disc, cut: _cross),
  Icons.play_circle_outline: const _Glyph('$_ring M40 34 V63 L66 48.5 Z'),
  Icons.assignment_outlined: const _Glyph(
    'M34 20 H26 A6 6 0 0 0 20 26 V73.5 A6 6 0 0 0 26 79.5 H70 A6 6 0 0 0 76 73.5 V26 '
    'A6 6 0 0 0 70 20 H62 M45 20 H51 M33 39.5 H63 M33 51 H63 M33 62.5 H63',
  ),
  Icons.confirmation_number_outlined: const _Glyph(
    'M23 21.5 H73 A6 6 0 0 1 79 27.5 V39 A9 9 0 0 0 79 57 V69 A6 6 0 0 1 73 75 H23 '
    'A6 6 0 0 1 17 69 V57 A9 9 0 0 0 17 39 V27.5 A6 6 0 0 1 23 21.5 Z M38 41.5 H58 M38 54.5 H58',
  ),
  Icons.mic_none: const _Glyph(
    'M25.5 42 V48 A22.7 23 0 0 0 71 48 V42 M48 71 V84 M35.5 84.5 H61',
    fill:
        'M35.5 21.5 A12.5 12.5 0 0 1 60.5 21.5 V48 A12.5 12.5 0 0 1 35.5 48 Z',
  ),
  Icons.menu: const _Glyph('M17.5 24.5 H78 M17.5 48 H78 M17.5 72 H78'),
  Icons.person_outline: const _Glyph(
    'M34.5 32 A13.5 13.5 0 1 1 61.5 32 A13.5 13.5 0 1 1 34.5 32 Z '
    'M19 77.5 V68 C19 64 21 62 25 60 C40 53 56 53 71 60 C75 62 77.5 64 77.5 68 V77.5 Z',
  ),
  Icons.phone_outlined: const _Glyph(
    'M27 17.5 H36 C39 17.5 40.5 19 41 22 L43 32 C43.5 35 42 37 39 40 C43 48 48 54 56 58.5 '
    'C59 55 61 52.5 64 53 L74 55 C77 55.5 78.5 57 78.5 60 V69 C78.5 73 76 75.5 72 75 '
    'C44 71 25 52 21 24 C20.5 20 23 17.5 27 17.5 Z',
  ),
  Icons.refresh: const _Glyph(
    'M75 58 A30.5 30.5 0 1 1 74 37 M62 37 L76 41 L80 26',
  ),
  Icons.search: const _Glyph(
    'M20 44.5 A24 24 0 1 1 68 44.5 A24 24 0 1 1 20 44.5 Z M62 63 L75.5 76',
  ),
  Icons.delete_outline: const _Glyph(
    'M17 27.5 H79 M37.5 27.5 V20 A4 4 0 0 1 41.5 16 H54.5 A4 4 0 0 1 58.5 20 V27.5 '
    'M24.5 28 V77 A4 4 0 0 0 28.5 81 H67.5 A4 4 0 0 0 71.5 77 V28 M41 46 V65 M55.5 46 V65',
  ),
  Icons.photo_outlined: const _Glyph(
    'M24 19 H71.5 A5.5 5.5 0 0 1 77 24.5 V72 A5.5 5.5 0 0 1 71.5 77.5 H24 '
    'A5.5 5.5 0 0 1 18.5 72 V24.5 A5.5 5.5 0 0 1 24 19 Z '
    'M31.5 38 A5.5 5.5 0 1 1 42.5 38 A5.5 5.5 0 1 1 31.5 38 Z M28 77 L61 45 L77 60',
  ),
  Icons.storefront_outlined: const _Glyph(
    'M24 44 H17 L48 15 L79 44 H72 V79 H58 V60 H38 V79 H24 Z',
  ),
};

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 96);
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // 半透明的颜色：线条交叠处不能变深，镂空也要靠图层。
    final layered = color.a < 1 || glyph.cut.isNotEmpty;
    if (layered) {
      canvas.saveLayer(
        const Rect.fromLTWH(0, 0, 96, 96),
        Paint()..color = Color.fromRGBO(0, 0, 0, color.a),
      );
      fill.color = line.color = color.withValues(alpha: 1);
    }
    if (glyph.fill.isNotEmpty) canvas.drawPath(_path(glyph.fill), fill);
    if (glyph.line.isNotEmpty) canvas.drawPath(_path(glyph.line), line);
    if (glyph.cut.isNotEmpty) {
      canvas.drawPath(_path(glyph.cut), line..blendMode = BlendMode.clear);
    }
    if (layered) canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

final _paths = <String, Path>{};
final _token = RegExp(r'[A-Z]|-?[\d.]+');

/// 只认上面用到的绝对坐标命令：M L H V C A Z。
Path _path(String data) => _paths.putIfAbsent(data, () {
  final path = Path();
  final tokens = [for (final m in _token.allMatches(data)) m[0]!];
  var i = 0, x = 0.0, y = 0.0;
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    switch (tokens[i++]) {
      case 'M':
        path.moveTo(x = next(), y = next());
      case 'L':
        path.lineTo(x = next(), y = next());
      case 'H':
        path.lineTo(x = next(), y);
      case 'V':
        path.lineTo(x, y = next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), x = next(), y = next());
      case 'A':
        final radius = Radius.elliptical(next(), next());
        final rotation = next() * pi / 180;
        final large = next() == 1, clockwise = next() == 1;
        path.arcToPoint(
          Offset(x = next(), y = next()),
          radius: radius,
          rotation: rotation,
          largeArc: large,
          clockwise: clockwise,
        );
      case 'Z':
        path.close();
    }
  }
  return path;
});
