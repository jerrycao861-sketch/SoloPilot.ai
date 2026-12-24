import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import '../../../../../domain/models/availability.dart';
import '../../../../core/pa_icon.dart';
import 'card_style.dart';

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
            icon: PaIcon(Icons.expand_more, size: rpx(30), color: Pa.muted),
          ),
      ],
    );
  }
}
