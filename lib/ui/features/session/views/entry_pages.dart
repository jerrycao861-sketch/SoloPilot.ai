import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../solo/solo_ui.dart';
import '../../../core/solo_pilot_mascot.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../../../routing/zhuanle_routes.dart' show homePath;
import 'splash_screen.dart';

/// 启动页和关于页：不登录也能看。

class SplashPage extends StatelessWidget {
  const SplashPage({
    super.key,
    required this.onDone,
    this.mode = SplashMode.welcome,
    this.theme = MascotTheme.light,
    this.durationMs = 1600,
  });

  final VoidCallback onDone;
  final SplashMode mode;
  final MascotTheme theme;
  final int durationMs;

  @override
  Widget build(BuildContext context) => SplashScreen(
    mode: mode,
    theme: theme,
    durationMs: durationMs,
    onComplete: onDone,
  );
}

/// 关于这个作品：P0 版文案与底部留白 96px，固定「开始体验」按钮不会再盖住
/// 最后一张卡片。内容已改为自由职业者个人经营副驾的定位。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfffdfbf8),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              _topBar(context),
              Expanded(
                child: SingleChildScrollView(
                  // 96px 底部留白，避免固定按钮覆盖卡片底边。
                  padding: EdgeInsets.fromLTRB(
                    rpx(38),
                    rpx(6),
                    rpx(38),
                    rpx(96),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: rpx(30),
                    children: [_brand, _head, _valueCards, _howItWorks, _about],
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: EdgeInsets.fromLTRB(
                  rpx(38),
                  rpx(12),
                  rpx(38),
                  rpx(28),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: SoloButton(
                    label: '开始体验',
                    height: 50,
                    fontSize: 28,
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

  void _back(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go(homePath);
    }
  }

  Widget _topBar(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(rpx(16), rpx(8), rpx(26), 0),
    child: Row(
      children: [
        IconButton(
          tooltip: '返回',
          onPressed: () => _back(context),
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: rpx(28)),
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

  static final _brand = Align(
    alignment: Alignment.centerLeft,
    child: SoloPilotMascot(
      variant: MascotVariant.lockup,
      size: rpx(74),
      interactive: false,
    ),
  );

  static final _head = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: rpx(18),
    children: [
      Text.rich(
        TextSpan(
          text: '把时间卖个好价钱，\n',
          children: [
            const TextSpan(text: '把经营交给 '),
            TextSpan(
              text: 'AI 个人经营副驾',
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
      Text(
        'SoloPilot · 有余，是面向自由职业者、副业白领与独立技能者的独立第三方个人经营副驾。'
        '帮你算清每一单的真实有效时薪，排好黄金空闲档期，拦住隐性低薪与撞期坑单。',
        style: TextStyle(fontSize: rpx(26), height: 1.65, color: Pa.secondary),
      ),
    ],
  );

  static final _valueCards = Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: rpx(14),
    children: [
      _card(
        Icons.insights_rounded,
        '算清真实有效时薪',
        '把改稿、沟通与隐性工时算进去。¥1,200 的 3 小时改稿单，加上 2 轮改稿约 4.5 小时，'
            '真实时薪约 ¥267/h——高于 ¥200/h 底线 33%，再决定接不接。',
      ),
      _card(
        Icons.shield_outlined,
        '守住底线与排期',
        '含改稿时薪跌到约 ¥120/h、又和周六整块档期撞车的 600 元加急海报单，'
            '会被护栏拦住并给出委婉拒单/抬价话术；不点确认，绝不动你的排期。',
      ),
      _card(
        Icons.request_quote_outlined,
        '把尾款记成可执行提醒',
        '已交付的「品牌 Logo 升级项目」¥1,800.00 尾款在账本里待收；'
            '一句话就能生成礼貌催款话术，并把明日 10:00 的提醒写进日程。',
      ),
    ],
  );

  static Widget _card(IconData icon, String title, String body) => Container(
    padding: EdgeInsets.all(rpx(22)),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(rpx(22)),
      border: Border.all(color: const Color(0xffefece6)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: rpx(46),
          height: rpx(46),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xfffaf8f4),
            borderRadius: BorderRadius.circular(rpx(14)),
          ),
          child: Icon(icon, size: rpx(24), color: Pa.text),
        ),
        SizedBox(width: rpx(14)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(6),
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: rpx(25),
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
              Text(
                body,
                style: TextStyle(
                  fontSize: rpx(22),
                  height: 1.6,
                  color: Pa.secondary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  static final _howItWorks = Container(
    padding: EdgeInsets.all(rpx(22)),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(rpx(22)),
      border: Border.all(color: const Color(0xffefece6)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(12),
      children: [
        Text(
          '它是怎么工作的',
          style: TextStyle(
            fontSize: rpx(28),
            fontWeight: FontWeight.w700,
            color: Pa.text,
          ),
        ),
        _bullet('先建档：技能方向 → 每周可接时段 → 底线时薪与拒接红线，三步写进同一份经营档案。'),
        _bullet('再对话：你点下确认，排期和账本才真的改变；日程、任务、钱包与我的会一起更新。'),
        _bullet('自由输入会带上当前经营快照，交给 DeepSeek 生成简短建议；三个常用脚本走本地规则引擎，稳定出卡片。'),
        _bullet(
          '数据怎么连起来：五个 Tab、任务详情与对话卡片共用同一份本地 Store（持久化在当前浏览器），并按同一个 taskId 读取任务；因此金额、小时数与状态始终一致。官网「重置演示」会恢复初始预置。',
        ),
      ],
    ),
  );

  static Widget _bullet(String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.only(top: rpx(9)),
        child: Container(
          width: rpx(6),
          height: rpx(6),
          decoration: const BoxDecoration(
            color: Pa.primary,
            shape: BoxShape.circle,
          ),
        ),
      ),
      SizedBox(width: rpx(10)),
      Expanded(
        child: Text(
          text,
          style: TextStyle(fontSize: rpx(23), height: 1.6, color: Pa.secondary),
        ),
      ),
    ],
  );

  static Widget _paragraph(String text) => Text(
    text,
    style: TextStyle(fontSize: rpx(24), height: 1.75, color: Pa.secondary),
  );

  static final _about = Container(
    padding: EdgeInsets.all(rpx(22)),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(rpx(22)),
      border: Border.all(color: const Color(0xffefece6)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(16),
      children: [
        Text(
          '关于这个作品',
          style: TextStyle(
            fontSize: rpx(28),
            fontWeight: FontWeight.w700,
            color: Pa.text,
          ),
        ),
        _paragraph(
          '这是一个由我独立设计和推进的个人经营副驾产品演示。'
          '它不帮你「多接单」，而是站在个体真实时薪与时间价值一边：'
          '先算清一单值不值，再决定要不要写进排期。',
        ),
        _paragraph(
          '我负责产品设计、交互与经营数据，并主导了 Flutter H5 的实现；'
          'DeepSeek 只用于三个固定脚本之外的自由问答，API key 不进入 H5。'
          '所有任务、金额、日程、尾款与提醒都是虚构数据，保存在当前浏览器本地，'
          '「重置演示」会恢复到初始预置状态。',
        ),
        _paragraph(
          '演示中的林小满、客户名称、任务与金额均为虚构；'
          '不会真实接单、收款、发送消息或联系客户。请不要输入真实的姓名、手机号、证件号、银行卡号或密码。',
        ),
        _paragraph('如果你对产品设计、AI 交互或实现细节感兴趣，欢迎交流。'),
      ],
    ),
  );
}
