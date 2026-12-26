import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/biz_repository.dart';
import '../../data/services/gateway.dart';
import '../../routing/zhuanle_routes.dart' show homePath;
import '../features/conversation/views/cards/card_style.dart';
import 'glass.dart';
import 'rpx.dart';
import 'pa_icon.dart';
import 'solo_pilot_mascot.dart';

/// 各页面共用的外壳和小组件，样式取自 原设计稿 的 Cell、StatusTag、Segment、Sheet 等组件。

const paDanger = Pa.error;
const paSuccess = Color(0xff52c41a);
const paWarning = Color(0xffd48806);

String money(num value) {
  final text = moneyFixed(value);
  return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
}

/// 总带两位小数，千位分隔：¥3,800.00。
String moneyFixed(num value) {
  final [whole, cents] = value.abs().toStringAsFixed(2).split('.');
  final grouped = whole.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ',',
  );
  return '${value < 0 ? '-' : ''}¥$grouped.$cents';
}

/// 返回上一页；直接用地址打开的页面没有上一页，回首页。
void goBack(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(homePath);

class PaPage extends StatelessWidget {
  const PaPage({
    super.key,
    required this.title,
    required this.body,
    this.footer,
    this.actions = const [],
    this.onBack,
    this.showBack = true,
  });
  final String title;
  final Widget body;

  /// 固定在底部的操作区。
  final Widget? footer;
  final List<Widget> actions;
  final VoidCallback? onBack;

  /// false 时不显示返回箭头（嵌入底部 Tab 的一级页面）。
  final bool showBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Pa.page,
    appBar: AppBar(
      title: Text(
        title,
        style: TextStyle(
          fontSize: rpx(26),
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: Pa.text,
        ),
      ),
      toolbarHeight: rpx(88),
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      flexibleSpace: const Glass.header(child: SizedBox.expand()),
      centerTitle: true,
      automaticallyImplyLeading: showBack,
      leading: showBack
          ? IconButton(
              tooltip: '返回',
              onPressed: onBack ?? () => goBack(context),
              icon: PaIcon(
                Icons.arrow_back_ios_new,
                size: rpx(38),
                color: Pa.text,
              ),
            )
          : null,
      actions: actions,
    ),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(child: body),
          if (footer case final footer?)
            Container(
              width: double.infinity,
              color: Pa.card,
              padding: EdgeInsets.fromLTRB(rpx(30), rpx(18), rpx(30), rpx(22)),
              child: footer,
            ),
        ],
      ),
    ),
  );
}

/// 页面内容的标准滚动区。
class PaList extends StatelessWidget {
  const PaList({super.key, required this.children, this.gap, this.side = 32});
  final List<Widget> children;
  final double? gap;

  /// 左右边距（rpx）。
  final num side;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(rpx(side), rpx(16), rpx(side), rpx(56)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap ?? rpx(24),
      children: children,
    ),
  );
}

/// 读 [load] 的结果；业务数据变了就重新读，期间先留着旧内容。
class BizLoader<T> extends StatefulWidget {
  const BizLoader({
    super.key,
    required this.biz,
    required this.load,
    required this.build,
  });
  final BizRepository biz;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T value) build;

  @override
  State<BizLoader<T>> createState() => _BizLoaderState<T>();
}

class _BizLoaderState<T> extends State<BizLoader<T>> {
  late T _value;
  var _loaded = false;
  Object? _error;
  var _turn = 0;

  @override
  void initState() {
    super.initState();
    widget.biz.addListener(_reload);
    _reload();
  }

  Future<void> _reload() async {
    final turn = ++_turn;
    try {
      final value = await widget.load();
      if (!mounted || turn != _turn) return;
      setState(() {
        _value = value;
        _loaded = true;
        _error = null;
      });
    } catch (error) {
      if (!mounted || turn != _turn) return;
      setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    widget.biz.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loaded) return widget.build(context, _value);
    if (_error case final error?) {
      return PaEmpty(
        title: failureText(error),
        action: '重试',
        onAction: () {
          setState(() => _error = null);
          _reload();
        },
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

String failureText(Object error) =>
    error is GatewayFailure && error.message.isNotEmpty
    ? error.message
    : '暂时读不到，请稍后再试。';

class PaEmpty extends StatelessWidget {
  const PaEmpty({
    super.key,
    required this.title,
    this.desc = '',
    this.action,
    this.onAction,
    this.icon,
  });
  final String title, desc;
  final String? action;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.symmetric(horizontal: rpx(44), vertical: rpx(90)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: rpx(14),
      children: [
        if (icon == null)
          Padding(
            padding: EdgeInsets.only(bottom: rpx(10)),
            child: SoloPilotMascot(
              variant: MascotVariant.mascot,
              size: rpx(172),
              interactive: true,
            ),
          )
        else
          Container(
            width: rpx(128),
            height: rpx(128),
            margin: EdgeInsets.only(bottom: rpx(16)),
            decoration: const BoxDecoration(
              color: Pa.card,
              shape: BoxShape.circle,
            ),
            child: PaIcon(icon!, size: rpx(56), color: Pa.disabled),
          ),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: rpx(32),
            height: 1.5,
            fontWeight: FontWeight.w600,
            color: Pa.text,
          ),
        ),
        if (desc.isNotEmpty)
          Text(
            desc,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: rpx(24), height: 1.6, color: Pa.muted),
          ),
        if (action case final action?)
          Padding(
            padding: EdgeInsets.only(top: rpx(14)),
            child: PaButton(
              label: action,
              kind: PaButtonKind.soft,
              onPressed: onAction,
            ),
          ),
      ],
    ),
  );
}

/// 白底圆角卡片。
class PaBox extends StatelessWidget {
  const PaBox({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.label,
  });
  final Widget child;
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: onTap != null ? true : null,
    label: label,
    child: Material(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(24)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding ?? EdgeInsets.all(rpx(32)),
          child: child,
        ),
      ),
    ),
  );
}

class PaTitle extends StatelessWidget {
  const PaTitle(this.text, {super.key, this.trailing, this.size});
  final String text;
  final Widget? trailing;
  final double? size;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontSize: size ?? rpx(30),
            fontWeight: FontWeight.w600,
            color: Pa.text,
          ),
        ),
      ),
      ?trailing,
    ],
  );
}

/// 小字说明。
class PaNote extends StatelessWidget {
  const PaNote(this.text, {super.key, this.color = Pa.muted, this.size});
  final String text;
  final Color color;
  final double? size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(fontSize: size ?? rpx(22), height: 1.55, color: color),
  );
}

/// 一组竖排的入口 / 信息行（Cell.vue），行间有分隔线。
class PaCells extends StatelessWidget {
  const PaCells({super.key, required this.children, this.title});
  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) => PaBox(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final title?)
          Padding(
            padding: EdgeInsets.fromLTRB(rpx(30), rpx(22), rpx(30), rpx(8)),
            child: PaTitle(title, size: rpx(28)),
          ),
        for (final (i, child) in children.indexed) ...[
          if (i > 0)
            Divider(height: rpx(1), thickness: rpx(1), color: Pa.divider),
          child,
        ],
      ],
    ),
  );
}

class PaCell extends StatelessWidget {
  const PaCell({
    super.key,
    required this.title,
    this.value = '',
    this.desc = '',
    this.icon,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.tone = 'primary',
    this.iconWidget,
  });

  /// 图标配色：primary / ink / gold。
  final String tone;

  /// 代替 [icon] 的图形，按所给颜色画。
  final Widget Function(Color color)? iconWidget;
  final String title, value, desc;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final (color, background) = switch (tone) {
      'ink' => (Pa.text, Pa.surface),
      'gold' => (Pa.gold, Pa.ivory),
      _ => (Pa.primary, Pa.primary1),
    };
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: rpx(112)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: rpx(32), vertical: 8),
          child: Row(
            spacing: rpx(24),
            children: [
              if (icon != null || iconWidget != null)
                Container(
                  width: rpx(64),
                  height: rpx(64),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(rpx(20)),
                  ),
                  child:
                      iconWidget?.call(color) ??
                      PaIcon(icon, size: rpx(34), color: color),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: rpx(28),
                        height: 44 / 28,
                        color: danger ? paDanger : Pa.text,
                      ),
                    ),
                    if (desc.isNotEmpty)
                      Text(
                        desc,
                        style: TextStyle(
                          fontSize: rpx(22),
                          height: 36 / 22,
                          color: Pa.muted,
                        ),
                      ),
                  ],
                ),
              ),
              if (value.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: rpx(24), color: Pa.muted),
                  ),
                ),
              ?trailing,
              if (onTap != null && trailing == null)
                PaIcon(
                  Icons.arrow_forward_ios,
                  size: rpx(26),
                  color: Pa.disabled,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 状态标签（StatusTag.vue）：主题 primary / success / warning / danger / neutral。
class StatusTag extends StatelessWidget {
  const StatusTag(this.text, {super.key, this.tone = 'neutral'});
  final String text;
  final String? tone;

  @override
  Widget build(BuildContext context) {
    final (color, background) = switch (tone) {
      'primary' => (Pa.primary, Pa.primary1),
      'success' => (paSuccess, const Color(0xfff6ffed)),
      'warning' => (paWarning, const Color(0xfffffbe6)),
      'danger' => (paDanger, const Color(0xfffff2f0)),
      _ => (Pa.muted, Pa.surface),
    };
    return Container(
      height: rpx(40),
      padding: EdgeInsets.symmetric(horizontal: rpx(16)),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(rpx(20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: rpx(8),
        children: [
          Container(
            width: rpx(10),
            height: rpx(10),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          Text(
            text,
            style: TextStyle(
              fontSize: rpx(22),
              height: 1.3,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// 分段切换（Segment.vue）。
class PaSegment<T> extends StatelessWidget {
  const PaSegment({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.onCard = false,
  });

  /// 放在白卡片里时底色用浅灰，直接放在页面上用白色。
  final bool onCard;
  final Map<T, String> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: rpx(80),
    padding: EdgeInsets.all(rpx(8)),
    decoration: BoxDecoration(
      color: onCard ? Pa.surface : Pa.card,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      children: [
        for (final MapEntry(:key, value: label) in items.entries)
          Expanded(
            child: Semantics(
              button: true,
              selected: key == value,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: key == value
                        ? Pa.primary
                        : Pa.primary.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: rpx(24),
                      fontWeight: key == value
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: key == value ? Colors.white : Pa.secondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// 可多选的小标签。
class PaChip extends StatelessWidget {
  const PaChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.wide = false,
  });
  final String label;
  final bool selected;

  /// 排成等宽一行时用。
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: wide ? 2 : 14,
          vertical: rpx(14),
        ),
        decoration: BoxDecoration(
          color: selected ? Pa.primary1 : Pa.surface,
          border: Border.all(color: selected ? Pa.primary4 : Pa.surface),
          borderRadius: BorderRadius.circular(rpx(34)),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: rpx(24),
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? Pa.primary : Pa.secondary,
          ),
        ),
      ),
    ),
  );
}

class PaField extends StatelessWidget {
  const PaField({
    super.key,
    this.label = '',
    required this.controller,
    this.hint = '',
    this.keyboard,
    this.maxLength,
    this.lines = 1,
    this.suffix,
    this.onChanged,
  });
  final String label, hint;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final int? maxLength;
  final int lines;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: rpx(12),
    children: [
      if (label.isNotEmpty)
        Text(
          label,
          style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
        ),
      Semantics(
        label: label.isEmpty ? hint : label,
        child: TextField(
          controller: controller,
          keyboardType: keyboard,
          maxLength: maxLength,
          minLines: lines,
          maxLines: lines,
          onChanged: onChanged,
          style: TextStyle(fontSize: rpx(28), color: Pa.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: rpx(26), color: Pa.disabled),
            counterText: lines > 1 ? null : '',
            filled: true,
            fillColor: Pa.surface,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: rpx(22),
              vertical: rpx(22),
            ),
            suffixIcon: suffix,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(rpx(22)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
    ],
  );
}

/// 底部抽屉：圆角、拖动条、标题和关闭。
Future<T?> showPaSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Pa.card,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(32))),
  ),
  builder: (context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .86,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(rpx(40), 10, rpx(40), 8),
              child: DelegationSheetHeader(title: title, subtitle: subtitle),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(rpx(40), 8, rpx(40), 20),
                child: builder(context),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

OverlayEntry? _toast;

/// 屏幕中间的深色提示（uni.showToast），过一会儿自己消失。
void toast(BuildContext context, String text) {
  final overlay = Overlay.of(context, rootOverlay: true);
  if (_toast?.mounted ?? false) _toast!.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      text,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _toast = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast(this.text, {required this.onDone});
  final String text;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> {
  late final _timer = Timer(
    const Duration(milliseconds: 1800),
    () => widget.onDone(),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Center(
      child: Semantics(
        liveRegion: true,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * .7,
          ),
          padding: EdgeInsets.symmetric(horizontal: rpx(28), vertical: rpx(18)),
          decoration: BoxDecoration(
            color: const Color(0xb3111111),
            borderRadius: BorderRadius.circular(rpx(10)),
          ),
          child: Text(
            widget.text,
            textAlign: TextAlign.center,
            // 浮层在页面外面，不会自动带上应用字体。
            style: TextStyle(
              fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
              fontSize: rpx(24),
              height: 1.5,
              fontWeight: FontWeight.w400,
              decoration: TextDecoration.none,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

/// 确认框（AppConfirm.vue）；[cancel] 给 null 就是只有一个按钮的说明框（uni.showModal）。
/// [danger] 用于删掉就找不回来的操作。
Future<bool> ask(
  BuildContext context, {
  required String title,
  String content = '',
  String confirm = '确定',
  String? cancel = '取消',
  bool danger = false,
}) async =>
    await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: cancel != null,
      barrierLabel: '关闭',
      barrierColor: const Color(0x7a101010),
      transitionDuration: const Duration(milliseconds: 240),
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: .92, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          ),
          child: child,
        ),
      ),
      pageBuilder: (context, _, _) => Center(
        child: Material(
          color: Pa.card,
          borderRadius: BorderRadius.circular(rpx(cancel == null ? 24 : 40)),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: rpx(600),
            child: cancel == null
                ? _Notice(title: title, content: content, confirm: confirm)
                : _Confirm(
                    title: title,
                    content: content,
                    confirm: confirm,
                    cancel: cancel,
                    danger: danger,
                  ),
          ),
        ),
      ),
    ) ??
    false;

Widget _dialogText(String text, {required double height}) => Flexible(
  child: SingleChildScrollView(
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: height, height: 1.6, color: Pa.secondary),
    ),
  ),
);

class _Confirm extends StatelessWidget {
  const _Confirm({
    required this.title,
    required this.content,
    required this.confirm,
    required this.cancel,
    required this.danger,
  });
  final String title, content, confirm, cancel;
  final bool danger;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(rpx(40), rpx(48), rpx(40), rpx(40)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: rpx(104),
          height: rpx(104),
          decoration: BoxDecoration(
            color: danger ? const Color(0xfffff2f0) : Pa.primary1,
            shape: BoxShape.circle,
          ),
          child: PaIcon(
            danger ? Icons.delete_outline : Icons.help_outline,
            size: rpx(48),
            color: danger ? paDanger : Pa.primary,
          ),
        ),
        SizedBox(height: rpx(32)),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: rpx(36),
            height: 52 / 36,
            fontWeight: FontWeight.w700,
            color: Pa.text,
          ),
        ),
        if (content.isNotEmpty) ...[
          SizedBox(height: rpx(16)),
          _dialogText(content, height: rpx(24)),
        ],
        SizedBox(height: rpx(40)),
        Row(
          spacing: rpx(24),
          children: [
            for (final (label, value) in [(cancel, false), (confirm, true)])
              Expanded(
                child: PaButton(
                  label: label,
                  kind: value ? PaButtonKind.primary : PaButtonKind.outline,
                  onPressed: () => Navigator.pop(context, value),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.title,
    required this.content,
    required this.confirm,
  });
  final String title, content, confirm;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(rpx(44), rpx(52), rpx(44), rpx(22)),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: rpx(32),
            fontWeight: FontWeight.w600,
            color: Pa.text,
          ),
        ),
      ),
      if (content.isNotEmpty)
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: rpx(44)),
            child: Text(
              content,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: rpx(28), height: 1.5, color: Pa.muted),
            ),
          ),
        ),
      SizedBox(height: rpx(44)),
      const Divider(height: 1, color: Pa.divider),
      Semantics(
        container: true,
        button: true,
        child: InkWell(
          onTap: () => Navigator.pop(context, true),
          child: SizedBox(
            height: rpx(94),
            child: Center(
              child: Text(
                confirm,
                style: TextStyle(
                  fontSize: rpx(32),
                  fontWeight: FontWeight.w600,
                  color: Pa.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// 写一次业务数据：成功提示 [done]，失败直接说原因。返回是否成功。
Future<bool> submit(
  BuildContext context,
  Future<Object?> Function() write, {
  String? done,
}) async {
  try {
    await write();
    if (done != null && context.mounted) toast(context, done);
    return true;
  } catch (error) {
    if (context.mounted) {
      toast(
        context,
        error is GatewayFailure && error.message.isNotEmpty
            ? error.message
            : '操作没成功，请稍后再试。',
      );
    }
    return false;
  }
}

/// 提交期间不能再点的按钮。
class SubmitButton extends StatefulWidget {
  const SubmitButton({
    super.key,
    required this.label,
    required this.onSubmit,
    this.kind = PaButtonKind.primary,
    this.height = 44,
  });
  final String label;
  final Future<void> Function()? onSubmit;
  final PaButtonKind kind;
  final double height;

  @override
  State<SubmitButton> createState() => _SubmitButtonState();
}

class _SubmitButtonState extends State<SubmitButton> {
  var _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onSubmit!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: PaButton(
      label: widget.label,
      kind: widget.kind,
      height: widget.height,
      onPressed: _busy || widget.onSubmit == null ? null : _run,
    ),
  );
}

/// 五角星评分；给了 [onChanged] 才能点。
class PaStars extends StatelessWidget {
  const PaStars(this.score, {super.key, this.size});
  final num score;
  final double? size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: rpx(4),
    children: [
      for (var i = 1; i <= 5; i++)
        PaIcon(
          i <= score ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size ?? rpx(30),
          color: i <= score ? const Color(0xffffb020) : Pa.border,
        ),
    ],
  );
}
