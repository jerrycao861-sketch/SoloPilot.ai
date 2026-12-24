import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/biz_repository.dart';
import '../../../../data/services/live_camera.dart';
import '../../../../data/services/photo_pick.dart';
import '../../../../domain/models/session.dart';
import '../../../core/page_kit.dart';
import '../../../core/rpx.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../conversation/views/cards/zhuanle/fulfill_cards.dart';
import '../../conversation/views/cards/zhuanle/result_cards.dart'
    show taskCover;
import '../../../core/pa_icon.dart';

/// 履约详情（FulfillDetail.vue）、签到拍照、申诉、保单、履约工具。

Json asMap(Object? value) => Json.from(value as Map? ?? const {});
List<Json> asMaps(Object? value) => [
  for (final v in value as List? ?? const []) asMap(v),
];

/// 演示版不接入真实客服；需要了解作品时，去「我的 - 关于这个作品」。
void contactSupport(BuildContext context) {
  toast(context, '演示版不接入真实客服，可以在「我的 - 关于这个作品」里了解项目。');
}

class FulfillPage extends StatelessWidget {
  const FulfillPage({
    super.key,
    required this.biz,
    required this.orderId,
    this.focusInsurance = false,
  });
  final BizRepository biz;
  final String orderId;
  final bool focusInsurance;

  @override
  Widget build(BuildContext context) => PaPage(
    title: focusInsurance ? '保险详情' : '任务详情',
    body: BizLoader<Json>(
      biz: biz,
      load: () => biz.map('orderDetail', {'scheduleId': orderId}),
      build: (context, order) {
        if (order.isEmpty) {
          return PaEmpty(
            title: '没有找到这笔订单',
            action: '返回',
            onAction: () => goBack(context),
          );
        }
        final d = asMap(order['detail']);
        if (d['online'] == true) return _OnlineDetail(biz: biz, order: order);
        if (d['locked'] == true) {
          return PaList(
            children: [
              PaBox(
                child: Text(
                  '先提交第 1 单成果，这单就会开放。',
                  style: TextStyle(fontSize: rpx(26), color: Pa.text),
                ),
              ),
            ],
          );
        }
        return PaList(
          side: 20,
          gap: rpx(20),
          children: [
            if (!focusInsurance) ...[
              _Head(order: order, d: d),
              _Steps(biz: biz, orderId: orderId, d: d),
              _Amount(biz: biz, order: order, d: d),
            ],
            _Insurance(asMap(d['insurance'])),
            if (d['review'] case final Json review) _Review(review),
            _Faq(phone: d['phone'] as String? ?? ''),
          ],
        );
      },
    ),
  );
}

const _blue = Color(0xff1677ff);

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.trailing});
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PaBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: rpx(14),
              height: rpx(14),
              margin: EdgeInsets.only(right: rpx(10)),
              decoration: const BoxDecoration(
                color: _blue,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: rpx(30),
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        SizedBox(height: rpx(16)),
        ...children,
      ],
    ),
  );
}

/// 小节标题右边的金额。
class _Net extends StatelessWidget {
  const _Net(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: rpx(26),
      fontWeight: FontWeight.w700,
      color: _blue,
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.onCopy});
  final String label, value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: rpx(26),
      height: 1.5,
      color: Pa.secondary,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: rpx(12)),
      child: Row(
        children: [
          Text(label, style: style),
          SizedBox(width: rpx(24)),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: onCopy == null ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: onCopy == null ? style : style.copyWith(color: Pa.text),
            ),
          ),
          // 只有「复制」两个字能点：单独成一个按钮，不和整张卡合并。
          if (onCopy != null)
            Semantics(
              container: true,
              button: true,
              label: '复制$label',
              excludeSemantics: true,
              onTap: onCopy,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onCopy,
                child: Padding(
                  padding: EdgeInsets.only(left: rpx(12)),
                  child: Text(
                    '复制',
                    style: TextStyle(
                      fontSize: rpx(22),
                      height: 1.8,
                      color: _blue,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 卡片里的整行胶囊按钮：取消订单（描边）、申请理赔（浅紫）。
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.onTap,
    this.outline = false,
    this.top = 16,
  });
  final String label;
  final VoidCallback onTap;
  final bool outline;
  final num top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: rpx(top)),
    child: Semantics(
      container: true,
      button: true,
      child: Material(
        color: outline ? Pa.card : Pa.primary1,
        shape: StadiumBorder(
          side: outline ? const BorderSide(color: Pa.divider) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: rpx(72),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: rpx(26),
                  color: outline ? Pa.secondary : Pa.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _copy(BuildContext context, String id) async {
  var done = true;
  try {
    await Clipboard.setData(ClipboardData(text: id));
  } on PlatformException {
    done = false; // 浏览器没给剪贴板权限。
  }
  if (context.mounted) toast(context, done ? '订单编号已复制' : '复制失败，请再试一次');
}

/// 编号太长时保留头尾；复制的仍是完整编号。
String _shortId(String id) => id.length <= 22
    ? id
    : '${id.substring(0, 10)}…${id.substring(id.length - 8)}';

class _Head extends StatelessWidget {
  const _Head({required this.order, required this.d});
  final Json order, d;

  @override
  Widget build(BuildContext context) => PaBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeadRow(order: order, note: d['date'] as String? ?? ''),
        SizedBox(height: rpx(18)),
        _MapCard(d),
        if (d['distance'] case final String distance when distance.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: rpx(12)),
            child: Row(
              spacing: rpx(8),
              children: [
                PaIcon(
                  Icons.location_on_outlined,
                  size: rpx(24),
                  color: Pa.secondary,
                ),
                Expanded(
                  child: Text(
                    distance,
                    style: TextStyle(
                      fontSize: rpx(24),
                      height: 1.5,
                      color: Pa.secondary,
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

/// 封面、任务名、一行说明和状态。
class _HeadRow extends StatelessWidget {
  const _HeadRow({required this.order, required this.note});
  final Json order;
  final String note;

  @override
  Widget build(BuildContext context) {
    final status = asMap(asMap(order['detail'])['status']);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(16),
      children: [
        taskCover(order['cover'] as String?, rpx(104)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: rpx(8),
                children: [
                  Flexible(
                    child: Text(
                      order['title'] as String? ?? '',
                      style: TextStyle(
                        fontSize: rpx(32),
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: Pa.text,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                note,
                style: TextStyle(
                  fontSize: rpx(24),
                  height: 1.5,
                  color: Pa.secondary,
                ),
              ),
            ],
          ),
        ),
        StatusTag(
          status['text'] as String? ?? '',
          tone: status['tone'] as String?,
        ),
      ],
    );
  }
}

/// 服务地点地图：示意格子 + 定位点。
class _MapCard extends StatelessWidget {
  const _MapCard(this.d);
  final Json d;

  @override
  Widget build(BuildContext context) {
    final address = d['address'] as String? ?? '';
    return Semantics(
      container: true,
      label: '服务地点 $address',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(rpx(16)),
        child: SizedBox(
          height: rpx(220),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const CustomPaint(painter: _MapGrid()),
              Align(
                alignment: Alignment.topCenter,
                child: FractionallySizedBox(
                  widthFactor: .88,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: EdgeInsets.only(top: rpx(14)),
                      padding: EdgeInsets.symmetric(
                        horizontal: rpx(18),
                        vertical: rpx(10),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xeaffffff),
                        borderRadius: BorderRadius.circular(rpx(10)),
                      ),
                      child: Text(
                        address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: rpx(24),
                          height: 1.4,
                          color: Pa.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: rpx(16),
                bottom: rpx(14),
                child: Text(
                  d['brand'] as String? ?? '',
                  style: TextStyle(
                    fontSize: rpx(20),
                    color: const Color(0xffb4792f),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapGrid extends CustomPainter {
  const _MapGrid();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xffeaf2fb), BlendMode.src);
    final center = size.center(Offset.zero), step = rpx(46) * 1.25;
    final line = Paint()
      ..color = const Color(0xffd7e6f7)
      ..strokeWidth = 1.25;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(-8 * 3.14159 / 180);
    final reach = size.width;
    for (var at = -reach; at <= reach; at += step) {
      canvas
        ..drawLine(Offset(at, -reach), Offset(at, reach), line)
        ..drawLine(Offset(-reach, at), Offset(reach, at), line);
    }
    canvas
      ..restore()
      ..drawCircle(center, rpx(36), Paint()..color = const Color(0x221677ff))
      ..drawCircle(center, rpx(24), Paint()..color = _blue)
      ..drawCircle(center, rpx(8), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_MapGrid old) => false;
}

/// 出发 → 签到 → 完成 → 结算（FulfillmentFlow.vue 详情模式）。
class _Steps extends StatelessWidget {
  const _Steps({required this.biz, required this.orderId, required this.d});
  final BizRepository biz;
  final String orderId;
  final Json d;

  Future<void> _act(BuildContext context, int step, Json data) async {
    var evidence = (photos: const <String>[], note: '');
    if (data['evidence'] case final Map<Object?, Object?> sheet) {
      final picked = await showEvidenceSheet(context, sheet);
      if (picked == null || !context.mounted) return;
      evidence = picked;
    }
    final done = const ['已出发，路上小心', '已确认到场', '结果已提交，等待验收'][step];
    if (step == 0) {
      // 出发是客户端状态，真实后端没有对应接口。
      toast(context, done);
      return;
    }
    await submit(
      context,
      () => biz.checkin(
        step: step,
        orderId: orderId,
        photos: step > 0 ? evidence.photos : const <String>[],
      ),
      done: done,
    );
  }

  Future<void> _resubmit(BuildContext context, int step, Json data) async {
    final picked = await showEvidenceSheet(context, {
      ...data['evidence'] as Map,
      'required': true,
      'submitLabel': step == 1 ? '补交到场照片' : '补交成果材料',
    });
    if (picked == null || !context.mounted) return;
    await submit(
      context,
      () => biz.checkin(step: step, orderId: orderId, photos: picked.photos),
      done: '已补交，我重新看一遍',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (d['closed'] == true) {
      return PaBox(
        child: Text(
          '任务已关闭',
          style: TextStyle(fontSize: rpx(26), color: Pa.secondary),
        ),
      );
    }
    final steps = asMaps(d['steps']);
    return _Track(
      children: [
        for (final (i, step) in steps.indexed)
          _TrackStep(
            number: i + 1,
            state: step['state'] as String? ?? '',
            last: i == steps.length - 1,
            title: step['title'] as String,
            time: step['time'] as String? ?? '',
            status: step['done'] as String? ?? '',
            tip: step['tip'] as String?,
            children: _details(context, i, step),
          ),
      ],
    );
  }

  List<Widget> _details(BuildContext context, int i, Json step) {
    final photos = strings(step['photos']);
    return [
      if (step['caption'] case final String caption when caption.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(top: rpx(14)),
          child: Text(
            caption,
            style: TextStyle(fontSize: rpx(20), color: Color(0xff888888)),
          ),
        ),
      if (photos.isNotEmpty || step['resubmit'] == true)
        _PhotoRow(
          photos: photos,
          extra: step['resubmit'] != true
              ? null
              : _Resubmit(
                  label: i == 1 ? '补交到场照片' : '补交成果材料',
                  onTap: () => _resubmit(context, i, step),
                ),
        ),
      if (step['settled'] case final num amount) _Settled(amount),
      if (step['countdown'] case final Map<Object?, Object?> countdown)
        _bar(countdown),
      if (step['action'] case final Map<Object?, Object?> action)
        _StepButton(
          label: action['label'] as String,
          onSubmit: () => _act(context, i, step),
        ),
    ];
  }

  Widget _bar(Map<Object?, Object?> c) {
    final hex = '${c['color']}'.replaceFirst('#', '');
    final color = hex.length == 6
        ? Color(int.parse('ff$hex', radix: 16))
        : Pa.primary;
    final grow = c['direction'] == 'grow';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(top: rpx(22), bottom: rpx(10)),
          child: Text(
            '${c['text']}',
            style: TextStyle(
              fontSize: rpx(22),
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
        Container(
          height: rpx(12),
          alignment: grow ? Alignment.centerLeft : Alignment.centerRight,
          decoration: BoxDecoration(
            color: const Color(0xfff2e7f8),
            borderRadius: BorderRadius.circular(rpx(8)),
          ),
          child: FractionallySizedBox(
            widthFactor: (c['fraction'] as num).toDouble().clamp(
              grow ? 0 : .03,
              1,
            ),
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(rpx(8)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 详情页的流程轨迹：圆点用竖线串起来，当前这一步放进高亮块。
class _Track extends StatelessWidget {
  const _Track({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(rpx(30)),
    decoration: BoxDecoration(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(34)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _TrackStep extends StatelessWidget {
  const _TrackStep({
    required this.number,
    required this.state,
    required this.last,
    required this.title,
    this.time = '',
    this.status = '',
    this.tip,
    this.children = const [],
  });
  final int number;

  /// done / current / future。
  final String state;
  final bool last;
  final String title, time, status;
  final String? tip;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final done = state == 'done', current = state == 'current';
    final future = !done && !current;
    final top = current ? 12.0 : 0.0;
    return Stack(
      children: [
        // 竖线从圆点下面连到下一个圆点。
        if (!last)
          Positioned(
            left: rpx(20),
            top: top + rpx(52),
            bottom: done ? 0 : rpx(4),
            child: Container(
              width: rpx(4),
              decoration: BoxDecoration(
                color: done ? Pa.ink : const Color(0xffece9f1),
                borderRadius: BorderRadius.circular(rpx(2)),
              ),
            ),
          ),
        Positioned(
          left: 0,
          top: top,
          child: Container(
            width: rpx(44),
            height: rpx(44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? Pa.ink
                  : current
                  ? Pa.primary
                  : Pa.card,
              border: future
                  ? Border.all(color: const Color(0xffd6d3dc), width: 1.5)
                  : null,
              boxShadow: current
                  ? const [BoxShadow(color: Pa.primary2, spreadRadius: 4)]
                  : null,
            ),
            child: done
                ? PaIcon(Icons.check, size: rpx(26), color: Colors.white)
                : Text(
                    '$number',
                    style: TextStyle(
                      fontSize: rpx(22),
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: current ? Colors.white : const Color(0xff9ca3af),
                    ),
                  ),
          ),
        ),
        Container(
          width: double.infinity,
          margin: EdgeInsets.only(left: rpx(68), bottom: current ? 14 : 0),
          padding: current
              ? EdgeInsets.symmetric(horizontal: rpx(26), vertical: rpx(22))
              : EdgeInsets.only(bottom: rpx(34)),
          decoration: current
              ? BoxDecoration(
                  color: Pa.primary1,
                  borderRadius: BorderRadius.circular(rpx(26)),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 24),
                child: Row(
                  spacing: rpx(14),
                  children: [
                    // 标题和状态两侧等宽，时间就在这一行正中。
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: rpx(28),
                          fontWeight: FontWeight.w700,
                          color: future ? const Color(0xff999999) : Pa.text,
                        ),
                      ),
                    ),
                    if (time.isNotEmpty)
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: rpx(22),
                          color: Color(0xff999999),
                        ),
                      ),
                    if (status.isNotEmpty)
                      Expanded(
                        child: Text(
                          status,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: rpx(20),
                            color: Color(0xff888888),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (tip case final tip? when tip.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(top: rpx(18)),
                  child: Text(
                    tip,
                    style: TextStyle(
                      fontSize: rpx(24),
                      height: 1.7,
                      color: future
                          ? const Color(0xffaaaaaa)
                          : const Color(0xff666666),
                    ),
                  ),
                ),
              ...children,
            ],
          ),
        ),
      ],
    );
  }
}

class _Settled extends StatelessWidget {
  const _Settled(this.amount);
  final num amount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: rpx(12)),
    child: Text.rich(
      TextSpan(
        text: '实际到账 ',
        children: [
          TextSpan(
            text: '¥${amount.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
    ),
  );
}

/// 步骤里的动作按钮，靠右。
class _StepButton extends StatefulWidget {
  const _StepButton({required this.label, required this.onSubmit});
  final String label;
  final Future<void> Function() onSubmit;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  var _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onSubmit();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: rpx(22)),
    child: Align(
      alignment: Alignment.centerRight,
      child: PaButton.compact(
        label: widget.label,
        onPressed: _busy ? null : _run,
      ),
    ),
  );
}

/// 一排四格的证据照片。
class _PhotoRow extends StatelessWidget {
  const _PhotoRow({required this.photos, this.extra});
  final List<String> photos;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: rpx(18)),
    child: LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - rpx(36)) / 4;
        return Wrap(
          spacing: rpx(12),
          runSpacing: rpx(12),
          children: [
            for (final src in photos)
              SizedBox(
                width: width,
                height: width,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(rpx(14)),
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: PhotoThumb(src: src),
                  ),
                ),
              ),
            if (extra != null)
              SizedBox(width: width, height: width, child: extra),
          ],
        );
      },
    ),
  );
}

class _Resubmit extends StatelessWidget {
  const _Resubmit({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        foregroundPainter: const _DashedBox(),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xfff8f5ff),
            borderRadius: BorderRadius.circular(rpx(14)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: rpx(4),
            children: [
              PaIcon(
                Icons.photo_camera_outlined,
                size: rpx(30),
                color: Pa.primary,
              ),
              Text(
                '补交',
                style: TextStyle(
                  fontSize: rpx(20),
                  fontWeight: FontWeight.w600,
                  color: Pa.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DashedBox extends CustomPainter {
  const _DashedBox();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.5),
          Radius.circular(rpx(14)),
        ),
      );
    final paint = Paint()
      ..color = Pa.primary3
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 6) {
        canvas.drawPath(metric.extractPath(at, at + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => false;
}

/// 照片缩略图，点开看大图。
class PhotoThumb extends StatelessWidget {
  const PhotoThumb({super.key, required this.src, this.size});
  final String src;
  final double? size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '查看照片',
    child: GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Center(
            child: paPhoto(src, MediaQuery.sizeOf(context).width - 48),
          ),
        ),
      ),
      child: paPhoto(src, size ?? rpx(120)),
    ),
  );
}

class PhotoBox extends StatelessWidget {
  const PhotoBox({super.key, required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    width: rpx(120),
    height: rpx(120),
    decoration: BoxDecoration(
      color: Pa.surface,
      borderRadius: BorderRadius.circular(rpx(14)),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: rpx(4),
      children: [
        PaIcon(icon, size: rpx(34), color: Pa.secondary),
        PaNote(label),
      ],
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    child: Material(
      color: Pa.primary1,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: rpx(88),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: rpx(12),
            children: [
              PaIcon(icon, size: rpx(30), color: Pa.primary),
              Text(
                label,
                style: TextStyle(fontSize: rpx(26), color: Pa.primary),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 取消任务：先问原因，再确认。
Future<void> _cancelOrder(
  BuildContext context,
  BizRepository biz,
  Json order,
) async {
  final reason = await showPaSheet<String>(
    context,
    title: '取消任务',
    subtitle: '先告诉我取消这笔任务的原因',
    builder: (_) => _CancelForm(
      rules: asMap(order['detail'])['cancelRules'] as String? ?? '',
    ),
  );
  if (reason == null || !context.mounted) return;
  final sure = await ask(
    context,
    title: '确认取消这单任务？',
    content: '取消原因：$reason',
    confirm: '确认取消',
    cancel: '再想想',
  );
  if (!sure || !context.mounted) return;
  await submit(
    context,
    () => biz.write('cancelOrder', {'orderId': order['id'], 'reason': reason}),
    done: '任务已取消',
  );
}

class _Amount extends StatelessWidget {
  const _Amount({required this.biz, required this.order, required this.d});
  final BizRepository biz;
  final Json order, d;

  @override
  Widget build(BuildContext context) {
    final amount = asMap(d['amount']);
    final id = order['id'] as String;
    return _Section(
      title: '订单金额',
      trailing: _Net('预计到手${money(amount['net'] as num? ?? 0)}'),
      children: [
        for (final row in amount['rows'] as List? ?? const [])
          if (row case [final String label, final num value, final String sign])
            _Line(label, '$sign${money(value)}'),
        _Line('订单编号', _shortId(id), onCopy: () => _copy(context, id)),
        _Line('创建时间', d['created'] as String? ?? ''),
        if (d['canCancel'] == true)
          _Pill(
            label: '取消订单',
            outline: true,
            top: rpx(38),
            onTap: () => _cancelOrder(context, biz, order),
          ),
      ],
    );
  }
}

class _CancelForm extends StatefulWidget {
  const _CancelForm({required this.rules});
  final String rules;
  @override
  State<_CancelForm> createState() => _CancelFormState();
}

class _CancelFormState extends State<_CancelForm> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: rpx(26),
    children: [
      PaField(
        controller: _reason,
        hint: '例如：临时有事，去不了',
        lines: 2,
        maxLength: 100,
        onChanged: (_) => setState(() {}),
      ),
      PaNote(widget.rules),
      PaButton(
        label: '下一步',
        height: rpx(82),
        onPressed: _reason.text.trim().length < 2
            ? null
            : () => Navigator.pop(context, _reason.text.trim()),
      ),
    ],
  );
}

class _Insurance extends StatelessWidget {
  const _Insurance(this.data);
  final Json data;

  @override
  Widget build(BuildContext context) => _Section(
    title: '保障信息',
    trailing: data['badge'] is! String
        ? null
        : Transform.rotate(
            angle: -6 * 3.14159 / 180,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: rpx(14),
                vertical: rpx(4),
              ),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xff2f9e76)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                data['badge'] as String,
                style: TextStyle(
                  fontSize: rpx(20),
                  height: 1.5,
                  color: const Color(0xff2f9e76),
                ),
              ),
            ),
          ),
    children: [
      for (final line in strings(data['lines'])) _Para(line),
      if (data['rows'] case final List<Object?> rows when rows.isNotEmpty) ...[
        SizedBox(height: rpx(12)),
        const Divider(height: 1, color: Pa.divider),
        SizedBox(height: rpx(8)),
        for (final row in rows)
          if (row case [final String label, final String value])
            _Line(label, value),
      ],
      if (data['failed'] != true)
        _Pill(
          label: '申请理赔',
          onTap: () => ask(
            context,
            title: '申请理赔',
            content: '出险后请在订单内联系平台客服，提交事故说明与医疗凭证，平台协助保险公司完成审核。',
            cancel: null,
          ),
        ),
    ],
  );
}

/// 小节里的一段说明（ff-ins-line）。
class _Para extends StatelessWidget {
  const _Para(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: rpx(6)),
    child: Text(
      text,
      style: TextStyle(fontSize: rpx(24), height: 1.7, color: Pa.secondary),
    ),
  );
}

const _faqs = [
  (
    q: '到达后怎么开始服务？',
    a: [
      '到店后先在「任务」里点「我到店了」，完成到场记录，再按任务单要求开始服务。',
      '服务结束时点「完成服务」；到场和完成这两个时间就是履约记录，负责人验收时看的就是它们。',
    ],
  ),
  (
    q: '漏登记服务记录怎么办？',
    a: [
      '只要点了「我到店了」，到场记录就留在订单里，不会因为漏登记而消失。',
      '可以在任务详情里补登记一次，写清实际到场和服务时间；补不了或超过 24 小时的，联系客服核对到场时间与负责人反馈。',
    ],
  ),
  (
    q: '如何处理「未准时开始服务」？',
    a: [
      '还没到点：提前 30 分钟在「任务」里点「确认出发」，到店后照常点「我到店了」。',
      '预计晚到：尽早在任务里说明晚到原因，并告知现场负责人。',
      '已过点还没到店：先补上到场记录并说明原因，负责人确认后不计爽约；一直不确认会计入履约记录，影响信用分。',
    ],
  ),
];

/// 商家对这一单的评价，有了才出现。
class _Review extends StatelessWidget {
  const _Review(this.data);
  final Json data;

  @override
  Widget build(BuildContext context) {
    final score = data['score'] as num? ?? 0;
    final content = (data['content'] as String? ?? '').trim();
    final by = [
      data['by'],
      data['at'],
    ].whereType<String>().where((text) => text.isNotEmpty).join(' · ');
    return _Section(
      title: '商家评价',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: rpx(8),
        children: [
          PaStars(score),
          Text(
            score.toStringAsFixed(1),
            style: TextStyle(
              fontSize: rpx(26),
              fontWeight: FontWeight.w700,
              color: Pa.text,
            ),
          ),
        ],
      ),
      children: [
        if (content.isNotEmpty)
          Text(
            '“$content”',
            style: TextStyle(
              fontSize: rpx(24),
              height: 1.7,
              color: Pa.secondary,
            ),
          ),
        if (by.isNotEmpty) ...[
          if (content.isNotEmpty) SizedBox(height: rpx(12)),
          Text(
            by,
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: rpx(22), height: 1.55, color: Pa.muted),
          ),
        ],
      ],
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq({required this.phone});
  final String phone;

  @override
  Widget build(BuildContext context) => _Section(
    title: '常见问题',
    children: [
      for (final faq in _faqs)
        InkWell(
          onTap: () => showPaSheet<void>(
            context,
            title: faq.q,
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: rpx(22),
              children: [
                for (final line in faq.a)
                  PaNote(line, size: rpx(26), color: Pa.secondary),
                PaButton(
                  label: '知道了',
                  height: rpx(74),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: rpx(20)),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Pa.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    faq.q,
                    style: TextStyle(
                      fontSize: rpx(26),
                      height: 1.5,
                      color: Pa.text,
                    ),
                  ),
                ),
                PaIcon(Icons.arrow_forward_ios, size: rpx(20), color: Pa.text),
              ],
            ),
          ),
        ),
      SizedBox(height: rpx(24)),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: rpx(16),
        children: [
          _Contact(
            icon: Icons.phone_outlined,
            label: '联系商家',
            onTap: () => toast(context, '演示版：商家联系方式为虚构数据'),
          ),
          _Contact(
            icon: Icons.chat_bubble_outline,
            label: '联系客服',
            onTap: () => contactSupport(context),
          ),
        ],
      ),
    ],
  );
}

class _Contact extends StatelessWidget {
  const _Contact({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    child: Material(
      color: Pa.primary1,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: rpx(64),
          padding: EdgeInsets.symmetric(horizontal: rpx(32)),
          child: Row(
            spacing: rpx(8),
            children: [
              PaIcon(icon, size: rpx(28), color: Pa.primary),
              Text(
                label,
                style: TextStyle(fontSize: rpx(26), color: Pa.primary),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 线上任务的详情：没有地图、出发和保障，只有交付和结算（FulfillDetail.vue 的福利任务、体验任务）。
class _OnlineDetail extends StatelessWidget {
  const _OnlineDetail({required this.biz, required this.order});
  final BizRepository biz;
  final Json order;

  @override
  Widget build(BuildContext context) {
    final d = asMap(order['detail']);
    final id = order['id'] as String;
    final steps = asMaps(d['steps']);
    return PaList(
      side: 20,
      gap: rpx(20),
      children: [
        PaBox(
          child: _HeadRow(order: order, note: d['note'] as String? ?? ''),
        ),
        _Track(
          children: [
            for (final (i, row) in steps.indexed)
              _TrackStep(
                number: i + 1,
                state: row['phase'] as String? ?? 'future',
                last: i == steps.length - 1,
                title: row['title'] as String,
                time: row['time'] as String? ?? '',
                status: row['state'] as String? ?? '',
                tip: row['phase'] == 'done' ? null : row['tip'] as String?,
                children: [
                  if (strings(row['photos']) case final photos
                      when photos.isNotEmpty)
                    _PhotoRow(photos: photos),
                  if (row['link'] case final String link when link.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: rpx(14)),
                      child: Text(
                        link,
                        style: TextStyle(
                          fontSize: rpx(22),
                          color: Pa.secondary,
                        ),
                      ),
                    ),
                  if (row['settled'] case final num amount) _Settled(amount),
                  if (i == 0)
                    if (d['evidence'] case final Map<Object?, Object?> sheet)
                      _StepButton(
                        label: '提交结果',
                        onSubmit: () => _deliver(context, id, sheet),
                      ),
                ],
              ),
          ],
        ),
        _Action(
          icon: Icons.chat_bubble_outline,
          label: '联系客服',
          onTap: () => contactSupport(context),
        ),
        _Section(
          title: '交付要求',
          children: [
            for (final line in strings(d['requirements'])) _Para(line),
          ],
        ),
        _Section(
          title: '订单金额',
          trailing: _Net(
            '${d['amountLabel']}${money(d['amount'] as num? ?? 0)}',
          ),
          children: [
            _Line('任务金额', money(d['amount'] as num? ?? 0)),
            _Line('订单编号', _shortId(id), onCopy: () => _copy(context, id)),
            if (d['created'] case final String created when created.isNotEmpty)
              _Line('创建时间', created),
          ],
        ),
      ],
    );
  }

  Future<void> _deliver(
    BuildContext context,
    String id,
    Map<Object?, Object?> sheet,
  ) async {
    final picked = await showEvidenceSheet(context, sheet);
    if (picked == null || !context.mounted) return;
    await submit(
      context,
      () => biz.checkin(step: 2, orderId: id, photos: picked.photos),
      done: '凭证已提交，等待平台确认',
    );
  }
}

/* ---------------- 签到拍照 ---------------- */

/// 到店后拍照签到（checkin.vue）：页面里实时取景，点「确认到场」抓当前这一帧；
/// 不能取景时（没有相机或没给权限）改用系统相机或选图。
class CheckinPage extends StatefulWidget {
  const CheckinPage({super.key, required this.biz, required this.orderId});
  final BizRepository biz;
  final String orderId;
  @override
  State<CheckinPage> createState() => _CheckinPageState();
}

class _CheckinPageState extends State<CheckinPage> {
  final _camera = LiveCamera();
  final _now = ValueNotifier(DateTime.now());
  late final Timer _clock;
  String? _shot;

  /// null：相机还在打开（含等用户授权）。
  bool? _live;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _now.value = DateTime.now(),
    );
    unawaited(
      _camera.start().then((ready) {
        if (mounted) setState(() => _live = ready);
      }),
    );
  }

  @override
  void dispose() {
    _clock.cancel();
    _now.dispose();
    _camera.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    if (_live == null) return toast(context, '画面还没准备好，请稍等');
    if (_live!) return toast(context, '已重新取景，请对准门店招牌');
    try {
      final photos = await photoPicker(max: 1);
      if (mounted && photos.isNotEmpty) setState(() => _shot = photos.first);
    } on PhotoPickFailure catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  var _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _confirm();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final live = _live;
    if (live != true && _shot == null) await _take();
    final shot = live == true ? await _camera.capture() : _shot;
    if (live == true && shot == null && mounted) {
      toast(context, '画面还没准备好，请稍等');
    }
    if (shot == null || !mounted) return;
    final ok = await submit(
      context,
      () =>
          widget.biz.checkin(step: 1, orderId: widget.orderId, photos: [shot]),
      done: '已确认到场，开始计时',
    );
    if (ok && mounted) goBack(context);
  }

  Widget _circle(
    String label,
    double size,
    Color color,
    Widget child,
    VoidCallback onTap, {
    BoxBorder? border,
    Color? ring,
  }) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: border,
          boxShadow: [
            if (ring != null) BoxShadow(color: ring, spreadRadius: rpx(10)),
          ],
        ),
        child: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final safe = MediaQuery.paddingOf(context);
    String two(int n) => '$n'.padLeft(2, '0');
    TextStyle text(
      int size, {
      Color color = Colors.white,
      FontWeight? weight,
    }) => TextStyle(
      fontSize: rpx(size),
      height: 1.4,
      color: color,
      fontWeight: weight,
    );
    return Scaffold(
      backgroundColor: const Color(0xff0b0b0b),
      body: Column(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: [0, .6, 1],
                  colors: [
                    Color(0xff3a2b1f),
                    Color(0xff1c1712),
                    Color(0xff0d0c0b),
                  ],
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_live == true)
                    _camera.view()
                  else if (_live == false)
                    Center(
                      child: switch (_shot) {
                        final shot? => paPhoto(
                          shot,
                          MediaQuery.sizeOf(context).width,
                        ),
                        null => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _take,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: rpx(10),
                            children: [
                              PaIcon(
                                Icons.photo_camera_outlined,
                                size: rpx(72),
                                color: Colors.white,
                              ),
                              Text(
                                '相机未开启',
                                style: text(32, weight: FontWeight.w600),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: rpx(60),
                                ),
                                child: Text(
                                  '请在系统设置里允许相机权限；也可以点这里选一张照片',
                                  textAlign: TextAlign.center,
                                  style: text(
                                    24,
                                    color: const Color(0xa8ffffff),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      },
                    ),
                  Positioned(
                    left: rpx(28),
                    top: max(rpx(24), safe.top),
                    child: _circle(
                      '关闭',
                      rpx(64),
                      const Color(0x55000000),
                      PaIcon(Icons.close, size: rpx(36), color: Colors.white),
                      () => goBack(context),
                    ),
                  ),
                  Positioned(
                    left: rpx(28),
                    right: rpx(28),
                    bottom: rpx(130),
                    child: Container(
                      padding: EdgeInsets.only(left: rpx(18)),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: _shotGreen, width: rpx(6)),
                        ),
                      ),
                      child: BizLoader<Json>(
                        biz: widget.biz,
                        load: () => widget.biz.map('orderDetail', {
                          'scheduleId': widget.orderId,
                        }),
                        build: (context, order) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: rpx(8),
                          children: [
                            Row(
                              spacing: rpx(12),
                              children: [
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: rpx(14),
                                    vertical: rpx(4),
                                  ),
                                  decoration: BoxDecoration(
                                    color: _shotGreen,
                                    borderRadius: BorderRadius.circular(rpx(8)),
                                  ),
                                  child: Text(
                                    '现场拍照',
                                    style: text(22, weight: FontWeight.w600),
                                  ),
                                ),
                                ValueListenableBuilder(
                                  valueListenable: _now,
                                  builder: (context, t, _) {
                                    return Text(
                                      '${two(t.hour)}:${two(t.minute)}',
                                      style: text(30, weight: FontWeight.w700),
                                    );
                                  },
                                ),
                              ],
                            ),
                            Text(
                              asMap(order['detail'])['fullAddress']
                                      as String? ??
                                  '服务地点',
                              style: text(28, weight: FontWeight.w600),
                            ),
                            Text(
                              '${now.year}.${two(now.month)}.${two(now.day)} 周${'一二三四五六日'[now.weekday - 1]}',
                              style: text(24, color: const Color(0xd0ffffff)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: rpx(64),
                    child: Text(
                      '请本人出镜，同时拍摄门店招牌',
                      textAlign: TextAlign.center,
                      style: text(24, color: const Color(0xd8ffffff)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(
              top: rpx(28),
              bottom: rpx(36) + safe.bottom,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: rpx(80),
              children: [
                _circle(
                  '确认到场',
                  rpx(132),
                  const Color(0xff1677ff),
                  Text(
                    _busy ? '上传中' : '确认到场',
                    style: text(26, weight: FontWeight.w600),
                  ),
                  _submit,
                  ring: const Color(0x331677ff),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: rpx(8),
                  children: [
                    _circle(
                      '重拍',
                      rpx(104),
                      const Color(0x14ffffff),
                      PaIcon(Icons.refresh, size: rpx(40), color: Colors.white),
                      _take,
                      border: Border.all(
                        color: const Color(0x33ffffff),
                        width: rpx(2),
                      ),
                    ),
                    Text('重拍', style: text(22, color: const Color(0xccffffff))),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final _shotGreen = Color(0xff2fbf71);

/* ---------------- 申诉 ---------------- */

/// 选图：已选的缩略图 + 一个添加框。
class PhotoField extends StatelessWidget {
  const PhotoField({
    super.key,
    required this.photos,
    required this.max,
    required this.label,
    required this.onChanged,
  });
  final List<String> photos;
  final int max;
  final String label;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: rpx(14),
    runSpacing: 8,
    children: [
      for (final src in photos) PhotoThumb(src: src),
      if (photos.length < max)
        Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () async {
              try {
                final picked = await photoPicker(max: max - photos.length);
                onChanged([...photos, ...picked]);
              } on PhotoPickFailure catch (e) {
                if (context.mounted) toast(context, e.message);
              }
            },
            child: PhotoBox(icon: Icons.add, label: label),
          ),
        ),
    ],
  );
}

Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged) =>
    Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: rpx(26), color: Pa.text),
          ),
        ),
        Semantics(
          label: label,
          child: Switch(
            value: value,
            activeTrackColor: Pa.primary,
            onChanged: onChanged,
          ),
        ),
      ],
    );

class AppealPage extends StatefulWidget {
  const AppealPage({super.key, required this.biz, this.recordId = ''});
  final BizRepository biz;
  final String recordId;
  @override
  State<AppealPage> createState() => _AppealPageState();
}

class _AppealPageState extends State<AppealPage> {
  late final _record = TextEditingController(text: widget.recordId);
  final _content = TextEditingController();
  var _photos = <String>[];

  @override
  void dispose() {
    _record.dispose();
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '爽约申诉',
    body: PaList(
      children: [
        PaBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(26),
            children: [
              PaTitle('提交申诉', size: rpx(28)),
              const PaNote('如果你认为爽约记录有误（例如任务临时取消、地点无法到达），可以提交说明与凭证，平台会审核。'),
              PaField(controller: _record, hint: '爽约记录 ID（申诉详情里可找到）'),
              PaField(
                controller: _content,
                hint: '说明当时情况',
                lines: 4,
                maxLength: 500,
              ),
              PhotoField(
                photos: _photos,
                max: 3,
                label: '凭证',
                onChanged: (v) => setState(() => _photos = v),
              ),
              SubmitButton(
                label: '提交申诉',
                onSubmit: () async {
                  final ok = await submit(
                    context,
                    () => widget.biz.write('breachAppeal', {
                      'userBreachRecordId': _record.text.trim(),
                      'content': _content.text.trim(),
                      'images': _photos,
                    }),
                    done: '申诉已提交，等待审核',
                  );
                  if (ok && context.mounted) goBack(context);
                },
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/* ---------------- 保单、履约工具 ---------------- */

class InsurancePage extends StatefulWidget {
  const InsurancePage({super.key, required this.biz});
  final BizRepository biz;
  @override
  State<InsurancePage> createState() => _InsurancePageState();
}

class _InsurancePageState extends State<InsurancePage> {
  var _tab = 'insuranceList';

  @override
  Widget build(BuildContext context) => PaPage(
    title: '保单与理赔',
    body: PaList(
      children: [
        PaSegment(
          items: const {'insuranceList': '我的保单', 'claimList': '理赔记录'},
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        BizLoader<List<Json>>(
          key: ValueKey(_tab),
          biz: widget.biz,
          load: () => widget.biz.list(_tab),
          build: (context, rows) => rows.isEmpty
              ? PaEmpty(
                  icon: Icons.shield_outlined,
                  title: _tab == 'insuranceList' ? '暂无保单' : '暂无理赔记录',
                  desc: '接单投保后可在对应任务里查看',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: rpx(22),
                  children: [
                    for (final row in rows)
                      PaBox(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: rpx(12),
                          children: [
                            PaTitle(
                              row['title'] as String? ?? '',
                              size: rpx(28),
                              trailing: StatusTag(
                                row['status'] as String? ?? '—',
                              ),
                            ),
                            PaNote(row['desc'] as String? ?? ''),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    ),
  );
}

class FulfillToolsPage extends StatefulWidget {
  const FulfillToolsPage({super.key, required this.biz});
  final BizRepository biz;
  @override
  State<FulfillToolsPage> createState() => _FulfillToolsPageState();
}

class _FulfillToolsPageState extends State<FulfillToolsPage> {
  final _schedule = TextEditingController();
  bool? _auto;

  @override
  void dispose() {
    _schedule.dispose();
    super.dispose();
  }

  Future<void> _waitlist(bool confirm) async {
    if (_schedule.text.trim().isEmpty) return toast(context, '请填写班次 ID');
    await submit(
      context,
      () => widget.biz.write('waitlistConfirm', {
        'scheduleId': _schedule.text.trim(),
        'operation': confirm ? 1 : 2,
      }),
      done: confirm ? '已确认候补' : '已取消候补',
    );
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '履约工具',
    body: PaList(
      children: [
        PaBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(22),
            children: [
              PaTitle('候补确认 / 取消', size: rpx(28)),
              const PaNote('任务开始前 36 小时内的候补订单，可以在这里确认或取消。'),
              PaField(controller: _schedule, hint: '班次 ID'),
              Row(
                spacing: rpx(22),
                children: [
                  Expanded(
                    child: SubmitButton(
                      label: '确认候补',
                      height: rpx(74),
                      onSubmit: () => _waitlist(true),
                    ),
                  ),
                  Expanded(
                    child: SubmitButton(
                      label: '取消候补',
                      height: rpx(74),
                      kind: PaButtonKind.soft,
                      onSubmit: () => _waitlist(false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        BizLoader<Json>(
          biz: widget.biz,
          load: () => widget.biz.map('autoClockGet'),
          build: (context, data) {
            final value = _auto ?? data['enabled'] == true;
            return PaBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: rpx(22),
                children: [
                  PaTitle('自动确认到场', size: rpx(28)),
                  const PaNote('开启后到点自动确认到场（以平台规则为准）。'),
                  _switchRow('允许自动确认到场', value, (v) {
                    setState(() => _auto = v);
                  }),
                  SubmitButton(
                    label: '保存设置',
                    onSubmit: () => submit(
                      context,
                      () =>
                          widget.biz.write('autoClockSave', {'enabled': value}),
                      done: '设置已保存',
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    ),
  );
}
