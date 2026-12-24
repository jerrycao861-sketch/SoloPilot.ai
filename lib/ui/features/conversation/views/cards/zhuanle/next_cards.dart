import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/rpx.dart';
import '../card_style.dart';
import '../pa_catalog.dart' show CardScope;
import '../../../../../core/pa_icon.dart';

/// S3 接下一单的卡（zhuanle/v1：TaskSchedule），卡面按 原设计稿 OpenTaskSchedule.vue：
/// 已开放、还没开始的任务按天分组，最早一天展开，其余点开看；点一单看履约详情，底栏「更多任务」去我的任务。
/// 分组、时段、地点和状态都由服务端算好。

VoidCallback? _send(BuildContext context, Object? action) =>
    action is! NodeAction || CardScope.maybeBusy(context)
    ? null
    : () => unawaited(action());

List<Map<String, Object?>> _maps(Object? value) => [
  if (value is List)
    for (final v in value)
      if (v is Map) v.cast<String, Object?>(),
];

class TaskScheduleCard extends StatefulWidget {
  const TaskScheduleCard({super.key, required this.props});
  final ComponentProps props;

  @override
  State<TaskScheduleCard> createState() => _TaskScheduleCardState();
}

class _TaskScheduleCardState extends State<TaskScheduleCard> {
  final _expanded = <String>{};

  @override
  Widget build(BuildContext context) {
    final groups = _maps(widget.props.value('groups'));
    final more = widget.props.action('more');
    return Container(
      padding: EdgeInsets.fromLTRB(rpx(30), rpx(38), rpx(30), rpx(22)),
      decoration: BoxDecoration(
        color: Pa.card,
        borderRadius: BorderRadius.circular(rpx(38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.props.string('title') ?? '下面是即将开始的任务',
            style: TextStyle(
              fontSize: rpx(34),
              fontWeight: FontWeight.w700,
              color: Pa.text,
            ),
          ),
          if (widget.props.value('business')
              case final Map<Object?, Object?> business)
            _Business(business.cast<String, Object?>()),
          for (final (i, group) in groups.indexed)
            _day(context, group, first: i == 0, last: i == groups.length - 1),
          if (more != null) ...[
            const Divider(height: 1, color: Pa.divider),
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                button: true,
                label: '查看更多任务',
                child: GestureDetector(
                  onTap: _send(context, more),
                  child: Padding(
                    padding: EdgeInsets.only(top: rpx(22), bottom: rpx(8)),
                    child: Text(
                      '更多任务 ›',
                      style: TextStyle(fontSize: rpx(26), color: Pa.primary),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _day(
    BuildContext context,
    Map<String, Object?> group, {
    required bool first,
    required bool last,
  }) {
    final day = '${group['day'] ?? ''}';
    final open = first || _expanded.contains(day);
    final heading = Padding(
      padding: EdgeInsets.symmetric(vertical: rpx(30)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              day,
              style: TextStyle(
                fontSize: rpx(28),
                fontWeight: FontWeight.w600,
                color: Pa.text,
              ),
            ),
          ),
          Text(
            '${group['count'] ?? ''}',
            style: TextStyle(fontSize: rpx(24), color: Pa.muted),
          ),
          if (!first) ...[
            SizedBox(width: rpx(12)),
            PaIcon(
              open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: rpx(34),
              color: Pa.text,
            ),
          ],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!first) const Divider(height: 1, color: Pa.divider),
        if (first)
          heading
        else
          Semantics(
            button: true,
            expanded: open,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(
                () => open ? _expanded.remove(day) : _expanded.add(day),
              ),
              child: heading,
            ),
          ),
        if (open)
          for (final row in _maps(group['rows']))
            Padding(
              padding: EdgeInsets.only(bottom: rpx(22)),
              child: _TaskRow(row: row),
            ),
        if (last && !open) SizedBox(height: rpx(8)),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.row});
  final Map<String, Object?> row;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '查看${row['title']}的任务详情',
    child: GestureDetector(
      onTap: _send(context, row['detail']),
      child: Container(
        padding: EdgeInsets.fromLTRB(rpx(26), rpx(26), rpx(26), rpx(22)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(rpx(30)),
          gradient: const LinearGradient(
            colors: [Color(0xffe8f6f1), Color(0xffeef2fb)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${row['time'] ?? ''}',
                    style: TextStyle(
                      fontSize: rpx(32),
                      fontWeight: FontWeight.w700,
                      color: Pa.text,
                    ),
                  ),
                ),
                Text(
                  '${row['pay'] ?? ''}',
                  style: TextStyle(
                    fontSize: rpx(30),
                    fontWeight: FontWeight.w700,
                    color: Pa.primary,
                  ),
                ),
              ],
            ),
            SizedBox(height: rpx(12)),
            Text(
              '${row['title'] ?? ''}',
              style: TextStyle(
                fontSize: rpx(28),
                fontWeight: FontWeight.w600,
                color: Pa.text,
              ),
            ),
            if ('${row['shop'] ?? ''}'.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: rpx(12)),
                child: Text(
                  '${row['shop']}',
                  style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                ),
              ),
            SizedBox(height: rpx(12)),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${row['status'] ?? ''}',
                    style: TextStyle(fontSize: rpx(24), color: Pa.muted),
                  ),
                ),
                if (row['detail'] != null)
                  PaIcon(Icons.chevron_right, size: rpx(34), color: Pa.muted),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// 第 1 单到账后的经营头部（FirstPaidBusinessCard.vue）。
class _Business extends StatelessWidget {
  const _Business(this.b);
  final Map<String, Object?> b;

  @override
  Widget build(BuildContext context) {
    final review = b['review'];
    final percent = (b['percent'] as num? ?? 0).clamp(0, 100) / 100;
    return Padding(
      padding: EdgeInsets.only(top: rpx(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${b['paid'] ?? ''} ',
                  style: TextStyle(
                    fontSize: rpx(48),
                    fontWeight: FontWeight.w700,
                    color: Pa.text,
                  ),
                ),
                TextSpan(
                  text: '${b['of'] ?? ''}',
                  style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: rpx(14), bottom: rpx(12)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(rpx(6)),
              child: LinearProgressIndicator(
                value: percent.toDouble(),
                minHeight: 6,
                backgroundColor: Pa.divider,
                color: const Color(0xff1fae6b),
              ),
            ),
          ),
          Text(
            '${b['note'] ?? ''}',
            style: TextStyle(fontSize: rpx(22), color: Pa.muted),
          ),
          if (review is Map) ...[
            SizedBox(height: rpx(22)),
            const Divider(height: 1, color: Pa.divider),
            SizedBox(height: rpx(22)),
            Text(
              '${'★' * ((review['stars'] as num?)?.round() ?? 0)} ${review['title'] ?? ''}',
              style: TextStyle(fontSize: rpx(22), color: Color(0xfff5a524)),
            ),
            SizedBox(height: rpx(8)),
            Text(
              '${review['quote'] ?? ''}',
              style: TextStyle(fontSize: rpx(24), height: 1.6, color: Pa.text),
            ),
          ],
        ],
      ),
    );
  }
}
