import 'package:material_ui/material_ui.dart';

import '../../core/rpx.dart';

/// P0 visual tokens: a warm gallery white, hairline warm borders and the three
/// semantic accents used by the new cards.
abstract final class SoloColor {
  static const canvas = Color(0xffffffff);
  static const tabCanvas = Color(0xfff7f6f3);
  static const ink = Color(0xff181a1f);
  static const secondary = Color(0xff5e626b);
  static const muted = Color(0xff94918a);
  static const hairline = Color(0xffefece6);
  static const soft = Color(0xfffaf8f4);
  static const userBubble = Color(0xfff4f2ee);
  static const teal = Color(0xff2d9b95);
  static const tealSoft = Color(0xffeaf6f4);
  static const coral = Color(0xffd45743);
  static const coralSoft = Color(0xfffbefec);
  static const red = Color(0xffcf3e32);
  static const redSoft = Color(0xfffdf0ee);
  static const goldSoft = Color(0xfffef6e8);
  static const goldInk = Color(0xffb06a10);
  static const green = Color(0xff3b7d55);
  static const greenSoft = Color(0xffedf7f0);
}

TextStyle tabular({
  double size = 26,
  FontWeight weight = FontWeight.w600,
  Color color = SoloColor.ink,
  double? height,
}) => TextStyle(
  fontSize: rpx(size),
  fontWeight: weight,
  color: color,
  height: height,
  fontFeatures: const [FontFeature.tabularFigures()],
);

String yuan(num value, {bool cents = true}) {
  final fixed = cents ? value.toStringAsFixed(2) : value.round().toString();
  final parts = fixed.split('.');
  final whole = parts[0];
  final out = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
    out.write(whole[i]);
  }
  return '¥$out${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String hourText(double h) =>
    h == h.roundToDouble() ? '${h.toInt()}' : h.toStringAsFixed(1);

BoxDecoration soloCard({Color color = Colors.white, double radius = 22}) =>
    BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(rpx(radius)),
      border: Border.all(color: SoloColor.hairline, width: 1),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0a201c16),
          offset: Offset(0, 5),
          blurRadius: 22,
        ),
      ],
    );

/// Warm floating hero card used by the persistent tool tabs. It keeps the
/// gallery-white chat alone; only 日程 / 任务 / 钱包 / 我的 use this elevation.
BoxDecoration soloHeroCard() => BoxDecoration(
  gradient: const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFDFA), Color(0xFFFFFFFF)],
    stops: [0.0, 0.36],
  ),
  borderRadius: BorderRadius.circular(22),
  border: Border.all(
    color: const Color.fromRGBO(24, 26, 31, 0.045),
    width: 0.5,
  ),
  boxShadow: const [
    BoxShadow(
      color: Color.fromRGBO(32, 28, 22, 0.065),
      blurRadius: 26,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color.fromRGBO(32, 28, 22, 0.03),
      blurRadius: 4,
      offset: Offset(0, 1.5),
    ),
  ],
);

/// One white rounded container for an iOS inset-grouped list.
BoxDecoration soloInsetGroupCard() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: const Color.fromRGBO(24, 26, 31, 0.04), width: 0.5),
  boxShadow: const [
    BoxShadow(
      color: Color.fromRGBO(32, 28, 22, 0.045),
      blurRadius: 14,
      offset: Offset(0, 3),
    ),
    BoxShadow(
      color: Color.fromRGBO(32, 28, 22, 0.02),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ],
);

/// Hairline between rows inside [soloInsetGroupCard].
Divider soloInsetDivider({double indent = 62, double endIndent = 16}) =>
    Divider(
      height: 1,
      thickness: 0.5,
      indent: indent,
      endIndent: endIndent,
      color: const Color(0xFFF4F1EC),
    );

class SoloPill extends StatelessWidget {
  const SoloPill(this.label, {super.key, this.fg, this.bg});
  final String label;
  final Color? fg;
  final Color? bg;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: rpx(14), vertical: rpx(7)),
    decoration: BoxDecoration(
      color: bg ?? SoloColor.soft,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: rpx(19),
        fontWeight: FontWeight.w600,
        color: fg ?? SoloColor.secondary,
        height: 1.15,
      ),
    ),
  );
}

/// A standard top bar for tabs and pushed detail pages.
class SoloTopBar extends StatelessWidget {
  const SoloTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
    this.safeTop = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  final bool safeTop;

  @override
  Widget build(BuildContext context) {
    final top = safeTop ? MediaQuery.paddingOf(context).top : 0.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        onBack == null ? rpx(38) : rpx(12),
        top + rpx(20),
        rpx(38),
        rpx(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onBack != null)
            IconButton(
              onPressed: onBack,
              tooltip: '返回',
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              iconSize: rpx(28),
              color: SoloColor.ink,
              padding: EdgeInsets.all(rpx(16)),
              constraints: const BoxConstraints(),
              style: IconButton.styleFrom(
                minimumSize: Size(rpx(44), rpx(44)),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: rpx(onBack == null ? 50 : 38),
                    fontWeight: FontWeight.w800,
                    color: SoloColor.ink,
                    height: 1.2,
                    letterSpacing: rpx(-0.5),
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: EdgeInsets.only(top: rpx(6)),
                    child: Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: rpx(22),
                        color: SoloColor.muted,
                        height: 1.45,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Small, quiet section heading used by the tabs.
class SoloSectionTitle extends StatelessWidget {
  const SoloSectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: rpx(16)),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: rpx(25),
              fontWeight: FontWeight.w700,
              color: SoloColor.ink,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A warm minimal placeholder for a task with no relevant cover image. We
/// deliberately removed all old restaurant/host covers; task detail is text
/// and ledger only.
class SoloTaskMark extends StatelessWidget {
  const SoloTaskMark({super.key, required this.label, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: rpx(76),
    height: rpx(76),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: (color ?? SoloColor.ink).withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(rpx(18)),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: rpx(24),
        fontWeight: FontWeight.w800,
        color: color ?? SoloColor.ink,
      ),
    ),
  );
}

enum SoloButtonKind { primary, outline, quiet, danger }

class SoloButton extends StatelessWidget {
  const SoloButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = SoloButtonKind.primary,
    this.icon,
    this.expand = true,
    this.height = 48,
    this.fontSize = 25,
  });

  final String label;
  final VoidCallback? onPressed;
  final SoloButtonKind kind;
  final IconData? icon;
  final bool expand;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final bg = switch (kind) {
      SoloButtonKind.primary => SoloColor.ink,
      SoloButtonKind.outline => Colors.white,
      SoloButtonKind.danger => SoloColor.red,
      SoloButtonKind.quiet => SoloColor.soft,
    };
    final fg = switch (kind) {
      SoloButtonKind.primary => Colors.white,
      SoloButtonKind.outline => SoloColor.ink,
      SoloButtonKind.danger => Colors.white,
      SoloButtonKind.quiet => SoloColor.secondary,
    };
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: rpx(24), color: enabled ? fg : SoloColor.muted),
          SizedBox(width: rpx(8)),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: rpx(fontSize),
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: enabled ? fg : SoloColor.muted,
            ),
          ),
        ),
      ],
    );
    final child = AnimatedOpacity(
      opacity: enabled ? 1 : .5,
      duration: const Duration(milliseconds: 120),
      child: Container(
        height: rpx(height),
        padding: EdgeInsets.symmetric(horizontal: rpx(18)),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(rpx(16)),
          border: kind == SoloButtonKind.outline
              ? Border.all(color: SoloColor.hairline, width: 1)
              : null,
        ),
        child: content,
      ),
    );
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(rpx(16)),
        child: child,
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
