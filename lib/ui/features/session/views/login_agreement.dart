import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../../core/pa_icon.dart';
import '../../../core/page_kit.dart' show PaPage, goBack;

/// 演示版的示例协议。所有内容只用于说明这是虚构数据，不构成真实协议。
class AgreementPage extends StatelessWidget {
  const AgreementPage({super.key, required this.privacy});
  final bool privacy;

  @override
  Widget build(BuildContext context) {
    final title = privacy ? '隐私政策' : '用户协议';
    final paragraphs = privacy ? _privacy : _terms;
    return PaPage(
      title: title,
      onBack: () {
        final navigator = Navigator.of(context);
        if (navigator.canPop()) {
          navigator.pop();
        } else {
          goBack(context);
        }
      },
      body: ListView(
        padding: EdgeInsets.fromLTRB(rpx(30), rpx(22), rpx(30), rpx(74)),
        children: [
          PaCard(
            children: [
              CardSection(
                child: Text(
                  'SoloPilot--有余$title',
                  style: TextStyle(
                    fontSize: rpx(32),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              CardSection(
                top: 4,
                child: Text(
                  '演示版 · 更新日期：2026-12-25',
                  style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                ),
              ),
              for (final paragraph in paragraphs)
                CardSection(
                  top: 16,
                  child: Text(
                    paragraph,
                    style: TextStyle(
                      fontSize: rpx(26),
                      height: 1.8,
                      color: Pa.secondary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

const _terms = [
  '本页面是作品演示使用的示例文本，不构成真实的服务协议；演示中的人物、任务、金额、地址和联系方式均为虚构。',
  '进入登录页后，可以输入手机号和验证码登录，也可以点击「演示账号一键登录」。演示不会创建真实账号，也不会发送真实短信。',
  '请勿在演示中输入真实的手机号、证件号、银行卡号，或上传真实证件照片；自由问答的输入文本会发送给模型服务用于生成回复。',
  '演示中的任务、收入、信用分、合同与评价均为脚本数据；自由问答由 AI 模型生成，可能不准确，不代表任何真实平台的服务或承诺。',
  '如需用于真实业务，请替换为经过法务审核的正式协议。',
];

const _privacy = [
  '固定场景、日程、履约和结算数据保存在本地浏览器；自由问答的输入文本会经服务端代理发送给 DeepSeek 模型用于生成回复，代理本身不保存输入内容，模型服务按自身条款处理请求。',
  '请不要在自由输入中输入真实的姓名、手机号、证件号、银行卡号等个人信息。',
  '登录凭据和红点状态只保存在当前浏览器标签页或本地存储中；刷新或关闭页面后，演示状态可能重置。',
  '如果你在履约演示中选择上传照片，照片只用于当前页面的演示交互，不会上传到服务器。',
  '演示不包含真实广告、推送、实名认证或支付功能。',
  '如需用于真实业务，请替换为经过法务审核的正式隐私政策。',
];

class LoginSheetHandle extends StatelessWidget {
  const LoginSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: rpx(56),
      height: rpx(8),
      decoration: BoxDecoration(
        color: const Color(0xffe4e1de),
        borderRadius: BorderRadius.circular(rpx(6)),
      ),
    ),
  );
}

class LoginSheetClose extends StatelessWidget {
  const LoginSheetClose({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '关闭',
    onPressed: () => Navigator.pop(context),
    icon: PaIcon(Icons.close, size: rpx(32)),
    style: IconButton.styleFrom(
      backgroundColor: const Color(0xfff3f0ee),
      foregroundColor: const Color(0xff8b8583),
      minimumSize: const Size.square(28),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
    ),
  );
}

class LoginSheetButton extends StatelessWidget {
  const LoginSheetButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: Pa.primary,
      minimumSize: const Size.fromHeight(44),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(rpx(34)),
      ),
      textStyle: TextStyle(
        fontSize: rpx(30),
        fontWeight: FontWeight.w600,
        letterSpacing: .6,
      ),
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}
