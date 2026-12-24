import 'dart:async';
import 'dart:math' as math;

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/rpx.dart';
import '../card_style.dart';
import '../pa_catalog.dart' show CardScope;

/// S4 首单到账的卡（zhuanle/v1：PaidReceipt、CreditGain），卡面按 原设计稿 FulfillmentFlow.vue 的
/// flow-receipt 和 AssetCards.vue 的信用分卡。金额、时间、分数和每一项加分都由服务端算好。

VoidCallback? _send(BuildContext context, Object? action) =>
    action is! NodeAction || CardScope.maybeBusy(context)
    ? null
    : () => unawaited(action());

/* ---------------- 到账卡 ---------------- */

class PaidReceiptCard extends StatelessWidget {
  const PaidReceiptCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final label = props.string('actionLabel');
    return ClipRRect(
      borderRadius: BorderRadius.circular(rpx(38)),
      child: ColoredBox(
        color: Pa.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(rpx(30), rpx(44), rpx(30), rpx(38)),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xfffff6e8), Color(0xfffdeeee)],
                ),
              ),
              child: Column(
                children: [
                  Text('🎉', style: TextStyle(fontSize: rpx(64))),
                  SizedBox(height: rpx(18)),
                  Text(
                    props.string('title') ?? '',
                    style: TextStyle(
                      fontSize: rpx(42),
                      fontWeight: FontWeight.w700,
                      color: Pa.text,
                    ),
                  ),
                  SizedBox(height: rpx(18)),
                  Text(
                    props.string('label') ?? '',
                    style: TextStyle(fontSize: rpx(24), color: Pa.muted),
                  ),
                  SizedBox(height: rpx(4)),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '¥ ',
                          style: TextStyle(fontSize: rpx(42)),
                        ),
                        TextSpan(text: props.string('amount') ?? ''),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: rpx(86),
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      color: Pa.primary,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(rpx(30), rpx(38), rpx(30), rpx(44)),
              child: Column(
                children: [
                  Text(
                    props.string('task') ?? '',
                    style: TextStyle(
                      fontSize: rpx(28),
                      fontWeight: FontWeight.w700,
                      color: Pa.text,
                    ),
                  ),
                  SizedBox(height: rpx(12)),
                  Text(
                    props.string('time') ?? '',
                    style: TextStyle(fontSize: rpx(24), color: Pa.muted),
                  ),
                  if (label != null) ...[
                    SizedBox(height: rpx(30)),
                    Semantics(
                      button: true,
                      child: GestureDetector(
                        onTap: _send(context, props.action('action')),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: rpx(42),
                            vertical: rpx(20),
                          ),
                          decoration: BoxDecoration(
                            color: Pa.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: rpx(28),
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- 信用分卡 ---------------- */

class CreditGainCard extends StatelessWidget {
  const CreditGainCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final score = props.value('score');
    final max = props.value('maxScore');
    final before = props.value('before');
    final gain = props.string('gain');
    final rows = [
      for (final r in props.value('rows') as List? ?? const [])
        if (r is Map) r.cast<String, Object?>(),
    ];
    final lead = props
        .string('lead')
        ?.replaceFirst('完成实名、提交有效证书并通过审核、正常完成任务、获得五星好评，都能积攒信用分。', '')
        .trim();
    return ClipRRect(
      borderRadius: BorderRadius.circular(rpx(38)),
      child: ColoredBox(
        color: Pa.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(rpx(30), rpx(24), rpx(30), rpx(34)),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xffedf8f1), Color(0xffdcefe8)],
                ),
              ),
              child: Column(
                children: [
                  Image.asset(
                    'assets/credit/credit-hex-logo.png',
                    width: rpx(116),
                    height: rpx(116),
                    excludeFromSemantics: true,
                  ),
                  Text(
                    props.string('title') ?? '',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: rpx(34),
                      fontWeight: FontWeight.w700,
                      color: _creditInk,
                    ),
                  ),
                  if (score is num && max is num && max > 0) ...[
                    SizedBox(height: rpx(24)),
                    Row(
                      children: [
                        if (gain != null) ...[
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '本次新增',
                                  style: TextStyle(
                                    fontSize: rpx(22),
                                    color: _creditMuted,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(text: gain),
                                        TextSpan(
                                          text: ' 分',
                                          style: TextStyle(fontSize: rpx(28)),
                                        ),
                                      ],
                                    ),
                                    style: TextStyle(
                                      fontSize: rpx(86),
                                      height: 1.18,
                                      fontWeight: FontWeight.w800,
                                      color: _creditGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: rpx(15)),
                        ],
                        Expanded(
                          child: Center(
                            child: _CreditScore(
                              score: score,
                              max: max,
                              before: before is num ? before : score,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if ((lead != null && lead.isNotEmpty) || rows.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  rpx(30),
                  rpx(24),
                  rpx(30),
                  rpx(19),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (lead != null && lead.isNotEmpty)
                      Text(
                        lead,
                        style: TextStyle(
                          fontSize: rpx(22),
                          height: 1.45,
                          color: _creditMuted,
                        ),
                      ),
                    if (rows.isNotEmpty) ...[
                      if (lead != null && lead.isNotEmpty)
                        SizedBox(height: rpx(22)),
                      Text(
                        props.string('rowsTitle') ?? '',
                        style: TextStyle(
                          fontSize: rpx(24),
                          fontWeight: FontWeight.w700,
                          color: Pa.text,
                        ),
                      ),
                      SizedBox(height: rpx(6)),
                      for (final (index, row) in rows.indexed) ...[
                        if (index > 0)
                          const Divider(height: 1, color: Color(0xffe7eeea)),
                        _CreditDetailRow(row: row),
                      ],
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

const _creditGreen = Color(0xff18765f);
const _creditInk = Color(0xff164e41);
const _creditMuted = Color(0xff596962);

class _CreditScore extends StatelessWidget {
  const _CreditScore({
    required this.score,
    required this.max,
    required this.before,
  });

  final num score, max, before;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: rpx(180),
    child: CustomPaint(
      painter: _CreditRing(prior: before / max, current: score / max),
      child: Center(
        child: Container(
          width: rpx(154),
          height: rpx(154),
          decoration: const BoxDecoration(
            color: Color(0xfffafffc),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${score.round()}',
                  style: TextStyle(
                    fontSize: rpx(54),
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                    color: _creditInk,
                  ),
                ),
                Text(
                  '信用分 / ${max.round()}',
                  style: TextStyle(fontSize: rpx(19), color: _creditMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _CreditDetailRow extends StatelessWidget {
  const _CreditDetailRow({required this.row});

  final Map<String, Object?> row;

  @override
  Widget build(BuildContext context) {
    final label = '${row['label'] ?? ''}';
    const taskLabel = '正常完成任务';
    const taskPrefix = '$taskLabel · ';
    final isTask = label.startsWith(taskPrefix);
    final stars = row['stars'];
    final rating = row['rating'];
    return Padding(
      padding: EdgeInsets.symmetric(vertical: rpx(17)),
      child: Row(
        children: [
          _CreditIcon(
            stars is num ? Icons.star_outline : Icons.description_outlined,
            rating: stars is num,
          ),
          SizedBox(width: rpx(17)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isTask ? taskLabel : label,
                  style: TextStyle(fontSize: rpx(24), color: Pa.text),
                ),
                if (isTask)
                  Text(
                    label.substring(taskPrefix.length),
                    style: TextStyle(fontSize: rpx(20), color: Pa.secondary),
                  ),
                if (stars is num)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '★' * stars.round(),
                          style: const TextStyle(color: Color(0xff9b580d)),
                        ),
                        if (rating != null) TextSpan(text: ' $rating'),
                      ],
                    ),
                    style: TextStyle(fontSize: rpx(20), color: Pa.secondary),
                  ),
              ],
            ),
          ),
          SizedBox(width: rpx(17)),
          Text(
            '${row['points'] ?? ''}',
            style: TextStyle(
              fontSize: rpx(24),
              fontWeight: FontWeight.w700,
              color: _creditGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreditIcon extends StatelessWidget {
  const _CreditIcon(this.icon, {this.rating = false});

  final IconData icon;
  final bool rating;

  @override
  Widget build(BuildContext context) => Container(
    width: rpx(52),
    height: rpx(52),
    decoration: BoxDecoration(
      color: rating ? const Color(0xfffbf0e0) : const Color(0xffeaf5ee),
      borderRadius: BorderRadius.circular(rpx(17)),
    ),
    alignment: Alignment.center,
    child: Icon(
      icon,
      size: rpx(28),
      color: rating ? const Color(0xff9b580d) : _creditGreen,
    ),
  );
}

/// 信用分环：浅绿表示原有分数，深绿表示本次加分。
class _CreditRing extends CustomPainter {
  _CreditRing({required this.prior, required this.current});
  final double prior, current;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const start = -math.pi / 2;
    final a = prior.clamp(0.0, 1.0), b = current.clamp(0.0, 1.0);
    canvas.drawArc(arc, 0, math.pi * 2, false, p(const Color(0xffcde4da)));
    canvas.drawArc(
      arc,
      start,
      math.pi * 2 * a,
      false,
      p(const Color(0xff95cbb7)),
    );
    canvas.drawArc(
      arc,
      start + math.pi * 2 * a,
      math.pi * 2 * (b - a),
      false,
      p(_creditGreen),
    );
  }

  @override
  bool shouldRepaint(_CreditRing old) =>
      old.prior != prior || old.current != current;
}
