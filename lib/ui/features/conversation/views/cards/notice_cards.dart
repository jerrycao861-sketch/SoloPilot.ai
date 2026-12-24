import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/pa_icon.dart';
import '../../../../core/rpx.dart';
import 'card_style.dart';
import 'pa_catalog.dart' show CardScope;
import 'zhuanle/intake_cards.dart' show IntakeButton;
import 'zhuanle/zhuanle_catalog.dart' show SkillCardFrame;

/// 两张只说一件事、最多要一次点按的卡：修改设置前的确认、实名 / 定位提醒。

final _title = TextStyle(
  fontSize: rpx(30),
  fontWeight: FontWeight.w700,
  color: Pa.text,
);
final _line = TextStyle(fontSize: rpx(26), height: 1.6, color: Pa.secondary);

VoidCallback? _tap(BuildContext context, NodeAction? action) =>
    action == null || CardScope.maybeBusy(context)
    ? null
    : () => unawaited(action());

/// 改设置前的确认：逐行说明要改什么，确认后服务端才写入。
class ProposalReviewCard extends StatelessWidget {
  const ProposalReviewCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) => SkillCardFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(props.string('title') ?? '', style: _title),
        SizedBox(height: rpx(14)),
        for (final line in props.list('lines')) Text('$line', style: _line),
        if (props.string('state') != 'history')
          Padding(
            padding: EdgeInsets.only(top: rpx(30)),
            child: Row(
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Pa.secondary,
                    side: const BorderSide(color: Pa.divider),
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(rpx(22)),
                    ),
                  ),
                  onPressed: _tap(context, props.action('cancel')),
                  child: Text(props.string('cancelLabel') ?? ''),
                ),
                SizedBox(width: rpx(14)),
                Expanded(
                  child: IntakeButton(
                    text: props.string('confirmLabel') ?? '',
                    block: true,
                    height: rpx(78),
                    onPressed: _tap(context, props.action('confirm')),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// 实名 / 定位提醒；有页面可去才有按钮。
class VerifyCard extends StatelessWidget {
  const VerifyCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final action = props.action('action');
    if (props.string('variant') == 'find_work_identity') {
      return _FindWorkIdentityCard(
        status: props.string('body') ?? '未认证',
        onPressed: _tap(context, action),
        showAction: action != null,
      );
    }
    return SkillCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(props.string('title') ?? '', style: _title),
          SizedBox(height: rpx(14)),
          Text(props.string('body') ?? '', style: _line),
          if (action != null)
            Padding(
              padding: EdgeInsets.only(top: rpx(30)),
              child: IntakeButton(
                text: props.string('actionLabel') ?? '',
                block: true,
                height: rpx(78),
                onPressed: _tap(context, action),
              ),
            ),
        ],
      ),
    );
  }
}

/// 找活流程里的实名认证卡：状态徽标 + 两步说明 + 去实名认证。
class _FindWorkIdentityCard extends StatelessWidget {
  const _FindWorkIdentityCard({
    required this.status,
    required this.onPressed,
    required this.showAction,
  });

  final String status;
  final VoidCallback? onPressed;
  final bool showAction;

  @override
  Widget build(BuildContext context) => SkillCardFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: rpx(22),
      children: [
        // 标题直接说状态（不再另挂「未认证」标签）；图标不带底色（2026-12-09 用户定）。
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: rpx(7),
          children: [
            Row(
              spacing: rpx(15),
              children: [
                PaIcon(Icons.badge_outlined, size: rpx(41), color: Pa.primary),
                Expanded(
                  child: Text(
                    status == '已认证' ? '已实名认证' : '还未完成实名认证',
                    style: _title,
                  ),
                ),
              ],
            ),
            // 引导语和标题文字左对齐（让出图标 22 + 间距 8），紧跟在标题下面。
            if (showAction)
              Padding(
                padding: EdgeInsets.only(left: rpx(56)),
                child: Text(
                  '先准备好本人身份信息，跟着下面两步来：',
                  style: TextStyle(
                    fontSize: rpx(24),
                    height: 1.5,
                    color: Pa.secondary,
                  ),
                ),
              ),
          ],
        ),
        // 认证通过：脱敏显示本人的姓名和证件号（APP 自己读实名资料，不经过会话）。
        if (status == '已认证') const _VerifiedIdentity(),
        if (showAction) ...[
          // 两步竖向指引（轻量时间轴）放在极浅紫底的圆角块里，和紫色图标、按钮同一色系（2026-12-09 用户选 A1）。
          Container(
            padding: EdgeInsets.all(rpx(26)),
            decoration: BoxDecoration(
              color: _stepsBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              children: [
                _IdentityStep('1', '填写身份信息', '真实姓名、身份证号', last: false),
                _IdentityStep('2', '刷脸核验', '按页面提示完成本人认证', last: true),
              ],
            ),
          ),
          const SizedBox(height: 4),
          IntakeButton(
            text: '去实名认证',
            block: true,
            height: rpx(82),
            onPressed: onPressed,
          ),
        ],
      ],
    ),
  );
}

/// 实名卡步骤区的底色：比 primary1 再浅一档。
const _stepsBackground = Color(0xfff8f6ff);

/// 姓名只露最后一个字：王磊 → *磊。
String maskName(String name) {
  final chars = name.trim().characters.toList();
  if (chars.isEmpty) return '';
  if (chars.length == 1) return '*';
  return '${'*' * (chars.length - 1)}${chars.last}';
}

/// 证件号露前 3 位和后 4 位：310101199001011234 → 310***********1234。
String maskIdCard(String card) {
  final text = card.trim();
  if (text.length <= 7) return '*' * text.length;
  return '${text.substring(0, 3)}${'*' * (text.length - 7)}${text.substring(text.length - 4)}';
}

class _VerifiedIdentity extends StatefulWidget {
  const _VerifiedIdentity();

  @override
  State<_VerifiedIdentity> createState() => _VerifiedIdentityState();
}

class _VerifiedIdentityState extends State<_VerifiedIdentity> {
  Future<Map<String, dynamic>>? _info;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final load = context
        .dependOnInheritedWidgetOfExactType<CardScope>()
        ?.realname;
    _info ??= load?.call().catchError((Object _) => <String, dynamic>{});
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _info,
    builder: (context, snapshot) {
      final info = snapshot.data ?? const {};
      final name = maskName('${info['name'] ?? ''}');
      final card = maskIdCard('${info['cardNum'] ?? ''}');
      // 读不到就只留标题，不显示空行。
      if (name.isEmpty && card.isEmpty) return const SizedBox.shrink();
      return Container(
        padding: EdgeInsets.only(top: rpx(19)),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Pa.divider)),
        ),
        child: Column(
          spacing: rpx(15),
          children: [
            if (name.isNotEmpty) _IdentityRow('真实姓名', name),
            if (card.isNotEmpty) _IdentityRow('身份证号', card),
          ],
        ),
      );
    },
  );
}

class _IdentityRow extends StatelessWidget {
  const _IdentityRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        label,
        style: TextStyle(fontSize: rpx(26), color: Pa.secondary),
      ),
      const Spacer(),
      Text(
        value,
        style: TextStyle(
          fontSize: rpx(26),
          color: Pa.text,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}

class _IdentityStep extends StatelessWidget {
  const _IdentityStep(
    this.number,
    this.title,
    this.subtitle, {
    required this.last,
  });

  final String number;
  final String title;
  final String subtitle;

  /// 最后一步下面不再画连线。
  final bool last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: rpx(22),
      children: [
        SizedBox(
          width: 20,
          child: Column(
            children: [
              // 细描边小圆圈编号，不抢标题和按钮。
              Container(
                width: 18,
                height: 18,
                margin: EdgeInsets.only(top: rpx(4)),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Pa.primary, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  number,
                  style: TextStyle(
                    color: Pa.primary,
                    fontSize: rpx(21),
                    height: 1,
                  ),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 1.5,
                    margin: EdgeInsets.symmetric(vertical: 3),
                    color: Pa.primary3,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: rpx(4),
              children: [
                Text(
                  title,
                  style: _title.copyWith(fontSize: rpx(26), height: 1.5),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: rpx(22),
                    height: 1.5,
                    color: Pa.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class SystemNoticeCard extends StatelessWidget {
  const SystemNoticeCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final action = props.action('action');
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: rpx(7),
      children: [
        Text(props.string('title') ?? '', style: _title),
        Text(props.string('body') ?? '', style: _line),
      ],
    );
    return SkillCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: rpx(19),
        children: [
          Row(
            spacing: rpx(11),
            children: [
              PaIcon(
                Icons.notifications_none,
                size: rpx(30),
                color: Pa.primary,
              ),
              Expanded(
                child: Text(
                  '系统消息',
                  style: TextStyle(color: Pa.primary, fontSize: rpx(22)),
                ),
              ),
              Text(
                props.string('time') ?? '',
                style: TextStyle(color: Pa.muted, fontSize: rpx(22)),
              ),
            ],
          ),
          if (action == null)
            text
          else
            Material(
              color: Pa.primary1,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _tap(context, action),
                child: Padding(
                  padding: EdgeInsets.all(rpx(19)),
                  child: Row(
                    spacing: rpx(15),
                    children: [
                      Expanded(child: text),
                      PaIcon(
                        Icons.chevron_right,
                        size: rpx(30),
                        color: Pa.secondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Pa.divider)),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: _tap(context, props.action('more')),
                child: SizedBox(
                  height: 44,
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      '查看更多 ›',
                      style: TextStyle(color: Pa.primary, fontSize: rpx(26)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
