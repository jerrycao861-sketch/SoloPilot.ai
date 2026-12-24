import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/availability.dart';
import '../../../../core/rpx.dart';
import 'card_style.dart';
import 'weekly_time_sheet.dart';

/// Shows the current draft. Only submitting the card confirms its times.
class TimePick extends StatefulWidget {
  const TimePick({
    super.key,
    required this.availability,
    required this.today,
    required this.confirmed,
    required this.enabled,
    required this.onChange,
    required this.onSubmit,
    this.suggestions = const [],
  });
  final Availability availability;
  final List<ScheduleSuggestion> suggestions;
  final String today;
  final bool confirmed, enabled;
  final ValueChanged<Availability> onChange;
  final VoidCallback? onSubmit;

  @override
  State<TimePick> createState() => _TimePickState();
}

class _TimePickState extends State<TimePick>
    with AutomaticKeepAliveClientMixin {
  bool _expanded = false;
  late bool _customized = !widget.availability.isEmpty;

  @override
  bool get wantKeepAlive => _customized && !widget.confirmed;

  bool get _preview =>
      !widget.confirmed &&
      !_customized &&
      widget.availability.isEmpty &&
      widget.suggestions.isNotEmpty;
  Availability get _shown => _preview
      ? widget.suggestions.fold(
          Availability(),
          (value, item) => item.addTo(value),
        )
      : widget.availability;

  void _change(Availability next) {
    setState(() => _customized = true);
    updateKeepAlive();
    widget.onChange(next);
  }

  Future<void> _edit() async {
    final next = await showWeeklyTimeSheet(context, _shown, widget.today);
    if (next != null && mounted) _change(next);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final availability = _shown;
    final summary = [
      summarizeSlots(availability),
      if (availability.weeklyHours > 0)
        '每周约 ${formatHours(availability.weeklyHours)} 小时',
    ].where((part) => part.isNotEmpty).join(' · ');
    return PaCard(
      children: [
        CardHead(title: widget.confirmed ? '可接活的时间' : '你可接活的时间段有哪些？'),
        CardSection(
          top: rpx(22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: summary.isEmpty
                    ? Text(
                        '还没有填写接活时间',
                        style: TextStyle(
                          fontSize: rpx(22),
                          color: Pa.secondary,
                        ),
                      )
                    : Text(
                        summary,
                        style: TextStyle(
                          fontSize: rpx(24),
                          height: 1.6,
                          color: Pa.text,
                        ),
                      ),
              ),
              if (!widget.confirmed && widget.suggestions.isNotEmpty) ...[
                SizedBox(width: rpx(15)),
                _Toggle(
                  expanded: _expanded,
                  onTap: () => setState(() => _expanded = !_expanded),
                ),
              ],
            ],
          ),
        ),
        if (summary.isNotEmpty)
          CardSection(top: rpx(7), child: TimeLines(availability, maxRows: 3)),
        if (!widget.confirmed && _expanded && widget.suggestions.isNotEmpty)
          CardSection(
            top: rpx(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const DashedLine(),
                Padding(
                  padding: EdgeInsets.only(top: rpx(22)),
                  child: Text(
                    '经纪人建议的时段',
                    style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                  ),
                ),
                for (final suggestion in widget.suggestions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '每周${dayNames[suggestion.day]} ${hourText(suggestion.start / 2)}–${hourText(suggestion.end / 2)}',
                      style: TextStyle(
                        fontSize: rpx(26),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${suggestion.reason}\n来源：${suggestion.source == 'test_fixture' ? '测试样本' : suggestion.source}',
                      style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
                    ),
                    trailing: TextButton(
                      onPressed: widget.enabled
                          ? () => _change(
                              suggestion.includedIn(availability)
                                  ? suggestion.removeFrom(availability)
                                  : suggestion.addTo(availability),
                            )
                          : null,
                      child: Text(
                        suggestion.includedIn(availability) ? '移除' : '加入',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (!widget.confirmed)
          CardSection(
            top: rpx(22),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: rpx(15),
                    runSpacing: rpx(4),
                    children: [
                      if (_preview)
                        Text(
                          '上面时间都不太行？',
                          style: TextStyle(
                            fontSize: rpx(22),
                            color: Pa.secondary,
                          ),
                        ),
                      WriteLink(
                        label: availability.isEmpty ? '设置时间' : '修改一下',
                        onTap: widget.enabled ? _edit : null,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: rpx(22)),
                PaButton(
                  label: '确定',
                  minWidth: rpx(224),
                  onPressed:
                      widget.enabled &&
                          availability.hours > 0 &&
                          widget.onSubmit != null
                      ? () {
                          if (_preview) _change(availability);
                          widget.onSubmit!();
                        }
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.expanded, required this.onTap});
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    expanded: expanded,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: rpx(7)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              expanded ? '收起' : '展开',
              style: TextStyle(
                fontSize: rpx(22),
                height: 1.2,
                color: Pa.primary,
              ),
            ),
            SizedBox(width: rpx(4)),
            AnimatedRotation(
              turns: expanded ? .5 : 0,
              duration: const Duration(milliseconds: 180),
              child: Icon(Icons.expand_more, size: rpx(26), color: Pa.primary),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One row per group of days with the same ranges, as 原设计稿's TimeLines shows them.
class TimeLines extends StatefulWidget {
  const TimeLines(this.availability, {super.key, this.maxRows = 0});
  final Availability availability;
  final int maxRows;

  @override
  State<TimeLines> createState() => _TimeLinesState();
}

class _TimeLinesState extends State<TimeLines> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final rows = selectedTimeGroups(widget.availability);
    final truncated =
        !_showAll && widget.maxRows > 0 && rows.length > widget.maxRows;
    final visible = truncated ? rows.take(widget.maxRows) : rows;
    return Column(
      children: [
        for (final (i, row) in visible.indexed)
          Container(
            padding: EdgeInsets.symmetric(vertical: rpx(22)),
            decoration: !truncated && i == rows.length - 1
                ? null
                : const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Pa.divider)),
                  ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    row.days,
                    style: TextStyle(
                      fontSize: rpx(26),
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: Pa.text,
                    ),
                  ),
                ),
                SizedBox(width: rpx(22)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final time in row.times)
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: rpx(26),
                          height: 1.5,
                          color: Pa.secondary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        if (truncated)
          IconButton(
            tooltip: '显示全部可接活时间',
            onPressed: () => setState(() => _showAll = true),
            icon: Icon(Icons.expand_more, size: rpx(30), color: Pa.muted),
          ),
      ],
    );
  }
}
