import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/rpx.dart';
import '../../../../business/views/promise_rules.dart';
import '../card_style.dart';
import '../pa_catalog.dart' show CardScope;
import 'custody_agreement.dart';
import 'intake_cards.dart' show IntakeButton;
import '../../../../../core/pa_icon.dart';

/// S2 挑活结果的三张卡（zhuanle/v1：TaskBundle、SingleTask、NoMatch），卡面按 原设计稿 的
/// TaskBundleCard.vue、SingleTaskCard.vue、NoMatchCard.vue；文字和数都由服务端算好下发。

bool _busy(BuildContext context) => CardScope.maybeBusy(context);

VoidCallback? _send(BuildContext context, Object? action) =>
    action is! NodeAction || _busy(context) ? null : () => unawaited(action());

/// 任务封面：真实接口给 OSS URL，演示给本地资源名（src/static/demo/scenes/*.jpg）。
Widget taskCover(String? name, double size) {
  final src = name ?? 'retail-promo';
  final placeholder = Container(width: size, height: size, color: Pa.surface);
  return ClipRRect(
    borderRadius: BorderRadius.circular(rpx(18)),
    child: src.startsWith('http')
        ? Image.network(
            src,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => placeholder,
          )
        : Image.asset(
            'assets/covers/$src.jpg',
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => placeholder,
          ),
  );
}

/// `.app-card`：白底、20 圆角。
class _Card extends StatelessWidget {
  const _Card({required this.children, this.padding});
  final List<Widget> children;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding ?? EdgeInsets.fromLTRB(rpx(30), rpx(34), rpx(30), rpx(30)),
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

final _title = TextStyle(
  fontSize: rpx(32),
  fontWeight: FontWeight.w700,
  height: 1.5,
  color: Pa.text,
);

/* ---------------- 首批任务卡 ---------------- */

class TaskBundleCard extends StatefulWidget {
  const TaskBundleCard({super.key, required this.props});
  final ComponentProps props;
  @override
  State<TaskBundleCard> createState() => _TaskBundleCardState();
}

class _TaskBundleCardState extends State<TaskBundleCard>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  var _expireSent = false;
  var _expanded = false;

  /// 没勾协议就点了确认：勾选行抖一下、标红。
  var _warn = false;
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  /// 协议勾没勾：写在卡的数据模型 /agreed，确认时随 confirm 带回服务端。
  bool get _agreed => widget.props.writable('agreed')?.value == true;

  void _setAgreed(bool value) {
    widget.props.writable('agreed')?.set(value);
    setState(() => _warn = false);
  }

  Future<void> _readAgreement() async {
    if (await showCustodyAgreement(context, agree: true) && mounted) {
      _setAgreed(true);
    }
  }

  /// 倒计时按真实时间走（TaskBundleCard.vue）：到点发一次 expire。
  void _sync() {
    final promise = widget.props.value('promise');
    final deadline = promise is Map ? promise['deadline'] : null;
    final counting =
        promise is Map && promise['state'] == 'pending' && deadline is num;
    if (!counting) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      final left = deadline.toInt() - DateTime.now().millisecondsSinceEpoch;
      if (left <= 0 && !_expireSent) {
        _expireSent = true;
        final expire = widget.props.action('expire');
        if (expire != null) unawaited(expire());
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TaskBundleCard old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final props = widget.props;
    final rows = [for (final r in props.list('rows')) ?r as Map?];
    final open = rows.where((r) => r['locked'] != true).toList();
    final locked = rows.where((r) => r['locked'] == true).toList();
    final promise = props.value('promise');
    final state = promise is Map ? '${promise['state']}' : null;
    final expired = state == 'expired';
    final waiting = props.number('waiting')?.toInt() ?? locked.length;
    final instruction = props.string('instruction');
    final terms = promise is Map
        ? [for (final t in promise['terms'] as List? ?? const []) '$t']
        : <String>[];
    // 只有新人首单卡带协议；老用户的卡没有这一项。
    final agreement = props.value('agreement') is Map;
    VoidCallback? confirm() {
      final send = _send(context, props.action('confirm'));
      if (send == null || !agreement || _agreed) return send;
      return () {
        setState(() => _warn = true);
        unawaited(_shake.forward(from: 0));
      };
    }

    String buttonText() {
      if (expired) return '已取消';
      final deadline = promise is Map ? promise['deadline'] : null;
      if (deadline is! num) return '确认';
      // Web 上整数按 JS 数算，位移做不了上限；只取下限 0。
      final left = math.max(
        0,
        deadline.toInt() - DateTime.now().millisecondsSinceEpoch,
      );
      final seconds = (left / 1000).ceil();
      return '请在 ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} 内确认';
    }

    final card = _Card(
      children: [
        Text(props.string('title') ?? '', style: _title),
        if (instruction != null)
          Padding(
            padding: EdgeInsets.only(top: rpx(28)),
            child: Text(
              instruction,
              style: TextStyle(
                fontSize: rpx(22),
                height: 1.8,
                color: Pa.secondary,
              ),
            ),
          ),
        SizedBox(height: rpx(14)),
        for (final (i, row) in open.indexed) ...[
          if (i > 0) SizedBox(height: rpx(18)),
          _TaskRow(row: row, onTap: _send(context, row['open'])),
        ],
        if (waiting > 0) ...[
          Padding(
            padding: EdgeInsets.only(top: rpx(34)),
            child: Text(
              '完成第 1 单后，下面 $waiting 单将自动开放',
              style: TextStyle(fontSize: rpx(22), color: Color(0xff888888)),
            ),
          ),
          SizedBox(height: rpx(18)),
          LayoutBuilder(
            builder: (context, box) {
              final size = (box.maxWidth - 8 * 4) / 5;
              return Wrap(
                spacing: rpx(14),
                runSpacing: 8,
                children: [
                  for (final _ in locked)
                    _LockTile(size: size, cancelled: expired),
                ],
              );
            },
          ),
        ],
        if (state == 'pending' || expired) ...[
          _PromiseBlock(terms: terms),
          if (agreement)
            AnimatedBuilder(
              animation: _shake,
              builder: (context, child) => Transform.translate(
                offset: Offset(
                  math.sin(_shake.value * math.pi * 6) * 6 * (1 - _shake.value),
                  0,
                ),
                child: child,
              ),
              child: _AgreementRow(
                agreed: _agreed,
                warn: _warn,
                onToggle: expired ? null : () => _setAgreed(!_agreed),
                onRead: expired ? null : _readAgreement,
              ),
            ),
        ] else if (state == 'confirmed')
          _PromiseDone(
            at: '${(promise as Map)['at']}',
            terms: terms,
            agreement: agreement,
            expanded: _expanded,
            onToggle: () => setState(() => _expanded = !_expanded),
          ),
        if (props.action('schedule') != null)
          GestureDetector(
            onTap: _send(context, props.action('schedule')),
            child: Container(
              margin: EdgeInsets.only(top: rpx(26)),
              constraints: const BoxConstraints(minHeight: 32),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Pa.divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '更多任务，查看完整日程',
                      style: TextStyle(
                        fontSize: rpx(24),
                        fontWeight: FontWeight.w600,
                        color: Pa.primary,
                      ),
                    ),
                  ),
                  PaIcon(Icons.chevron_right, size: rpx(26), color: Pa.primary),
                ],
              ),
            ),
          ),
        if ((state == 'pending' || expired) && open.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: rpx(30)),
            child: IntakeButton(
              text: buttonText(),
              block: true,
              height: rpx(78),
              onPressed: expired ? null : confirm(),
            ),
          )
        else if (props.string('startLabel') case final label?)
          Padding(
            padding: EdgeInsets.only(top: rpx(30)),
            child: IntakeButton(
              text: label,
              block: true,
              height: rpx(78),
              onPressed: _send(context, props.action('start')),
            ),
          ),
      ],
    );
    // 超时取消的那批：整张卡淡下去，留在对话里。
    return expired ? Opacity(opacity: .45, child: card) : card;
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.row, this.onTap});
  final Map<Object?, Object?> row;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: '查看任务：${row['title']}，${row['status']}',
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: rpx(22), vertical: rpx(26)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(rpx(26)),
          gradient: const LinearGradient(
            colors: [Color(0xffeaf8f1), Color(0xffedf7fc)],
          ),
        ),
        child: Row(
          children: [
            taskCover(row['cover'] as String?, 44),
            SizedBox(width: rpx(18)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          '${row['title']}',
                          style: TextStyle(
                            fontSize: rpx(26),
                            fontWeight: FontWeight.w600,
                            height: 1.5,
                            color: Pa.text,
                          ),
                        ),
                      ),
                      Text(
                        '${row['pay']}',
                        style: TextStyle(
                          fontSize: rpx(28),
                          fontWeight: FontWeight.w700,
                          color: Pa.primary,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: rpx(8)),
                    child: Text(
                      '${row['shop']}',
                      style: TextStyle(
                        fontSize: rpx(20),
                        height: 1.5,
                        color: Color(0xff888888),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: rpx(10)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${row['time']}',
                            style: TextStyle(
                              fontSize: rpx(22),
                              height: 1.5,
                              color: Pa.secondary,
                            ),
                          ),
                        ),
                        Text(
                          '${row['status']}',
                          style: TextStyle(
                            fontSize: rpx(20),
                            color: row['active'] == true
                                ? const Color(0xff16865b)
                                : const Color(0xff777777),
                          ),
                        ),
                        if (onTap != null) ...[
                          SizedBox(width: rpx(12)),
                          PaIcon(
                            Icons.chevron_right,
                            size: rpx(24),
                            color: Color(0xff888888),
                          ),
                        ],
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
  );
}

/// 锁着的后续单：渐变底、半透明白底锁图标；超时取消后写「已取消」。
class _LockTile extends StatelessWidget {
  const _LockTile({required this.size, required this.cancelled});
  final double size;
  final bool cancelled;
  @override
  Widget build(BuildContext context) => Semantics(
    label: cancelled ? '任务已取消' : '任务暂未开放',
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(rpx(22)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffece7f7), Color(0xfff6f4f8), Color(0xfff9ece6)],
        ),
      ),
      child: cancelled
          ? Text(
              '已取消',
              style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
            )
          : Container(
              width: rpx(60),
              height: rpx(60),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .7),
                borderRadius: BorderRadius.circular(rpx(20)),
              ),
              child: PaIcon(
                Icons.lock_outline,
                size: rpx(34),
                color: Color(0xff8b8799),
              ),
            ),
    ),
  );
}

const _termIcons = [
  Icons.description_outlined,
  Icons.schedule,
  Icons.info_outline,
];

class _PromiseBlock extends StatelessWidget {
  const _PromiseBlock({required this.terms});
  final List<String> terms;
  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(top: rpx(22)),
    padding: EdgeInsets.fromLTRB(rpx(20), rpx(17), rpx(20), rpx(20)),
    decoration: BoxDecoration(
      color: Pa.surface,
      borderRadius: BorderRadius.circular(rpx(18)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标题和确认后的「已确认履约承诺」同一字号、同一圆角和内边距；没确认前用中性灰底。
        Padding(
          padding: EdgeInsets.only(bottom: rpx(15)),
          child: Text(
            '履约承诺确认',
            style: TextStyle(
              fontSize: rpx(22),
              fontWeight: FontWeight.w600,
              color: Pa.text,
            ),
          ),
        ),
        // 确认前后同一套样式：浅灰小图标 + 小号次要灰文字（2026-12-09 用户定）。
        for (final (i, term) in terms.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : rpx(11)),
            child: _DoneTerm(
              icon: _termIcons[i % _termIcons.length],
              child: _Term(term, muted: true, small: true),
            ),
          ),
      ],
    ),
  );
}

/// 一条承诺；《履约规则》点开是规则抽屉。
class _Term extends StatefulWidget {
  const _Term(this.text, {this.muted = false, this.small = false});
  final String text;
  final bool muted;

  /// 已确认后展开的条目：小一号，《履约规则》用主色，不和上面的标题抢。
  final bool small;
  @override
  State<_Term> createState() => _TermState();
}

class _TermState extends State<_Term> {
  late final _open = TapGestureRecognizer()
    ..onTap = () => showPromiseRules(context);

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _Term(:text, :muted, :small) = widget;
    final style = TextStyle(
      fontSize: small ? _termSize() : rpx(24),
      height: small ? 1.5 : 1.6,
      color: muted ? Pa.secondary : Pa.text,
    );
    final at = text.indexOf('《履约规则》');
    if (at < 0) return Text(text, style: style);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: '《履约规则》',
            recognizer: _open,
            style: small
                ? const TextStyle(color: Pa.primary)
                : const TextStyle(
                    color: Pa.secondary,
                    decoration: TextDecoration.underline,
                  ),
          ),
          TextSpan(text: text.substring(at + '《履约规则》'.length)),
        ],
      ),
    );
  }
}

/// 履约承诺条目的字号：比区块标题小，确认前后一致。
double _termSize() => rpx(20);

/// 履约承诺的一条（确认前、确认后展开都用）：浅灰小图标 + 文字。
class _DoneTerm extends StatelessWidget {
  const _DoneTerm({required this.icon, required this.child});
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.only(top: rpx(4), right: rpx(11)),
        child: PaIcon(icon, size: rpx(24), color: Pa.muted),
      ),
      Expanded(child: child),
    ],
  );
}

class _PromiseDone extends StatelessWidget {
  const _PromiseDone({
    required this.at,
    required this.terms,
    required this.agreement,
    required this.expanded,
    required this.onToggle,
  });
  final String at;
  final List<String> terms;
  final bool agreement;
  final bool expanded;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(top: rpx(22)),
    decoration: BoxDecoration(
      color: Pa.primary1,
      borderRadius: BorderRadius.circular(rpx(18)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: onToggle,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: rpx(20),
              vertical: rpx(16),
            ),
            child: Row(
              children: [
                Container(
                  width: rpx(30),
                  height: rpx(30),
                  decoration: const BoxDecoration(
                    color: Pa.primary,
                    shape: BoxShape.circle,
                  ),
                  child: PaIcon(
                    Icons.check,
                    size: rpx(20),
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: rpx(12)),
                Expanded(
                  child: Text(
                    '已确认履约承诺 · $at',
                    style: TextStyle(
                      fontSize: rpx(22),
                      fontWeight: FontWeight.w600,
                      color: Pa.primary,
                    ),
                  ),
                ),
                PaIcon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  size: rpx(30),
                  color: Pa.primary,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: EdgeInsets.fromLTRB(rpx(20), 0, rpx(20), rpx(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, term) in terms.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : rpx(11)),
                    child: _DoneTerm(
                      icon: _termIcons[i % _termIcons.length],
                      child: _Term(term, muted: true, small: true),
                    ),
                  ),
                if (agreement)
                  Padding(
                    padding: EdgeInsets.only(top: terms.isEmpty ? 0 : rpx(11)),
                    child: _DoneTerm(
                      icon: Icons.draw_outlined,
                      child: GestureDetector(
                        onTap: () => showCustodyAgreement(context),
                        child: Text.rich(
                          TextSpan(
                            text: '已同意',
                            children: [
                              TextSpan(
                                text: '《$custodyAgreementTitle》',
                                style: const TextStyle(color: Pa.primary),
                              ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: _termSize(),
                            height: 1.5,
                            color: Pa.secondary,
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
  );
}

/// 确认按钮上方：「我已阅读并同意《接单托管服务协议》」，圆形勾选框同登录页。
class _AgreementRow extends StatelessWidget {
  const _AgreementRow({
    required this.agreed,
    required this.warn,
    required this.onToggle,
    required this.onRead,
  });
  final bool agreed;
  final bool warn;
  final VoidCallback? onToggle;
  final VoidCallback? onRead;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: rpx(22)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Semantics(
              checked: agreed,
              label: '已阅读并同意$custodyAgreementTitle',
              child: GestureDetector(
                key: const ValueKey('custody-consent'),
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    rpx(0),
                    rpx(11),
                    rpx(13),
                    rpx(11),
                  ),
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: agreed ? Pa.primary : null,
                      border: Border.all(
                        color: agreed
                            ? Pa.primary
                            : warn
                            ? Pa.error
                            : const Color(0xffbbb2ac),
                      ),
                    ),
                    child: agreed
                        ? PaIcon(
                            Icons.check,
                            color: Colors.white,
                            size: rpx(22),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            GestureDetector(
              onTap: onToggle,
              child: Text(
                '我已阅读并同意',
                style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
              ),
            ),
            Flexible(
              child: GestureDetector(
                onTap: onRead,
                child: Text(
                  '《$custodyAgreementTitle》',
                  style: TextStyle(fontSize: rpx(22), color: Pa.primary),
                ),
              ),
            ),
          ],
        ),
        if (warn && !agreed)
          Padding(
            padding: EdgeInsets.only(left: rpx(43)),
            child: Text(
              '请先阅读并同意协议，经纪人才能替你接这几单',
              style: TextStyle(fontSize: rpx(22), color: Pa.error),
            ),
          ),
      ],
    ),
  );
}

/* ---------------- 单任务卡 ---------------- */

class SingleTaskCard extends StatelessWidget {
  const SingleTaskCard({super.key, required this.props});
  final ComponentProps props;
  @override
  Widget build(BuildContext context) {
    final route = props.string('route');
    final note = props.string('note');
    final hint = props.string('hint');
    final startText = props.string('startText');
    final open = props.action('open');
    return _Card(
      children: [
        Text(props.string('title') ?? '', style: _title),
        Semantics(
          button: open != null,
          label: '查看${props.string('name')}的履约订单详情',
          child: GestureDetector(
            onTap: _send(context, open),
            child: Container(
              margin: EdgeInsets.only(top: rpx(22)),
              padding: EdgeInsets.all(rpx(22)),
              decoration: BoxDecoration(
                color: const Color(0xffeef6f2),
                borderRadius: BorderRadius.circular(rpx(22)),
              ),
              child: Row(
                children: [
                  taskCover(props.string('cover'), 56),
                  SizedBox(width: rpx(22)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              props.string('name') ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: rpx(28),
                                fontWeight: FontWeight.w700,
                                color: Pa.text,
                              ),
                            ),
                            SizedBox(width: rpx(14)),
                            Expanded(
                              child: Text(
                                props.string('store') ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: rpx(22),
                                  color: Pa.secondary,
                                ),
                              ),
                            ),
                            Text(
                              props.string('pay') ?? '',
                              style: TextStyle(
                                fontSize: rpx(28),
                                fontWeight: FontWeight.w700,
                                color: Color(0xffd92d20),
                              ),
                            ),
                          ],
                        ),
                        if (route != null) ...[
                          SizedBox(height: rpx(6)),
                          Text(route, style: _meta),
                        ],
                        SizedBox(height: rpx(6)),
                        Text(props.string('time') ?? '', style: _meta),
                      ],
                    ),
                  ),
                  if (props.action('open') != null)
                    PaIcon(
                      Icons.chevron_right,
                      size: rpx(26),
                      color: Color(0xff7c8f85),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (note != null)
          Padding(
            padding: EdgeInsets.only(top: rpx(22)),
            child: Row(
              children: [
                PaIcon(
                  Icons.notifications_none,
                  size: rpx(26),
                  color: Pa.secondary,
                ),
                SizedBox(width: rpx(12)),
                Expanded(
                  child: Text(
                    note,
                    style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                  ),
                ),
              ],
            ),
          ),
        if (startText != null)
          Padding(
            padding: EdgeInsets.only(top: rpx(30)),
            child: IntakeButton(
              text: startText,
              block: true,
              height: rpx(78),
              onPressed: _send(context, props.action('start')),
            ),
          )
        else if (hint != null)
          Padding(
            padding: EdgeInsets.only(top: rpx(26)),
            child: Text(
              hint,
              style: TextStyle(fontSize: rpx(22), height: 1.6, color: Pa.muted),
            ),
          ),
      ],
    );
  }
}

final _meta = TextStyle(fontSize: rpx(22), color: Color(0xff4b5f55));

/* ---------------- 没挑到 ---------------- */

class NoMatchCard extends StatelessWidget {
  const NoMatchCard({super.key, required this.props});
  final ComponentProps props;
  @override
  Widget build(BuildContext context) => _Card(
    padding: EdgeInsets.all(rpx(30)),
    children: [
      Text(
        props.string('heading') ?? '',
        style: TextStyle(
          fontSize: rpx(30),
          fontWeight: FontWeight.w700,
          height: 1.4,
          color: Pa.text,
        ),
      ),
      SizedBox(height: rpx(22)),
      for (final (i, item) in props.list('suggestions').indexed)
        if (item is Map)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : rpx(16)),
            child: Semantics(
              button: true,
              child: GestureDetector(
                onTap: _send(context, item['act']),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: rpx(22),
                    vertical: rpx(20),
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xfff5f2fc),
                    borderRadius: BorderRadius.circular(rpx(22)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item['title']}',
                              style: TextStyle(
                                fontSize: rpx(26),
                                height: 1.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xff292035),
                              ),
                            ),
                            SizedBox(height: rpx(6)),
                            Text(
                              '${item['detail']}',
                              style: TextStyle(
                                fontSize: rpx(24),
                                color: Color(0xff625970),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: rpx(18)),
                      Text(
                        '${item['action']} ›',
                        style: TextStyle(
                          fontSize: rpx(26),
                          fontWeight: FontWeight.w600,
                          color: Color(0xff5136bd),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
    ],
  );
}
