/// 履约出发卡：首单确认后按真实订单渲染「出发准备 / 到场确认」。
///
/// 数据、节点状态、准备事项、路线坐标都来自 Agent 服务 的 DepartCard 组件；
/// 卡片只负责展示 + 把「我出发了 / 拍照确认到场」这一次动作交回服务端。
/// 来源：原设计稿/src/components/FulfillmentFlow/FulfillmentFlow.vue @ 913e355。
library;

import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';

class DepartStep {
  const DepartStep({required this.label, required this.state});
  final String label;

  /// done / current / future
  final String state;
}

class DepartCard extends StatelessWidget {
  const DepartCard({
    super.key,
    required this.orderId,
    required this.title,
    required this.status,
    required this.subtitle,
    required this.stage,
    required this.steps,
    required this.noteTitle,
    required this.noteItems,
    required this.address,
    this.actionLabel,
    this.tips = const [],
    this.tipSource = 'rule',
    this.date,
    this.start,
    this.end,
    this.pay,
    this.store,
    this.lat,
    this.lng,
    this.distanceKm,
    this.transitMinutes,
    this.departHint,
    this.departSub,
    this.onAction,
    this.onOpenDetail,
    this.enabled = true,
  });

  final String orderId, title, status, subtitle, stage, noteTitle, address;
  final String? actionLabel;

  /// 该阶段的 AI 提醒（tipSource=llm）或规则提醒（rule）。
  final List<String> tips;
  final String tipSource;
  final List<DepartStep> steps;
  final List<String> noteItems;
  final String? date, start, end, store, departHint, departSub;
  final double? pay, lat, lng, distanceKm;
  final int? transitMinutes;
  final VoidCallback? onAction;
  final VoidCallback? onOpenDetail;
  final bool enabled;

  bool get _isPrepare => stage == 'prepare';

  String get _mapUrl {
    final query = Uri(
      queryParameters: {
        'lat': lat?.toString() ?? '',
        'lng': lng?.toString() ?? '',
        'store': store ?? '',
        'address': address,
      },
    ).query;
    return '/staticmap?$query';
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(30)),
    ),
    padding: EdgeInsets.fromLTRB(rpx(30), rpx(34), rpx(30), rpx(26)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: rpx(37),
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
            ),
            SizedBox(width: rpx(15)),
            if (status.isNotEmpty) _StatusTag(status: status),
          ],
        ),
        if (subtitle.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: rpx(7)),
            child: Text(
              subtitle,
              style: TextStyle(fontSize: rpx(26), color: Pa.secondary),
            ),
          ),
        SizedBox(height: rpx(26)),
        _StepRail(steps: steps),
        if (noteTitle.isNotEmpty) ...[
          SizedBox(height: rpx(26)),
          _NoteBlock(title: noteTitle, items: noteItems),
        ],
        if (tips.isNotEmpty) ...[
          SizedBox(height: rpx(22)),
          _TipsBlock(tips: tips, source: tipSource),
        ],
        if (_isPrepare && lat != null && lng != null) ...[
          SizedBox(height: rpx(26)),
          ClipRRect(
            borderRadius: BorderRadius.circular(rpx(22)),
            child: SizedBox(
              height: rpx(220),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    _mapUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) =>
                        const _MapFallback(),
                  ),
                  Positioned(
                    right: rpx(34),
                    top: rpx(15),
                    child: Icon(
                      Icons.location_on,
                      size: rpx(41),
                      color: Pa.primary,
                    ),
                  ),
                  Positioned(
                    left: rpx(41),
                    bottom: rpx(37),
                    child: _StartDot(),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (address.isNotEmpty) ...[
          SizedBox(height: rpx(22)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: rpx(6)),
                child: Icon(
                  Icons.location_on_outlined,
                  size: rpx(28),
                  color: Pa.primary,
                ),
              ),
              SizedBox(width: rpx(9)),
              Expanded(
                child: Text(
                  address,
                  style: TextStyle(
                    fontSize: rpx(30),
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: Pa.text,
                  ),
                ),
              ),
            ],
          ),
        ],
        if ((departHint ?? '').isNotEmpty || (departSub ?? '').isNotEmpty) ...[
          SizedBox(height: rpx(22)),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: rpx(22),
              vertical: rpx(19),
            ),
            decoration: BoxDecoration(
              color: Pa.primary1,
              borderRadius: BorderRadius.circular(rpx(19)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: rpx(9)),
                  child: SizedBox(
                    width: rpx(13),
                    height: rpx(13),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Pa.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: rpx(15)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((departHint ?? '').isNotEmpty)
                        Text(
                          departHint!,
                          style: TextStyle(
                            fontSize: rpx(26),
                            fontWeight: FontWeight.w600,
                            color: Pa.primary8,
                          ),
                        ),
                      if ((departSub ?? '').isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(top: rpx(4)),
                          child: Text(
                            departSub!,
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
        ],
        if ((actionLabel ?? '').isNotEmpty) ...[
          SizedBox(height: rpx(30)),
          PaButton(
            key: const ValueKey('depart-card-action'),
            label: actionLabel!,
            height: rpx(86),
            onPressed: enabled ? onAction : null,
          ),
        ],
        SizedBox(height: rpx(19)),
        const Divider(height: 1, color: Pa.divider),
        Align(
          alignment: Alignment.centerRight,
          child: GestureDetector(
            key: const ValueKey('depart-card-detail'),
            behavior: HitTestBehavior.opaque,
            onTap: onOpenDetail,
            child: Padding(
              padding: EdgeInsets.only(top: rpx(15), left: rpx(15)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '查看详情',
                    style: TextStyle(
                      fontSize: rpx(24),
                      fontWeight: FontWeight.w500,
                      color: Pa.primary,
                    ),
                  ),
                  Text(
                    ' ›',
                    style: TextStyle(
                      fontSize: rpx(28),
                      height: 1,
                      color: Pa.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: rpx(19), vertical: rpx(9)),
    decoration: BoxDecoration(
      color: Pa.surface,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule, size: rpx(24), color: Pa.secondary),
        SizedBox(width: rpx(6)),
        Text(
          status,
          style: TextStyle(
            fontSize: rpx(22),
            fontWeight: FontWeight.w600,
            color: Pa.secondary,
          ),
        ),
      ],
    ),
  );
}

/// 四节点：出发准备 / 到场确认 / 结果交付 / 费用结算。
class _StepRail extends StatelessWidget {
  const _StepRail({required this.steps});
  final List<DepartStep> steps;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: rpx(15), vertical: rpx(19)),
    decoration: BoxDecoration(
      color: Pa.surface,
      borderRadius: BorderRadius.circular(rpx(22)),
    ),
    child: Row(
      children: [
        for (var index = 0; index < steps.length; index++) ...[
          if (index > 0)
            Expanded(
              child: Container(
                height: rpx(3),
                margin: EdgeInsets.only(bottom: rpx(34)),
                color: steps[index].state == 'future'
                    ? Pa.border
                    : const Color(0xff3d3d3d),
              ),
            ),
          _Step(step: steps[index], index: index),
        ],
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.step, required this.index});
  final DepartStep step;
  final int index;

  @override
  Widget build(BuildContext context) {
    final done = step.state == 'done';
    final current = step.state == 'current';
    final active = done || current;
    return SizedBox(
      width: rpx(116),
      child: Column(
        children: [
          Container(
            width: rpx(49),
            height: rpx(49),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: done
                  ? const Color(0xff2f2f2f)
                  : current
                  ? Pa.primary
                  : Pa.primary3,
              shape: BoxShape.circle,
            ),
            child: done
                ? Icon(Icons.check, size: rpx(26), color: Colors.white)
                : Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: rpx(22),
                      fontWeight: FontWeight.w700,
                      color: current ? Colors.white : const Color(0xff7a6bb0),
                    ),
                  ),
          ),
          SizedBox(height: rpx(7)),
          Text(
            step.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: rpx(22),
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: active ? Pa.primary8 : Pa.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// 「出发前准备好」浅紫块：带编号的准备事项。
class _NoteBlock extends StatelessWidget {
  const _NoteBlock({required this.title, required this.items});
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(rpx(26), rpx(22), rpx(26), rpx(22)),
    decoration: BoxDecoration(
      color: const Color(0xfff2ecff),
      borderRadius: BorderRadius.circular(rpx(22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: rpx(28),
            fontWeight: FontWeight.w700,
            color: Pa.primary8,
          ),
        ),
        SizedBox(height: rpx(15)),
        for (var index = 0; index < items.length; index++)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : rpx(15)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: rpx(35),
                  height: rpx(35),
                  margin: EdgeInsets.only(top: rpx(2)),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xffe2d7ff),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: rpx(21),
                      fontWeight: FontWeight.w700,
                      color: Pa.primary,
                    ),
                  ),
                ),
                SizedBox(width: rpx(15)),
                Expanded(
                  child: Text(
                    items[index],
                    style: TextStyle(
                      fontSize: rpx(24),
                      height: 1.65,
                      color: Pa.text,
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

/// 该阶段的 AI / 规则提醒：阶段切换后卡片会换成新阶段的提醒。
class _TipsBlock extends StatelessWidget {
  const _TipsBlock({required this.tips, required this.source});
  final List<String> tips;
  final String source;

  bool get _fromModel => source == 'llm';

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('depart-card-tips'),
    padding: EdgeInsets.fromLTRB(rpx(26), rpx(22), rpx(26), rpx(22)),
    decoration: BoxDecoration(
      color: const Color(0xffeef7ff),
      borderRadius: BorderRadius.circular(rpx(22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _fromModel ? Icons.auto_awesome : Icons.notifications_none,
              size: rpx(28),
              color: const Color(0xff2563a8),
            ),
            SizedBox(width: rpx(9)),
            Text(
              _fromModel ? 'AI 提醒' : '履约提醒',
              style: TextStyle(
                fontSize: rpx(24),
                fontWeight: FontWeight.w700,
                color: Color(0xff2563a8),
              ),
            ),
          ],
        ),
        SizedBox(height: rpx(11)),
        for (var index = 0; index < tips.length; index++)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : rpx(9)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: rpx(11)),
                  child: SizedBox(
                    width: rpx(7),
                    height: rpx(7),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xff2563a8),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: rpx(13)),
                Expanded(
                  child: Text(
                    tips[index],
                    style: TextStyle(
                      fontSize: rpx(24),
                      height: 1.6,
                      color: Color(0xff1f3b57),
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

class _MapFallback extends StatelessWidget {
  const _MapFallback();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xffeef1f7), Color(0xffe4ecf8)],
      ),
    ),
  );
}

class _StartDot extends StatelessWidget {
  const _StartDot();

  @override
  Widget build(BuildContext context) => Container(
    width: rpx(22),
    height: rpx(22),
    decoration: BoxDecoration(
      color: const Color(0xff2f2f2f),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: rpx(4)),
    ),
  );
}
