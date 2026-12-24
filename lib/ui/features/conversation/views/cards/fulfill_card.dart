import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';

/// 履约卡：对齐旧 App FulfillSkillCard 的字段和布局。
/// 标题 + 状态、时间 + 金额、地图叠门店卡、距离/公交、履约四节点、查看详情。
class FulfillCard extends StatelessWidget {
  const FulfillCard({
    super.key,
    required this.title,
    required this.status,
    required this.when,
    required this.place,
    required this.amount,
    this.note,
    this.orderId,
    this.store,
    this.address,
    this.distanceKm,
    this.transitMinutes,
    this.steps = const [],
    this.lat,
    this.lng,
  });

  final String title, status, when, place, amount;
  final String? note, orderId, store, address;
  final double? distanceKm;
  final int? transitMinutes;
  final List<
    ({
      String label,
      String at,
      bool done,
      bool active,
      String desc,
      String? cta,
    })
  >
  steps;
  final double? lat, lng;

  String get _mapUrl {
    final query = Uri(
      queryParameters: {
        'lat': '$lat',
        'lng': '$lng',
        'store': store ?? '',
        'address': address ?? '',
      },
    ).query;
    return '/staticmap?$query';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.only(top: rpx(34), bottom: rpx(26)),
    decoration: BoxDecoration(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(30)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: rpx(30)),
          child: Row(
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
              if (status.isNotEmpty)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: rpx(19),
                    vertical: rpx(9),
                  ),
                  decoration: BoxDecoration(
                    color: Pa.primary1,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: rpx(22),
                      fontWeight: FontWeight.w600,
                      color: Pa.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(30), rpx(19), rpx(30), 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  when,
                  style: TextStyle(fontSize: rpx(28), color: Pa.secondary),
                ),
              ),
              Text(
                amount,
                style: TextStyle(
                  fontSize: rpx(49),
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(30), rpx(22), rpx(30), 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(rpx(22)),
            child: SizedBox(
              height: rpx(280),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (lat != null && lng != null)
                    Image.network(
                      _mapUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) =>
                          const ColoredBox(color: Color(0xfff1f0f6)),
                    )
                  else
                    const ColoredBox(color: Color(0xfff1f0f6)),
                  Positioned(
                    left: rpx(19),
                    right: rpx(19),
                    bottom: rpx(19),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: rpx(22),
                        vertical: rpx(17),
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(rpx(19)),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x1a000000),
                            blurRadius: rpx(15),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            store ?? place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: rpx(26),
                              fontWeight: FontWeight.w600,
                              color: Pa.text,
                            ),
                          ),
                          if ((address ?? place).isNotEmpty)
                            Text(
                              address ?? place,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: rpx(21),
                                color: Pa.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(30), rpx(19), rpx(30), 0),
          child: Text(
            [
              if (distanceKm != null)
                '距我约 ${distanceKm!.toStringAsFixed(1)} km',
              if (transitMinutes != null) '公交预计 $transitMinutes 分钟',
            ].join(' · '),
            style: TextStyle(fontSize: rpx(22), color: Pa.muted),
          ),
        ),
        for (final step in steps)
          Padding(
            padding: EdgeInsets.fromLTRB(rpx(30), rpx(22), rpx(30), 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: rpx(4)),
                  child: Icon(
                    step.done
                        ? Icons.check_circle
                        : (step.active
                              ? Icons.radio_button_checked
                              : Icons.circle_outlined),
                    size: rpx(32),
                    color: step.done ? const Color(0xff2e9d64) : Pa.primary,
                  ),
                ),
                SizedBox(width: rpx(15)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.label,
                        style: TextStyle(
                          fontSize: rpx(26),
                          fontWeight: FontWeight.w600,
                          color: Pa.text,
                        ),
                      ),
                      if (step.at.isNotEmpty || step.desc.isNotEmpty)
                        Text(
                          [
                            step.at,
                            step.desc,
                          ].where((x) => x.isNotEmpty).join(' · '),
                          style: TextStyle(
                            fontSize: rpx(22),
                            height: 1.5,
                            color: Pa.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(30), rpx(26), rpx(30), 0),
          child: Row(
            children: [
              if (note case final note? when note.isNotEmpty)
                Expanded(
                  child: Text(
                    note,
                    style: TextStyle(fontSize: rpx(21), color: Pa.muted),
                  ),
                )
              else
                const Spacer(),
              TextButton(
                onPressed: null,
                child: Text(
                  '查看任务详情 ›',
                  style: TextStyle(fontSize: rpx(24), color: Pa.primary),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
