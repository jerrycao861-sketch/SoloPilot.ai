import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';

/// SoloPilot--有余的紫色品牌色，用在今日日报的强调处；品牌主色仍是 [Pa.primary]。
const _accent = Color(0xff6043d6);
const _accentSoft = Color(0xfff0edff);
const _accentDeep = Color(0xff3a217f);
const _accentTint = Color(0xfff7f5ff);

/// 今日概览里的一格：value 大字、label 小字，hint 可选。
class BriefStat {
  const BriefStat({required this.label, required this.value, this.hint});
  final String label, value;
  final String? hint;
}

/// 今日日报：已有委托的用户打开 App 时，服务端把业务事实拼成这张卡。
/// 数据全部来自服务端（模型不参与），未知/多余字段一律忽略。
class DailyBrief extends StatelessWidget {
  const DailyBrief({
    super.key,
    required this.date,
    required this.greeting,
    required this.statusLabel,
    this.stats = const [],
    this.suggestions = const [],
    this.updatedAt,
  });
  final String date, greeting, statusLabel;
  final List<BriefStat> stats;
  final List<String> suggestions;
  final String? updatedAt;

  @override
  Widget build(BuildContext context) {
    final stats = this.stats.take(4).toList(growable: false);
    final suggestions = this.suggestions
        .where((suggestion) => suggestion.trim().isNotEmpty)
        .take(3)
        .toList(growable: false);
    final updated = _updatedLabel(updatedAt);
    return PaCard(
      children: [
        CardHead(
          title: date.isEmpty ? '今日日报' : '今日日报 · $date',
          subtitle: greeting.isEmpty ? null : greeting,
        ),
        if (statusLabel.isNotEmpty || updated != null)
          CardSection(
            top: rpx(22),
            child: Row(
              children: [
                if (statusLabel.isNotEmpty)
                  Flexible(child: _Status(statusLabel)),
                if (updated != null) ...[
                  const Spacer(),
                  Text(
                    updated,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: rpx(21), color: Pa.muted),
                  ),
                ],
              ],
            ),
          ),
        if (stats.isNotEmpty) CardSection(top: rpx(22), child: _Stats(stats)),
        if (suggestions.isNotEmpty)
          CardSection(top: rpx(26), child: _Suggestions(suggestions)),
      ],
    );
  }
}

/// 状态 pill：浅紫底 + 紫色圆点，一眼看到委托是否还在进行。
class _Status extends StatelessWidget {
  const _Status(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(rpx(17), rpx(7), rpx(21), rpx(7)),
    decoration: BoxDecoration(
      color: _accentSoft,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: rpx(11),
          height: rpx(11),
          decoration: const BoxDecoration(
            color: _accent,
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: rpx(9)),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: rpx(21),
              height: 1.3,
              fontWeight: FontWeight.w500,
              color: _accentDeep,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 2-4 格概览：3 项及以内并排，4 项折成两行两列，430 宽也不挤。
class _Stats extends StatelessWidget {
  const _Stats(this.stats);
  final List<BriefStat> stats;

  @override
  Widget build(BuildContext context) {
    final columns = stats.length >= 4 ? 2 : stats.length;
    final rows = [
      for (var start = 0; start < stats.length; start += columns)
        stats.sublist(
          start,
          start + columns > stats.length ? stats.length : start + columns,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) SizedBox(height: rpx(15)),
          // Equal heights keep the grid tidy when one stat carries a hint.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (column, stat) in row.indexed) ...[
                  if (column > 0) SizedBox(width: rpx(15)),
                  Expanded(child: _Stat(stat)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.stat);
  final BriefStat stat;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(rpx(19), rpx(17), rpx(19), rpx(17)),
    decoration: BoxDecoration(
      color: _accentTint,
      borderRadius: BorderRadius.circular(rpx(22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          stat.value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: rpx(35),
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: _accentDeep,
          ),
        ),
        SizedBox(height: rpx(4)),
        Text(
          stat.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: rpx(21), height: 1.3, color: Pa.secondary),
        ),
        if (stat.hint case final hint? when hint.isNotEmpty)
          Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: rpx(19), height: 1.3, color: Pa.muted),
          ),
      ],
    ),
  );
}

/// 今日建议：最多 3 条，红橙圆点 + 两行内换行。
class _Suggestions extends StatelessWidget {
  const _Suggestions(this.suggestions);
  final List<String> suggestions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, suggestion) in suggestions.indexed)
        Padding(
          padding: EdgeInsets.only(top: index == 0 ? 0 : rpx(13)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: rpx(9),
                height: rpx(9),
                margin: EdgeInsets.only(
                  top: rpx(9),
                  left: rpx(2),
                  right: rpx(15),
                ),
                decoration: const BoxDecoration(
                  color: _accent,
                  shape: BoxShape.circle,
                ),
              ),
              Expanded(
                child: Text(
                  suggestion,
                  style: TextStyle(
                    fontSize: rpx(23),
                    height: 1.55,
                    color: Pa.text,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// `updatedAt` 是可选字符串：能解析就显示时分，否则原样显示，不猜。
String? _updatedLabel(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return null;
  final time = DateTime.tryParse(value)?.toLocal();
  if (time == null) return '更新 $value';
  String two(int part) => part.toString().padLeft(2, '0');
  return '更新 ${two(time.hour)}:${two(time.minute)}';
}
