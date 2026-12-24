/// 履约规则半弹窗：三条规则的完整梯度表。
///
/// 来源：原设计稿/src/components/PromiseRulesSheet/PromiseRulesSheet.vue @ 913e355。
/// 规则由平台定稿，客户端只负责展示；首单卡里的《履约规则》点开就是它。
library;

import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';

class _RuleSection {
  const _RuleSection({
    required this.title,
    required this.head,
    required this.rows,
    this.note,
  });
  final String title;
  final String? note;
  final List<String> head;
  final List<List<String>> rows;
}

const _sections = <_RuleSection>[
  _RuleSection(
    title: '接单后取消',
    head: ['取消次数', '24～12 小时取消', '12 小时内取消'],
    rows: [
      ['首次取消', '限制接单 1 天', '限制接单 3 天'],
      ['两次取消', '限制接单 3 天', '限制接单 7 天'],
      ['三次及以上', '限制接单 7 天', '限制接单 14 天'],
    ],
  ),
  _RuleSection(
    title: '到点没到场（爽约）',
    head: ['爽约次数', '处罚'],
    rows: [
      ['首次爽约', '限制接单 7 天'],
      ['两次爽约', '限制接单 14 天'],
      ['三次及以上', '封禁账号'],
    ],
  ),
  _RuleSection(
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

/// 弹出完整履约规则；标题、可滚动正文、我知道了。
Future<void> showPromiseRulesSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Pa.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(45))),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(rpx(37), rpx(37), rpx(37), rpx(37)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '履约规则',
              style: TextStyle(
                fontSize: rpx(30),
                fontWeight: FontWeight.w700,
                color: Pa.text,
              ),
            ),
            SizedBox(height: rpx(11)),
            Text(
              '距开始 24 小时以上取消，不受处罚',
              style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
            ),
            SizedBox(height: rpx(22)),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final section in _sections) _sectionView(section),
                  ],
                ),
              ),
            ),
            SizedBox(height: rpx(15)),
            PaButton(
              label: '我知道了',
              height: rpx(82),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );

Widget _sectionView(_RuleSection section) => Padding(
  padding: EdgeInsets.only(bottom: rpx(34)),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        section.title,
        style: TextStyle(
          fontSize: rpx(26),
          fontWeight: FontWeight.w700,
          color: Pa.text,
        ),
      ),
      if (section.note case final note?)
        Padding(
          padding: EdgeInsets.only(top: rpx(7)),
          child: Text(
            note,
            style: TextStyle(
              fontSize: rpx(22),
              height: 1.6,
              color: Pa.secondary,
            ),
          ),
        ),
      SizedBox(height: rpx(15)),
      ClipRRect(
        borderRadius: BorderRadius.circular(rpx(19)),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: Pa.divider),
            borderRadius: BorderRadius.circular(rpx(19)),
          ),
          child: Column(
            children: [
              Container(
                color: Pa.surface,
                child: Row(
                  children: [
                    for (final head in section.head) _cell(head, bold: true),
                  ],
                ),
              ),
              for (final row in section.rows)
                Container(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Pa.divider)),
                  ),
                  child: Row(
                    children: [
                      for (var index = 0; index < row.length; index++)
                        _cell(row[index], penalty: index > 0),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  ),
);

Widget _cell(String text, {bool bold = false, bool penalty = false}) =>
    Expanded(
      child: Container(
        constraints: BoxConstraints(minHeight: rpx(63)),
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: rpx(11), vertical: rpx(15)),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: penalty ? Pa.divider : Colors.transparent),
          ),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: rpx(22),
            height: 1.5,
            fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
            color: penalty ? const Color(0xffe0413a) : Pa.secondary,
          ),
        ),
      ),
    );
