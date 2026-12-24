import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/rpx.dart';
import '../../../../../../data/services/gateway_uri.dart';
import '../../../../../../data/services/photo_pick.dart';
import '../card_style.dart';
import '../pa_catalog.dart' show CardScope;
import 'intake_cards.dart' show IntakeButton;
import '../../../../../core/pa_icon.dart';

/// S3 首单履约的卡（zhuanle/v1：FulfillStep、HourlyPolicy），卡面按 原设计稿 FulfillmentFlow.vue 的对话模式：
/// 每步一张卡，当前步可操作，做完原地收成记录。倒计时、提醒、进度都由服务端算好；照片抽屉在客户端
/// （FulfillmentEvidenceSheet.vue），选好的照片和说明写进卡的数据模型（/photos、/note）后发 submit。

bool _busy(BuildContext context) => CardScope.maybeBusy(context);

VoidCallback? _send(BuildContext context, Object? action) =>
    action is! NodeAction || _busy(context) ? null : () => unawaited(action());

List<String> _strings(Object? value) => [
  if (value is List)
    for (final v in value)
      if (v is String) v,
];

const _shadow = [
  BoxShadow(color: Color(0x0a2a2442), offset: Offset(0, 1), blurRadius: 2),
  BoxShadow(color: Color(0x142a2442), offset: Offset(0, 6), blurRadius: 20),
];

/// 照片：data URL 或服务端路径。
Widget paPhoto(String src, double size) {
  debugPrint('[图片调试] paPhoto src=$src');
  final ImageProvider image;
  if (src.startsWith('data:')) {
    image = MemoryImage(base64Decode(src.substring(src.indexOf(',') + 1)));
  } else if (src.startsWith('http')) {
    image = NetworkImage(src);
  } else if (src.startsWith('/static/')) {
    // 演示素材跟着 H5 一起发布；相对当前页面路径解析，兼容子路径部署。
    image = NetworkImage(Uri.base.resolve(src.substring(1)).toString());
  } else if (src.startsWith('/')) {
    // 网关相对路径（如 /api/biz/photo/xxx），用 API 网关域名解析。
    image = NetworkImage(gatewayUri().resolve(src).toString());
  } else {
    // 演示版没有远程素材，使用本地占位图。
    image = const AssetImage('assets/covers/onsite-host.jpg');
  }
  return ClipRRect(
    borderRadius: BorderRadius.circular(rpx(14)),
    child: Image(
      image: image,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          Container(width: size, height: size, color: Pa.surface),
    ),
  );
}

/* ---------------- 每步一张卡 ---------------- */

class FulfillStepCard extends StatelessWidget {
  const FulfillStepCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final record = props.value('record');
    final depart = props.value('depart');
    final arrive = props.value('arrive');
    final deliver = props.value('deliver');
    final settle = props.value('settle');
    final notes = props.value('notes');
    final rail = props.value('rail');
    final schedule = props.string('schedule');
    final statusKey = props.string('statusKey') ?? 'pending';
    final statusColor = switch (statusKey) {
      'active' => Pa.primary,
      'settling' => const Color(0xffb26a00),
      'done' => const Color(0xff3b6d11),
      _ => Pa.muted,
    };
    final statusIcon = switch (statusKey) {
      'active' => Icons.play_circle_outline,
      'settling' => Icons.currency_yen,
      'done' => Icons.check_circle_outline,
      _ => Icons.schedule,
    };
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(rpx(30)),
      decoration: BoxDecoration(
        color: Pa.card,
        borderRadius: BorderRadius.circular(rpx(22)),
        boxShadow: _shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  props.string('title') ?? '',
                  style: TextStyle(
                    fontSize: rpx(30),
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: Color(0xff19181a),
                  ),
                ),
              ),
              SizedBox(width: rpx(14)),
              Padding(
                padding: EdgeInsets.only(top: rpx(4)),
                child: Row(
                  children: [
                    PaIcon(statusIcon, size: rpx(24), color: statusColor),
                    SizedBox(width: rpx(6)),
                    Text(
                      props.string('statusLabel') ?? '',
                      style: TextStyle(
                        fontSize: rpx(22),
                        fontWeight: FontWeight.w500,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (schedule != null)
            Padding(
              padding: EdgeInsets.only(top: rpx(4)),
              child: Text(
                schedule,
                style: TextStyle(
                  fontSize: rpx(22),
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: Color(0xff66636d),
                ),
              ),
            ),
          if (rail is Map) _Rail(rail: rail),
          if (notes is Map) _Notes(notes: notes),
          if (record is Map) ..._record(context, record),
          if (depart is Map) ..._depart(context, depart),
          if (arrive is Map) ..._arrive(context, arrive),
          if (deliver is Map) ..._deliver(context, deliver),
          if (settle is Map) ..._settle(settle),
          if (props.action('issue') != null)
            Container(
              margin: EdgeInsets.only(top: rpx(22)),
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: CardScope.maybeBusy(context)
                    ? null
                    : () => unawaited(props.action('issue')!()),
                icon: Icon(Icons.report_outlined, size: rpx(28)),
                label: Text('上报异常', style: TextStyle(fontSize: rpx(22))),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xff8f261b),
                  padding: EdgeInsets.symmetric(
                    horizontal: rpx(14),
                    vertical: rpx(8),
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          if (props.action('detail') != null)
            Container(
              margin: EdgeInsets.only(top: rpx(26)),
              padding: EdgeInsets.only(top: rpx(22)),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0x14222222))),
              ),
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: _send(context, props.action('detail')),
                child: Text(
                  '查看详情 ›',
                  style: TextStyle(fontSize: rpx(22), color: Color(0xff888888)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _mapAndSite(Map<Object?, Object?> m) => [
    if (m['map'] is Map)
      Container(
        height: rpx(120),
        margin: EdgeInsets.only(top: rpx(22)),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xffefecf4),
          borderRadius: BorderRadius.circular(rpx(22)),
        ),
        child: CustomPaint(
          painter: RouteMapPainter(m['map']! as Map),
          size: Size.infinite,
        ),
      ),
    if (m['site'] is String)
      Padding(
        padding: EdgeInsets.only(top: rpx(18)),
        child: Text(
          m['site']! as String,
          style: TextStyle(
            fontSize: rpx(28),
            fontWeight: FontWeight.w700,
            color: Pa.text,
          ),
        ),
      ),
  ];

  List<Widget> _record(BuildContext context, Map<Object?, Object?> r) {
    final photos = _strings(r['photos']);
    return [
      ..._mapAndSite(r),
      Padding(
        padding: EdgeInsets.only(top: rpx(18)),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${r['result'] ?? ''}',
                style: TextStyle(
                  fontSize: rpx(24),
                  fontWeight: FontWeight.w600,
                  color: Pa.text,
                ),
              ),
            ),
            if (r['navigate'] case final NodeAction nav)
              _Ghost(text: '导航', onTap: _send(context, nav)),
          ],
        ),
      ),
      if (photos.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(top: rpx(18)),
          child: Row(
            children: [
              for (final p in photos)
                Padding(
                  padding: EdgeInsets.only(right: rpx(14)),
                  child: paPhoto(p, 56),
                ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _depart(BuildContext context, Map<Object?, Object?> d) {
    final notice = d['notice'];
    final late = notice is Map && notice['state'] != 'wait';
    return [
      ..._mapAndSite(d),
      if (notice is Map)
        Container(
          margin: EdgeInsets.only(top: rpx(22)),
          padding: EdgeInsets.fromLTRB(rpx(18), rpx(12), rpx(18), rpx(12)),
          decoration: BoxDecoration(
            color: late ? const Color(0xfffdecec) : const Color(0xfff5f2ff),
            borderRadius: BorderRadius.circular(rpx(14)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: rpx(6), right: rpx(12)),
                child: Text(
                  '●',
                  style: TextStyle(
                    fontSize: rpx(14),
                    color: late ? const Color(0xffc53030) : Pa.primary,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${notice['text']}',
                      style: TextStyle(
                        fontSize: rpx(22),
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                        color: late
                            ? const Color(0xffc53030)
                            : const Color(0xff4a3f8c),
                      ),
                    ),
                    if ('${notice['detail'] ?? ''}'.isNotEmpty)
                      Text(
                        '${notice['detail']}',
                        style: TextStyle(
                          fontSize: rpx(20),
                          fontWeight: FontWeight.w500,
                          color: late
                              ? const Color(0xffb45b5b)
                              : const Color(0xff7a72a8),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      Padding(
        padding: EdgeInsets.only(top: rpx(26)),
        child: IntakeButton(
          text: '确认出发',
          block: true,
          height: rpx(78),
          onPressed: _send(context, d['act']),
        ),
      ),
    ];
  }

  Widget _track(double fraction, Color color, {bool grow = false}) => Container(
    height: rpx(12),
    margin: EdgeInsets.only(top: rpx(18)),
    decoration: BoxDecoration(
      color: const Color(0x14222222),
      borderRadius: BorderRadius.circular(rpx(6)),
    ),
    alignment: grow ? Alignment.centerLeft : Alignment.centerRight,
    child: FractionallySizedBox(
      widthFactor: fraction.clamp(0.02, 1),
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(rpx(6)),
        ),
      ),
    ),
  );

  List<Widget> _evidenceButton(BuildContext context, String label) => [
    Padding(
      padding: EdgeInsets.only(top: rpx(26)),
      child: IntakeButton(
        text: label,
        block: true,
        height: rpx(78),
        onPressed: props.action('submit') == null || _busy(context)
            ? null
            : () => unawaited(_openSheet(context)),
      ),
    ),
  ];

  Future<void> _openSheet(BuildContext context) async {
    final sheet = props.value('evidence');
    final submit = props.action('submit');
    final photos = props.writable('photos');
    final note = props.writable('note');
    if (submit == null) return;
    // 服务端没给抽屉：这一步不收照片，直接提交。
    if (sheet is! Map) return submit();
    final result = await showEvidenceSheet(context, sheet);
    if (result == null || !context.mounted) return;
    photos?.set(result.photos);
    note?.set(result.note);
    await submit();
  }

  List<Widget> _arrive(BuildContext context, Map<Object?, Object?> a) {
    final late = a['late'] == true;
    return [
      Padding(
        padding: EdgeInsets.only(top: rpx(14)),
        child: Text(
          '${a['big']}',
          style: TextStyle(
            fontSize: rpx(26),
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: late ? const Color(0xffa32d2d) : Pa.text,
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.only(top: rpx(8)),
        child: Text(
          '${a['sub']}',
          style: TextStyle(fontSize: rpx(22), color: Color(0xff888888)),
        ),
      ),
      if (a['fraction'] is num)
        _track(
          (a['fraction']! as num).toDouble(),
          late || a['urgent'] == true
              ? const Color(0xffa32d2d)
              : const Color(0xff555555),
        ),
      ..._evidenceButton(context, '${a['label'] ?? '拍照确认到场'}'),
    ];
  }

  List<Widget> _deliver(BuildContext context, Map<Object?, Object?> d) {
    final tone = '${d['tone']}';
    return [
      Padding(
        padding: EdgeInsets.only(top: rpx(14)),
        child: Text(
          '${d['big']}',
          style: TextStyle(
            fontSize: rpx(26),
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: Pa.text,
          ),
        ),
      ),
      if ('${d['sub'] ?? ''}'.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(top: rpx(8)),
          child: Text(
            '${d['sub']}',
            style: TextStyle(
              fontSize: rpx(22),
              color: tone == 'soon'
                  ? const Color(0xffb06a10)
                  : const Color(0xff888888),
            ),
          ),
        ),
      if (d['fraction'] is num) ...[
        _track(
          (d['fraction']! as num).toDouble(),
          tone == 'soon' ? const Color(0xffb06a10) : const Color(0xff222222),
          grow: true,
        ),
        Padding(
          padding: EdgeInsets.only(top: rpx(8)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${d['from']}', style: _ends),
              Text('${d['to']}', style: _ends),
            ],
          ),
        ),
      ],
      ..._evidenceButton(context, '${d['label'] ?? '提交结果'}'),
    ];
  }

  List<Widget> _settle(Map<Object?, Object?> s) => [
    if (s['waitingTitle'] is String)
      Padding(
        padding: EdgeInsets.only(top: rpx(18)),
        child: Text(
          s['waitingTitle']! as String,
          style: TextStyle(fontSize: rpx(24), fontWeight: FontWeight.w600),
        ),
      ),
    Padding(
      padding: EdgeInsets.only(top: rpx(22)),
      child: Text(
        '${s['feeLabel']}',
        style: TextStyle(
          fontSize: rpx(26),
          fontWeight: FontWeight.w600,
          color: Pa.text,
        ),
      ),
    ),
    Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '¥',
            style: TextStyle(fontSize: rpx(30)),
          ),
          TextSpan(text: '${s['amount']}'),
        ],
      ),
      style: TextStyle(
        fontSize: rpx(52),
        fontWeight: FontWeight.w800,
        height: 1.3,
        color: Pa.text,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ),
    if (s['hint'] is String)
      Padding(
        padding: EdgeInsets.only(top: rpx(8)),
        child: Row(
          children: [
            const _Pulse(),
            SizedBox(width: rpx(12)),
            Expanded(
              child: Text(
                s['hint']! as String,
                style: TextStyle(
                  fontSize: rpx(22),
                  height: 1.5,
                  color: Color(0xff888888),
                ),
              ),
            ),
          ],
        ),
      ),
  ];
}

final _ends = TextStyle(fontSize: rpx(20), color: Color(0xffaaaaaa));

/// 「我会接着跟进」前那颗呼吸的蓝点（cv-pulse）。
class _Pulse extends StatefulWidget {
  const _Pulse();
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);
  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 1.0, end: .45).animate(_c),
    child: Container(
      width: rpx(14),
      height: rpx(14),
      decoration: BoxDecoration(
        color: const Color(0xff3b82f6),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(0xff3b82f6).withValues(alpha: .24),
            spreadRadius: 2,
          ),
        ],
      ),
    ),
  );
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }
}

class _Ghost extends StatelessWidget {
  const _Ghost({required this.text, this.onTap});
  final String text;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: rpx(52),
      padding: EdgeInsets.symmetric(horizontal: rpx(26)),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Pa.primary),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: rpx(24),
          fontWeight: FontWeight.w600,
          color: Pa.primary,
        ),
      ),
    ),
  );
}

/// 履约进度（FulfillmentProgressRail.vue）：四个节点，做完的打勾，当前的主色。
class _Rail extends StatelessWidget {
  const _Rail({required this.rail});
  final Map<Object?, Object?> rail;
  @override
  Widget build(BuildContext context) {
    final titles = _strings(rail['titles']);
    final completed = (rail['completed'] as num?)?.toInt() ?? 0;
    final current = (rail['current'] as num?)?.toInt();
    return Container(
      margin: EdgeInsets.symmetric(vertical: rpx(22)),
      padding: EdgeInsets.symmetric(vertical: rpx(18), horizontal: rpx(4)),
      decoration: BoxDecoration(
        color: const Color(0xfff7f6f9),
        borderRadius: BorderRadius.circular(rpx(22)),
      ),
      child: Stack(
        children: [
          // 节点之间的细线：从上一个圆点右边 14 到下一个圆点左边 14（progress-node::before）。
          Positioned.fill(
            child: CustomPaint(painter: _RailLines(titles.length)),
          ),
          Row(
            children: [
              for (final (i, label) in titles.indexed)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: rpx(40),
                        height: rpx(40),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < completed
                              ? const Color(0xff242126)
                              : i == current
                              ? Pa.primary
                              : const Color(0xffebe8ef),
                        ),
                        child: Text(
                          i < completed ? '✓' : '${i + 1}',
                          style: TextStyle(
                            fontSize: rpx(20),
                            height: 1,
                            color: i < completed || i == current
                                ? Colors.white
                                : const Color(0xff68636e),
                          ),
                        ),
                      ),
                      SizedBox(height: rpx(10)),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: rpx(20),
                          fontWeight: i == current
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: i == current
                              ? Pa.primary8
                              : i < completed
                              ? const Color(0xff29262e)
                              : const Color(0xff68636e),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RailLines extends CustomPainter {
  _RailLines(this.count);
  final int count;
  @override
  void paint(Canvas canvas, Size size) {
    if (count < 2) return;
    final step = size.width / count;
    final paint = Paint()
      ..color = const Color(0xffdbd6e3)
      ..strokeWidth = 1;
    for (var i = 1; i < count; i++) {
      final from = step * (i - 1) + step / 2 + 14;
      final to = step * i + step / 2 - 14;
      canvas.drawLine(Offset(from, 10.5), Offset(to, 10.5), paint);
    }
  }

  @override
  bool shouldRepaint(_RailLines old) => old.count != count;
}

/// 卡上的清单（CardNotes.vue）：浅紫底、编号圆点，关键词加粗。
class _Notes extends StatelessWidget {
  const _Notes({required this.notes});
  final Map<Object?, Object?> notes;
  @override
  Widget build(BuildContext context) {
    final items = [
      for (final i in notes['items'] as List? ?? const []) ?i as Map?,
    ];
    return Container(
      margin: EdgeInsets.only(bottom: rpx(22)),
      padding: EdgeInsets.all(rpx(26)),
      decoration: BoxDecoration(
        color: Pa.primary1,
        borderRadius: BorderRadius.circular(rpx(26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: rpx(16)),
            child: Text(
              '${notes['title']}',
              style: TextStyle(
                fontSize: rpx(26),
                fontWeight: FontWeight.w700,
                height: 1.4,
                color: Pa.primary8,
              ),
            ),
          ),
          for (final (n, item) in items.indexed)
            Padding(
              padding: EdgeInsets.only(top: n == 0 ? 0 : rpx(16)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: rpx(38),
                    height: rpx(38),
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Pa.primary2,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${n + 1}',
                      style: TextStyle(
                        fontSize: rpx(20),
                        fontWeight: FontWeight.w700,
                        color: Pa.primary8,
                      ),
                    ),
                  ),
                  SizedBox(width: rpx(16)),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontSize: rpx(22),
                          height: 1.65,
                          color: Color(0xff22212a),
                        ),
                        children: _bold(
                          '${item['text']}',
                          _strings(item['strong']),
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

  /// 把关键词切出来加粗（CardNotes.vue 的 boldParts）。
  static List<TextSpan> _bold(String text, List<String> strong) {
    final keys = strong.where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) return [TextSpan(text: text)];
    final pattern = RegExp(keys.map(RegExp.escape).join('|'));
    final out = <TextSpan>[];
    var at = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start)));
      out.add(
        TextSpan(
          text: m[0],
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
      at = m.end;
    }
    if (at < text.length) out.add(TextSpan(text: text.substring(at)));
    return out;
  }
}

/// 出发卡上的路线示意（routeMap.ts 生成的那张图，服务端拆成坐标）：按 340×72 等比铺满裁切。
class RouteMapPainter extends CustomPainter {
  RouteMapPainter(this.map);
  final Map<Object?, Object?> map;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 340.0, h = 72.0;
    final scale = size.width / w > size.height / h
        ? size.width / w
        : size.height / h;
    canvas.save();
    canvas.translate(
      (size.width - w * scale) / 2,
      (size.height - h * scale) / 2,
    );
    canvas.scale(scale);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xffefecf4),
    );
    // 河
    canvas.drawPath(
      Path()
        ..moveTo(w - 70, h)
        ..cubicTo(w - 60, 50, w - 20, 46, w, 30)
        ..lineTo(w, h)
        ..close(),
      Paint()..color = const Color(0xffdbe7f5),
    );
    if (map['park'] case [
      final num x,
      final num y,
      final num pw,
      final num ph,
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x.toDouble(),
            y.toDouble(),
            pw.toDouble(),
            ph.toDouble(),
          ),
          Radius.circular(rpx(8)),
        ),
        Paint()..color = const Color(0xffdfeedd),
      );
    }
    final road = Paint()..color = Colors.white;
    for (final r in map['roads'] as List? ?? const []) {
      if (r case [
        final num x1,
        final num y1,
        final num x2,
        final num y2,
        final num sw,
      ]) {
        canvas.drawLine(
          Offset(x1.toDouble(), y1.toDouble()),
          Offset(x2.toDouble(), y2.toDouble()),
          road..strokeWidth = sw.toDouble(),
        );
      }
    }
    final points = [
      for (final p in map['route'] as List? ?? const [])
        if (p case [final num x, final num y])
          Offset(x.toDouble(), y.toDouble()),
    ];
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        path,
        stroke
          ..color = Colors.white
          ..strokeWidth = 7,
      );
      canvas.drawPath(
        path,
        stroke
          ..color = const Color(0xff7c5ce0)
          ..strokeWidth = 3.5,
      );
    }
    if (map['me'] case [final num x, final num y]) {
      final c = Offset(x.toDouble(), y.toDouble());
      canvas.drawCircle(c, 8, Paint()..color = const Color(0x24222222));
      canvas.drawCircle(c, 4.5, Paint()..color = const Color(0xff222222));
      canvas.drawCircle(
        c,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white,
      );
    }
    if (map['pin'] case [final num px0, final num py0]) {
      final px = px0.toDouble(), py = py0.toDouble();
      final pin = Path()
        ..moveTo(px, py + 1)
        ..cubicTo(px - 2, py - 4, px - 7, py - 7, px - 7, py - 12)
        ..arcToPoint(Offset(px + 7, py - 12), radius: Radius.circular(rpx(14)))
        ..cubicTo(px + 7, py - 7, px + 2, py - 4, px, py + 1)
        ..close();
      canvas.drawPath(pin, Paint()..color = const Color(0xffa855d6));
      canvas.drawPath(
        pin,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white,
      );
      canvas.drawCircle(
        Offset(px, py - 12),
        2.6,
        Paint()..color = Colors.white,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RouteMapPainter old) => old.map != map;
}

/* ---------------- 小时保 ---------------- */

class HourlyPolicyCard extends StatelessWidget {
  const HourlyPolicyCard({super.key, required this.props});
  final ComponentProps props;
  @override
  Widget build(BuildContext context) => Semantics(
    button: props.action('open') != null,
    label: props.action('open') == null ? null : '小时保正在给你提供保障，查看保险详情',
    child: GestureDetector(
      onTap: _send(context, props.action('open')),
      child: Container(
        padding: EdgeInsets.all(rpx(30)),
        decoration: BoxDecoration(
          color: Pa.card,
          borderRadius: BorderRadius.circular(rpx(38)),
        ),
        child: Row(
          children: [
            Container(
              width: rpx(68),
              height: rpx(68),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Pa.primary1,
                borderRadius: BorderRadius.circular(rpx(18)),
              ),
              child: PaIcon(
                Icons.verified_user,
                size: rpx(40),
                color: Pa.primary,
              ),
            ),
            SizedBox(width: rpx(18)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    props.string('title') ?? '',
                    style: TextStyle(
                      fontSize: rpx(30),
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: Pa.text,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: rpx(8)),
                    child: Text(
                      props.string('period') ?? '',
                      style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                    ),
                  ),
                ],
              ),
            ),
            if (props.action('open') != null)
              PaIcon(Icons.chevron_right, size: rpx(30), color: Pa.secondary),
          ],
        ),
      ),
    ),
  );
}

/* ---------------- 照片抽屉 ---------------- */

typedef Evidence = ({List<String> photos, String note});

/// 选照片的实现：H5 打开浏览器选图；测试里换成假的（返回固定的照片）。
Future<List<String>> Function({required int max}) photoPicker = pickPhotos;

/// 到场确认 / 交付结果（FulfillmentEvidenceSheet.vue）：行程单、照片（拍照 / 相册）、备注、提交。
Future<Evidence?> showEvidenceSheet(
  BuildContext context,
  Map<Object?, Object?> sheet,
) => showModalBottomSheet<Evidence>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: Colors.black54,
  backgroundColor: Pa.card,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(38))),
  ),
  builder: (_) => _EvidenceSheet(sheet: sheet),
);

class _EvidenceSheet extends StatefulWidget {
  const _EvidenceSheet({required this.sheet});
  final Map<Object?, Object?> sheet;
  @override
  State<_EvidenceSheet> createState() => _EvidenceSheetState();
}

class _EvidenceSheetState extends State<_EvidenceSheet> {
  final _photos = <String>[];
  final _note = TextEditingController();
  var _picking = false;
  String? _error;

  Map<Object?, Object?> get s => widget.sheet;
  int get _limit => (s['limit'] as num?)?.toInt() ?? 6;
  bool get _required => s['required'] != false;

  Future<void> _pick() async {
    if (_picking || _photos.length >= _limit) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final picked = await photoPicker(max: _limit - _photos.length);
      _photos.addAll(picked);
    } on PhotoPickFailure catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _submit() {
    if (_required && _photos.isEmpty) {
      setState(() => _error = '请至少添加 1 张照片。');
      return;
    }
    Navigator.of(context)
        .pop((photos: List.of(_photos), note: _note.text.trim()));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = s['focus'] == 'start';
    final label = TextStyle(fontSize: rpx(20), color: Pa.muted);
    Widget clock(String title, String? value, bool on) => Column(
      crossAxisAlignment: title == '开始'
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(title, style: label),
        Text(
          value ?? '',
          style: TextStyle(
            fontSize: rpx(38),
            fontWeight: FontWeight.w700,
            color: on ? Pa.primary : Pa.text,
          ),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(rpx(38), rpx(14), rpx(38), rpx(38)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: rpx(68),
                height: rpx(8),
                margin: EdgeInsets.only(bottom: rpx(22)),
                decoration: BoxDecoration(
                  color: Pa.divider,
                  borderRadius: BorderRadius.circular(rpx(4)),
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s['title']}',
                        style: TextStyle(
                          fontSize: rpx(34),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: rpx(8)),
                        child: Text(
                          '${s['subtitle']}',
                          style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: PaIcon(Icons.close, size: rpx(34)),
                  tooltip: '关闭',
                ),
              ],
            ),
            Container(
              margin: EdgeInsets.only(top: rpx(26)),
              padding: EdgeInsets.all(rpx(26)),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xffececec)),
                borderRadius: BorderRadius.circular(rpx(30)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${s['task']}',
                          style: TextStyle(
                            fontSize: rpx(28),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (s['date'] is String)
                        Text('${s['date']}', style: label),
                    ],
                  ),
                  if (s['start'] is String)
                    Padding(
                      padding: EdgeInsets.only(top: rpx(18)),
                      child: Row(
                        children: [
                          clock('开始', s['start'] as String?, start),
                          Expanded(
                            child: Column(
                              children: [
                                Text('${s['duration']}', style: label),
                                const Divider(indent: 12, endIndent: 12),
                              ],
                            ),
                          ),
                          clock('结束', s['end'] as String?, !start),
                        ],
                      ),
                    )
                  else
                    Text('${s['taskTime'] ?? ''}', style: label),
                  Padding(
                    padding: EdgeInsets.only(top: rpx(18)),
                    child: Row(
                      children: [
                        PaIcon(
                          Icons.location_on_outlined,
                          size: rpx(26),
                          color: Pa.secondary,
                        ),
                        SizedBox(width: rpx(8)),
                        Expanded(
                          child: Text(
                            '${s['location']}',
                            style: TextStyle(
                              fontSize: rpx(22),
                              color: Pa.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: rpx(30)),
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: '${s['photoHeading']} ',
                      style: TextStyle(
                        fontSize: rpx(26),
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: _required ? '必填' : '选填',
                          style: TextStyle(
                            fontSize: rpx(22),
                            fontWeight: FontWeight.w400,
                            color: _required
                                ? const Color(0xffd92d20)
                                : Pa.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Text('${_photos.length}/$_limit', style: label),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(top: rpx(8)),
              child: Text(
                '${s['help']}',
                style: TextStyle(fontSize: rpx(22), color: Pa.muted),
              ),
            ),
            SizedBox(height: rpx(18)),
            Wrap(
              spacing: rpx(14),
              runSpacing: rpx(14),
              children: [
                for (final (i, p) in _photos.indexed)
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      paPhoto(p, rpx(142)),
                      Positioned(
                        top: rpx(10),
                        right: rpx(10),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _photos.removeAt(i)),
                          child: Semantics(
                            button: true,
                            label: '删除照片 ${i + 1}',
                            child: Container(
                              width: rpx(38),
                              height: rpx(38),
                              decoration: const BoxDecoration(
                                color: Color(0x99000000),
                                shape: BoxShape.circle,
                              ),
                              child: PaIcon(
                                Icons.close,
                                size: rpx(22),
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                if (_photos.length < _limit)
                  Semantics(
                    button: true,
                    label: '添加照片',
                    child: GestureDetector(
                      onTap: () => unawaited(_pick()),
                      child: Container(
                        width: rpx(142),
                        height: rpx(142),
                        decoration: BoxDecoration(
                          color: Pa.surface,
                          borderRadius: BorderRadius.circular(rpx(14)),
                          border: Border.all(color: Pa.divider),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            PaIcon(
                              _picking
                                  ? Icons.schedule
                                  : Icons.photo_camera_outlined,
                              size: rpx(44),
                              color: Pa.secondary,
                            ),
                            Text(
                              _picking ? '正在处理…' : '添加照片',
                              style: TextStyle(
                                fontSize: rpx(20),
                                color: Pa.secondary,
                              ),
                            ),
                            Text(
                              '拍照 / 相册',
                              style: TextStyle(
                                fontSize: rpx(18),
                                color: Pa.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: rpx(30)),
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: '${s['noteHeading']} ',
                      style: TextStyle(
                        fontSize: rpx(26),
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: '选填',
                          style: TextStyle(
                            fontSize: rpx(22),
                            fontWeight: FontWeight.w400,
                            color: Pa.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: _note,
                  builder: (_, _) =>
                      Text('${_note.text.length}/300', style: label),
                ),
              ],
            ),
            SizedBox(height: rpx(14)),
            TextField(
              controller: _note,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: '${s['notePlaceholder']}',
                hintStyle: TextStyle(fontSize: rpx(24), color: Pa.disabled),
                counterText: '',
                filled: true,
                fillColor: Pa.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(rpx(22)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: EdgeInsets.only(top: rpx(14)),
                child: Text(
                  _error!,
                  style: TextStyle(fontSize: rpx(22), color: Color(0xffd92d20)),
                ),
              ),
            SizedBox(height: rpx(30)),
            IntakeButton(
              text: '${s['submitLabel']}',
              block: true,
              height: rpx(78),
              onPressed: _picking || (_required && _photos.isEmpty)
                  ? null
                  : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
