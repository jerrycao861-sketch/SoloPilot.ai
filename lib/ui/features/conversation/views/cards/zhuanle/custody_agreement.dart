import 'package:material_ui/material_ui.dart';

import '../../../../../core/rpx.dart';
import '../card_style.dart';
import 'intake_cards.dart' show IntakeButton;

/// 《接单托管服务协议》：新人首单确认卡上要勾选同意（版本 tuoguan-20261209）。
///
/// 正文按 intentdoc/接单托管服务协议-1209docx(1).docx 原文，一字不改。
/// 标记：`[b]` 加粗、`[bu]` 加粗加下划线、`[u]` 下划线，`[/]` 结束；`#` 开头是章节标题。
const custodyAgreementTitle = '接单托管服务协议';

const _paragraphs = [
  '本页面是作品演示使用的示例文本，不构成真实的法律协议。',
  '#一、演示说明',
  '演示中的「接单托管」只用于展示自动匹配与自动确认的产品流程；任务、收入、排序与履约记录均由本地演示数据提供。',
  '#二、数据说明',
  '演示不会自动确认任何真实订单，也不会产生真实收入或法律责任。所有人物、门店、金额和地址均为虚构。',
  '#三、使用建议',
  '如需将类似功能用于真实业务，请由法务按适用法律审核正式的《接单托管服务协议》。',
];

final _mark = RegExp(r'\[(b|bu|u)\](.*?)\[/\]');

List<TextSpan> _spans(String paragraph) {
  final spans = <TextSpan>[];
  var at = 0;
  for (final m in _mark.allMatches(paragraph)) {
    if (m.start > at) {
      spans.add(TextSpan(text: paragraph.substring(at, m.start)));
    }
    final kind = m.group(1)!;
    spans.add(
      TextSpan(
        text: m.group(2),
        style: TextStyle(
          fontWeight: kind.contains('b') ? FontWeight.w700 : null,
          color: kind.contains('b') ? Pa.text : null,
          decoration: kind.contains('u') ? TextDecoration.underline : null,
        ),
      ),
    );
    at = m.end;
  }
  if (at < paragraph.length) spans.add(TextSpan(text: paragraph.substring(at)));
  return spans;
}

/// 协议正文（不含标题）。
class CustodyAgreementText extends StatelessWidget {
  const CustodyAgreementText({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final p in _paragraphs)
        if (p.startsWith('#'))
          Padding(
            padding: EdgeInsets.only(top: 14, bottom: 4),
            child: Text(
              p.substring(1),
              style: TextStyle(
                fontSize: rpx(26),
                fontWeight: FontWeight.w700,
                color: Pa.text,
              ),
            ),
          )
        else
          Padding(
            padding: EdgeInsets.only(top: rpx(11)),
            child: Text.rich(
              TextSpan(children: _spans(p)),
              textAlign: p == '（以下无正文）' ? TextAlign.center : null,
              style: TextStyle(
                fontSize: rpx(24),
                height: 1.75,
                color: Pa.secondary,
              ),
            ),
          ),
    ],
  );
}

/// 底部抽屉看协议。[agree] 为 true 时底部有「同意并继续」，点了返回 true。
Future<bool> showCustodyAgreement(
  BuildContext context, {
  bool agree = false,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Pa.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(32))),
      ),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .86,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(rpx(40), 10, rpx(40), 4),
                child: const DelegationSheetHeader(
                  title: custodyAgreementTitle,
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(rpx(40), 0, rpx(40), 16),
                  child: const CustodyAgreementText(),
                ),
              ),
              if (agree)
                Container(
                  padding: EdgeInsets.fromLTRB(rpx(40), 10, rpx(40), 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Pa.divider)),
                  ),
                  child: IntakeButton(
                    text: '同意并继续',
                    block: true,
                    height: 42,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ),
            ],
          ),
        ),
      ),
    ) ??
    false;
