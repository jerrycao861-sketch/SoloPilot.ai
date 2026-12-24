import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';

class IncomeStat {
  const IncomeStat({required this.label, required this.value, this.hint});
  final String label, value;
  final String? hint;
}

/// 经营/收入卡：一个周期的收入概览，金额只来自服务端接口。
class IncomeCard extends StatelessWidget {
  const IncomeCard({
    super.key,
    required this.title,
    required this.period,
    this.stats = const [],
    this.note,
  });

  final String title, period;
  final List<IncomeStat> stats;
  final String? note;

  @override
  Widget build(BuildContext context) => PaCard(
    children: [
      CardHead(
        title: title.isEmpty ? '收入概览' : title,
        subtitle: period.isEmpty ? null : period,
      ),
      if (stats.isNotEmpty)
        CardSection(
          top: rpx(26),
          child: Wrap(
            spacing: rpx(22),
            runSpacing: rpx(22),
            children: [
              for (final stat in stats.take(4))
                SizedBox(
                  width: (MediaQuery.sizeOf(context).width - rpx(119)) / 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stat.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: rpx(37),
                          fontWeight: FontWeight.w700,
                          color: Pa.text,
                        ),
                      ),
                      SizedBox(height: rpx(4)),
                      Text(
                        stat.label,
                        style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                      ),
                      if (stat.hint case final hint? when hint.isNotEmpty)
                        Text(
                          hint,
                          style: TextStyle(fontSize: rpx(21), color: Pa.muted),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      if (note case final note? when note.trim().isNotEmpty)
        CardSection(
          top: rpx(22),
          child: Text(
            note,
            style: TextStyle(fontSize: rpx(22), height: 1.5, color: Pa.muted),
          ),
        ),
    ],
  );
}
