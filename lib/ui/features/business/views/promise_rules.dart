import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../../core/page_kit.dart';
import '../../conversation/views/cards/card_style.dart';

/// 平台履约规则（PromiseRulesSheet.vue）。
const _rules =
    <
      ({String title, String? note, List<String> head, List<List<String>> rows})
    >[
      (
        title: '接单后取消',
        note: null,
        head: ['取消次数', '24～12 小时取消', '12 小时内取消'],
        rows: [
          ['首次取消', '限制接单 1 天', '限制接单 3 天'],
          ['两次取消', '限制接单 3 天', '限制接单 7 天'],
          ['三次及以上', '限制接单 7 天', '限制接单 14 天'],
        ],
      ),
      (
        title: '到点没到场（爽约）',
        note: null,
        head: ['爽约次数', '处罚'],
        rows: [
          ['首次爽约', '限制接单 7 天'],
          ['两次爽约', '限制接单 14 天'],
          ['三次及以上', '封禁账号'],
        ],
      ),
      (
        title: '晚到',
        note: '遇到不可控的情况，请提前联系任务负责人沟通处理。',
        head: ['季度累计晚到', '处罚'],
        rows: [
          ['两次超 15 分钟', '限制接单 1 天'],
          ['三次超 15 分钟', '限制接单 3 天'],
          ['四次及以上', '限制接单 7 天'],
        ],
      ),
    ];

class PromiseRules extends StatelessWidget {
  const PromiseRules({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: rpx(30),
    children: [
      for (final section in _rules)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: rpx(14),
          children: [
            PaTitle(section.title, size: rpx(28)),
            if (section.note case final note?) PaNote(note),
            Table(
              border: TableBorder.all(
                color: Pa.divider,
                borderRadius: BorderRadius.circular(rpx(18)),
              ),
              children: [
                _row(section.head, head: true),
                for (final row in section.rows) _row(row),
              ],
            ),
          ],
        ),
    ],
  );

  TableRow _row(List<String> cells, {bool head = false}) => TableRow(
    decoration: head ? const BoxDecoration(color: Pa.surface) : null,
    children: [
      for (final (i, cell) in cells.indexed)
        Padding(
          padding: EdgeInsets.symmetric(horizontal: rpx(14), vertical: rpx(18)),
          child: Text(
            cell,
            style: TextStyle(
              fontSize: rpx(22),
              fontWeight: head || i > 0 ? FontWeight.w600 : FontWeight.w400,
              color: head
                  ? Pa.secondary
                  : i > 0
                  ? paDanger
                  : Pa.text,
            ),
          ),
        ),
    ],
  );
}

Future<void> showPromiseRules(BuildContext context) => showPaSheet<void>(
  context,
  title: '履约规则',
  subtitle: '距开始 24 小时以上取消，不受处罚',
  builder: (_) => const PromiseRules(),
);
