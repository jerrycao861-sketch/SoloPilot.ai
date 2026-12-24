import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import '../../../../core/pa_icon.dart';

/// 原设计稿's default theme.
abstract final class Pa {
  static const primary = Color(0xff6043d6);
  static const primary1 = Color(0xfff2eeff);
  static const primary2 = Color(0xffe9e2ff);
  static const primary3 = Color(0xffd9ceff);
  static const primary4 = Color(0xffb7a4ff);
  static const primary8 = Color(0xff422987);
  static const page = Color(0xfff5f5f5);
  static const card = Color(0xffffffff);
  static const surface = Color(0xfff8f8f8);
  static const divider = Color(0xffeeeeee);
  static const border = Color(0xffd9d9d9);
  static const error = Color(0xffff4d4f);
  static const ink = Color(0xff222222);
  static const gold = Color(0xffe6c068);
  static const ivory = Color(0xfffcefe8);
  static const text = Color(0xff1a1a1a);
  static const secondary = Color(0xff595959);
  static const muted = Color(0xff8c8c8c);
  static const disabled = Color(0xffbfbfbf);
}

/// White card with the demo's 20px corners; sections bring their own 16px side padding so
/// dividers can run edge to edge.
class PaCard extends StatelessWidget {
  const PaCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(vertical: rpx(38)),
    decoration: BoxDecoration(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(38)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class CardSection extends StatelessWidget {
  const CardSection({super.key, required this.child, this.top = 0});
  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(rpx(30), top, rpx(30), 0),
    child: child,
  );
}

/// red：实名、签约两页的主按钮。
enum PaButtonKind { primary, soft, outline, danger, ink, red }

/// 圆角按钮（AppButton.vue）；没有 [onPressed] 时是浅灰底灰字。
class PaButton extends StatelessWidget {
  const PaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = PaButtonKind.primary,
    this.height,
    this.minWidth = 0,
    this.icon,
  }) : _size = null;

  /// large：96rpx 高、32rpx 字。
  const PaButton.large({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = PaButtonKind.primary,
    this.minWidth = 0,
    this.icon,
  }) : height = null,
       _size = (96, 48, 32);

  /// 履约步骤卡里的动作：64rpx 高、26rpx 字。
  const PaButton.compact({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = PaButtonKind.primary,
    this.minWidth = 0,
    this.icon,
  }) : height = null,
       _size = (64, 32, 26);

  /// small：56rpx 高、24rpx 字。
  const PaButton.small({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = PaButtonKind.primary,
    this.minWidth = 0,
    this.icon,
  }) : height = null,
       _size = (56, 24, 24);

  final String label;
  final VoidCallback? onPressed;
  final PaButtonKind kind;

  /// 不给就按尺寸来（默认 medium：72rpx 高、28rpx 字）。
  final double? height;
  final double minWidth;
  final IconData? icon;

  /// 高、左右内边距、字号（rpx）。
  final (int, int, int)? _size;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final (tall, side, font) =
        _size ??
        (height != null && height! >= 40 ? (88, 40, 30) : (72, 40, 28));
    final (background, foreground) = !enabled
        ? (Pa.surface, Pa.disabled)
        : switch (kind) {
            PaButtonKind.primary => (Pa.primary, Colors.white),
            PaButtonKind.soft => (Pa.primary1, Pa.primary),
            PaButtonKind.outline => (Pa.card, Pa.text),
            PaButtonKind.red => (const Color(0xffe8402e), Colors.white),
            PaButtonKind.danger => (const Color(0xfffff2f0), Pa.error),
            PaButtonKind.ink => (Pa.ink, Colors.white),
          };
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: label,
      button: true,
      enabled: enabled,
      onTap: onPressed,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: minWidth,
          minHeight: height ?? rpx(tall),
        ),
        child: Material(
          color: background,
          shape: StadiumBorder(
            side: enabled && kind == PaButtonKind.outline
                ? BorderSide(color: Pa.border, width: rpx(1))
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: rpx(side)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: rpx(8),
                children: [
                  if (icon case final icon?)
                    PaIcon(icon, size: rpx(30), color: foreground),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: rpx(font),
                        height: 1.4,
                        fontWeight: font <= 24
                            ? FontWeight.w500
                            : FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 卡片底部一行的左侧：「上面时间都不太行？ ✎ 修改一下 ›」。窄屏整体缩一点，不折行。
class OneLine extends StatelessWidget {
  const OneLine({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(spacing: rpx(14), children: children),
  );
}

List<String> strings(Object? value) => value is List
    ? [
        for (final item in value)
          if (item is String) item,
      ]
    : const [];

/// Heading shared by the delegation drawers.
class DelegationSheetHeader extends StatelessWidget {
  const DelegationSheetHeader({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Center(
        child: Container(
          width: rpx(72),
          height: rpx(8),
          decoration: BoxDecoration(
            color: Pa.divider,
            borderRadius: BorderRadius.circular(rpx(4)),
          ),
        ),
      ),
      SizedBox(height: rpx(16)),
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: rpx(36),
                height: 52 / 36,
                fontWeight: FontWeight.w600,
                color: Pa.text,
              ),
            ),
          ),
          IconButton(
            tooltip: '关闭',
            onPressed: () => Navigator.pop(context),
            style: IconButton.styleFrom(
              fixedSize: Size.square(rpx(56)),
              minimumSize: Size.square(rpx(56)),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: Pa.surface,
              foregroundColor: Pa.secondary,
            ),
            icon: PaIcon(Icons.close, size: rpx(26)),
          ),
        ],
      ),
      if (subtitle case final subtitle?)
        Padding(
          padding: EdgeInsets.only(top: rpx(8)),
          child: Text(
            subtitle,
            style: TextStyle(fontSize: rpx(24), height: 1.6, color: Pa.muted),
          ),
        ),
    ],
  );
}

/// 圆圈里一个 ¥（uview 的 rmb-circle）。
class YuanIcon extends StatelessWidget {
  const YuanIcon({super.key, required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      PaIcon(Icons.account_balance_wallet_outlined, size: size, color: color);
}

/// Title row with a divider under it.
class CardHead extends StatelessWidget {
  const CardHead({
    super.key,
    required this.title,
    this.trailing,
    this.subtitle,
    this.size,
  });
  final String title;
  final String? trailing, subtitle;
  final double? size;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(rpx(30), 0, rpx(30), rpx(22)),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Pa.divider)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: size ?? rpx(30),
                  fontWeight: FontWeight.w600,
                  color: Pa.text,
                ),
              ),
            ),
            if (trailing case final trailing?)
              Text(
                trailing,
                style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
              ),
          ],
        ),
        if (subtitle case final subtitle?)
          Padding(
            padding: EdgeInsets.only(top: rpx(4)),
            child: Text(
              subtitle,
              style: TextStyle(
                fontSize: rpx(22),
                height: 1.7,
                color: Pa.secondary,
              ),
            ),
          ),
      ],
    ),
  );
}

/// 「✎ 自己说一个 ›」: an entry that opens something, set apart from the card's options.
class WriteLink extends StatelessWidget {
  const WriteLink({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    excludeSemantics: true,
    label: label,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: rpx(7)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '✎',
              style: TextStyle(fontSize: rpx(22), color: Pa.primary),
            ),
            SizedBox(width: rpx(7)),
            Text(
              label,
              style: TextStyle(
                fontSize: rpx(24),
                fontWeight: FontWeight.w500,
                color: Pa.primary,
              ),
            ),
            SizedBox(width: rpx(7)),
            Text(
              '›',
              style: TextStyle(fontSize: rpx(28), height: 1, color: Pa.primary),
            ),
          ],
        ),
      ),
    ),
  );
}

class DashedLine extends StatelessWidget {
  const DashedLine({super.key, this.color = Pa.border});
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 1),
    painter: _Dashes(color),
  );
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += rpx(11)) {
      canvas.drawLine(
        Offset(x, .5),
        Offset((x + rpx(6)).clamp(0, size.width), .5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Dashes oldDelegate) => oldDelegate.color != color;
}
