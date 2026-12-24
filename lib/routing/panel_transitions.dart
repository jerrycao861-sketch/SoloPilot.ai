import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/features/conversation/views/cards/card_style.dart';

/// 会话里某张卡现在在屏幕上的位置；不在屏幕附近（没有摆出来）时为空。
typedef CardRect = Rect? Function(String surfaceId);

/// 从会话打开二级页面的方式（AssistantFunctionReveal.vue），放在路由的 extra 里，其余页面直接切换。
/// 只放能写进浏览器历史的值：刷新、浏览器返回后仍是同一种转场。
abstract final class PanelFrom {
  /// 底部快捷入口：从屏幕左边滑进来。
  static const menu = {'from': 'menu'};

  /// 卡片上的入口：从这张卡放大。
  static Map<String, String> card(String surfaceId) => {'card': surfaceId};
}

Page<void> panelPage(GoRouterState state, CardRect cardRect, Widget child) =>
    switch (state.extra) {
      {'card': final String id} => CustomTransitionPage(
        key: state.pageKey,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        transitionsBuilder: (context, animation, _, child) =>
            MediaQuery.disableAnimationsOf(context)
            ? child
            : _CardGrow(
                animation: animation,
                rect: () => cardRect(id),
                child: child,
              ),
        child: child,
      ),
      {'from': 'menu'} => CustomTransitionPage(
        key: state.pageKey,
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 360),
        transitionsBuilder: slidePageFromLeft,
        child: child,
      ),
      _ => NoTransitionPage(key: state.pageKey, child: child),
    };

/// 页面从屏幕左边滑入，返回时从同一侧退出。
Widget slidePageFromLeft(
  BuildContext context,
  Animation<double> animation,
  Animation<double> _,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  return SlideTransition(
    position: Tween(begin: const Offset(-1, 0), end: Offset.zero).animate(
      CurvedAnimation(
        parent: animation,
        curve: const Cubic(.2, .72, .25, 1),
        reverseCurve: const Cubic(.4, 0, .8, .2).flipped,
      ),
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Color(0x1f181430),
            offset: Offset(4, 0),
            blurRadius: 24,
          ),
        ],
      ),
      child: child,
    ),
  );
}

/// 卡片放大：从卡片的位置放大成整页，背后的会话压暗；返回时缩回卡片当时的位置，
/// 卡片已经滚出屏幕就从屏幕中间淡出收回。
class _CardGrow extends StatefulWidget {
  const _CardGrow({
    required this.animation,
    required this.rect,
    required this.child,
  });
  final Animation<double> animation;
  final Rect? Function() rect;
  final Widget child;

  @override
  State<_CardGrow> createState() => _CardGrowState();
}

class _CardGrowState extends State<_CardGrow> {
  late Rect? _rect = widget.rect();
  late bool _closing = widget.animation.status == AnimationStatus.reverse;

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_status);
  }

  @override
  void didUpdateWidget(_CardGrow old) {
    super.didUpdateWidget(old);
    if (old.animation == widget.animation) return;
    old.animation.removeStatusListener(_status);
    widget.animation.addStatusListener(_status);
  }

  void _status(AnimationStatus status) {
    _closing = status == AnimationStatus.reverse;
    if (!_closing) return;
    // 会话重新排好版之后再量：期间它可能多了内容、滚动过。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _rect = widget.rect());
    });
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_status);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.animation,
    child: widget.child,
    builder: (context, child) {
      final screen = MediaQuery.sizeOf(context);
      final v = widget.animation.value;
      final t = _closing ? 1 - v : v;
      final card = switch (_rect) {
        final rect? when rect.bottom > 60 && rect.top < screen.height - 20 =>
          rect,
        _ => null,
      };
      final grown = _closing
          ? 1 - const Cubic(.3, 0, .8, .15).transform(t)
          : const Cubic(.2, 0, 0, 1).transform(t);
      // 打开：底色前 35% 盖住原卡，内容从 30% 起淡入并上移 8px。返回：内容先淡出，底色后半程淡出。
      final shown = _closing
          ? 1 - (t / .55).clamp(0.0, 1.0)
          : Curves.easeOut.transform(((t - .3) / .7).clamp(0.0, 1.0));
      final backdrop = _closing
          ? 1 - ((t - .45) / .55).clamp(0.0, 1.0)
          : (t / .35).clamp(0.0, 1.0);
      return Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Color.fromRGBO(24, 20, 48, .22 * v)),
          Opacity(
            opacity: card == null ? grown : 1,
            child: ClipRRect(
              clipper: _Window(
                RRect.lerp(
                  RRect.fromRectAndRadius(
                    card ??
                        Rect.fromLTWH(
                          screen.width * .12,
                          screen.height * .3,
                          screen.width * .76,
                          screen.height * .4,
                        ),
                    const Radius.circular(16),
                  ),
                  RRect.fromRectAndRadius(Offset.zero & screen, Radius.zero),
                  grown,
                )!,
              ),
              child: ColoredBox(
                color: Pa.page.withValues(alpha: backdrop),
                child: Opacity(
                  opacity: shown,
                  child: Transform.translate(
                    offset: Offset(0, _closing ? 0 : 8 * (1 - shown)),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _Window extends CustomClipper<RRect> {
  const _Window(this.window);
  final RRect window;

  @override
  RRect getClip(Size size) => window;

  @override
  bool shouldReclip(_Window old) => old.window != window;
}
