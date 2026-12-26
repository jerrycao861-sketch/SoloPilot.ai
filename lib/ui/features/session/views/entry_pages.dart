import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../../core/assistant_avatar.dart';
import '../../../core/pa_icon.dart';
import '../../../core/page_kit.dart';
import '../../../../routing/zhuanle_routes.dart' show homePath;
import '../../conversation/views/cards/card_style.dart';

/// 启动页和关于页：不登录也能看。

class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  late final _timer = Timer(const Duration(milliseconds: 2500), widget.onDone);

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfff4efff), Colors.white],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),
            Image.asset(
              'assets/onboarding/brand-mark.png',
              height: rpx(150),
              semanticLabel: 'SoloPilot--有余',
            ),
            Container(
              width: rpx(60),
              height: rpx(6),
              margin: EdgeInsets.symmetric(vertical: rpx(38)),
              decoration: BoxDecoration(
                color: Pa.primary4,
                borderRadius: BorderRadius.circular(rpx(4)),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: rpx(14),
              children: [
                Text(
                  'SoloPilot--有余',
                  style: TextStyle(
                    fontSize: rpx(38),
                    fontWeight: FontWeight.w700,
                    color: Pa.text,
                  ),
                ),
                AssistantAvatar(size: rpx(52)),
              ],
            ),
            SizedBox(height: rpx(18)),
            PaNote(
              '你的 AI个人赚钱助手 · 接单、干活、结算',
              size: rpx(26),
              color: Pa.secondary,
            ),
            const Spacer(flex: 3),
            const PaNote('正在进入…'),
            SizedBox(height: rpx(60)),
          ],
        ),
      ),
    ),
  );
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const _orders = [
    ('餐厅迎宾', 'onsite-host', '今天 10:00–11:00 · 1 小时', 75),
    ('门店陈列支持', 'onsite-retail', '明天 20:00–22:00 · 2 小时', 186),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff6f3ff),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              _topBar(context),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    rpx(38),
                    rpx(6),
                    rpx(38),
                    rpx(30),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: rpx(34),
                    children: [_brand, _head, _stage, _points, _about],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  rpx(38),
                  rpx(12),
                  rpx(38),
                  rpx(28),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: PaButton(
                    label: '开始体验',
                    height: rpx(94),
                    onPressed: () => context.go(homePath),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _topBar(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(rpx(16), rpx(8), rpx(26), 0),
    child: Row(
      children: [
        IconButton(
          tooltip: '返回',
          onPressed: () => goBack(context),
          icon: PaIcon(Icons.arrow_back_ios_new, size: rpx(28)),
          style: IconButton.styleFrom(
            foregroundColor: Pa.text,
            minimumSize: const Size.square(40),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        SizedBox(width: rpx(2)),
        Text(
          '关于这个作品',
          style: TextStyle(
            fontSize: rpx(30),
            fontWeight: FontWeight.w700,
            color: Pa.text,
          ),
        ),
      ],
    ),
  );

  static final _brand = Row(
    spacing: rpx(14),
    children: [
      Image.asset(
        'assets/onboarding/brand-mark.png',
        width: rpx(54),
        height: rpx(54),
        excludeFromSemantics: true,
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: rpx(2),
        children: [
          Text(
            'SoloPilot--有余',
            style: TextStyle(
              fontSize: rpx(30),
              fontWeight: FontWeight.w700,
              color: Pa.text,
            ),
          ),
          PaNote('AI个人赚钱助手 · 独立作品演示'),
        ],
      ),
    ],
  );

  static final _head = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: rpx(18),
    children: [
      Text.rich(
        TextSpan(
          text: '把找活、接活、履约、结算\n',
          children: [
            const TextSpan(text: '交给一个 '),
            TextSpan(
              text: 'AI个人赚钱助手',
              style: TextStyle(color: Pa.primary),
            ),
          ],
        ),
        style: TextStyle(
          fontSize: rpx(50),
          height: 1.35,
          fontWeight: FontWeight.w800,
          color: Pa.text,
        ),
      ),
      PaNote(
        '这是一个 AI个人赚钱助手产品演示：你说说会什么、哪天有空，它帮你匹配任务、讲清履约要求、提醒到场，并把结算带回来。',
        size: rpx(26),
        color: Pa.secondary,
      ),
    ],
  );

  static final _stage = Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: rpx(22),
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: rpx(26), vertical: rpx(18)),
          decoration: BoxDecoration(
            color: Pa.primary,
            borderRadius: BorderRadius.circular(rpx(30)),
          ),
          child: Text(
            '我做过餐厅服务和门店导购，这周末都有空',
            style: TextStyle(fontSize: rpx(26), color: Colors.white),
          ),
        ),
      ),
      PaBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: rpx(22),
          children: [
            Row(
              spacing: rpx(14),
              children: [
                AssistantAvatar(size: rpx(44)),
                Text(
                  'AI 已为你锁定 2 单',
                  style: TextStyle(
                    fontSize: rpx(24),
                    fontWeight: FontWeight.w600,
                    color: Pa.text,
                  ),
                ),
              ],
            ),
            for (final (title, cover, slot, income) in _orders)
              Row(
                spacing: rpx(18),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(rpx(18)),
                    child: Image.asset(
                      'assets/covers/$cover.jpg',
                      width: rpx(82),
                      height: rpx(82),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: rpx(24),
                            fontWeight: FontWeight.w600,
                            color: Pa.text,
                          ),
                        ),
                        PaNote(slot),
                      ],
                    ),
                  ),
                  Text(
                    '+${money(income)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Pa.primary,
                    ),
                  ),
                ],
              ),
            const Divider(height: 1, color: Pa.divider),
            Row(
              children: [
                Expanded(child: PaNote('预计收入', size: rpx(24))),
                Text(
                  money(_orders.fold<num>(0, (sum, o) => sum + o.$4)),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Pa.text,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  static const _points = Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      PaNote('✦ 对话式委托', color: Pa.secondary),
      PaNote('✦ 卡片化决策', color: Pa.secondary),
      PaNote('✦ 履约可追踪', color: Pa.secondary),
    ],
  );

  static final _about = PaBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(18),
      children: [
        Text(
          '关于这个作品',
          style: TextStyle(
            fontSize: rpx(32),
            fontWeight: FontWeight.w700,
            color: Pa.text,
          ),
        ),
        _paragraph(
          '这是一个由我独立设计和推进的 AI个人赚钱助手产品演示：把零工任务的全流程放进一段对话里。从表达接单意愿、挑选任务、确认履约承诺，到出发、到场、交付、验收和结算，每一步都有对应的卡片和状态。',
        ),
        _paragraph(
          '我负责产品设计、交互与演示数据，并主导了这个 Flutter H5 版本的实现；前端和 LLM 代理部分借助 AI 编程工具完成。固定场景、卡片和任务数据由本地脚本回放；自由问答通过服务端代理调用 DeepSeek，API key 不进入 H5。演示数据是专门重构的虚构数据。',
        ),
        _paragraph(
          '工程上，客户端用 Flutter 构建，同一套代码可以输出 H5 和移动端；会话采用 AG-UI 事件流，任务与履约信息由 A2UI 卡片协议驱动。固定场景可以纯前端离线运行，自由问答通过一个轻量服务端代理接入 DeepSeek；我还让日期、履约承诺倒计时和任务标题按访问当天刷新。',
        ),
        Container(height: 1, color: Pa.divider),
        _paragraph(
          '演示中的「林小满」、任务、门店、金额、地址、保险和客服信息均为虚构；任务、日程和结算数据都在浏览器本地。固定场景和固定问答由脚本回放，自由输入会经服务端代理发送给模型服务用于生成回复，请不要输入真实个人信息。演示不会发送真实短信、调用真实支付。',
        ),
        _paragraph('如果你对产品设计、AI 交互或实现细节感兴趣，欢迎交流。'),
      ],
    ),
  );

  static Widget _paragraph(String text) => Text(
    text,
    style: TextStyle(fontSize: rpx(25), height: 1.75, color: Pa.secondary),
  );
}
