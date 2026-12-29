import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/rpx.dart';
import '../../../data/solo_store.dart';
import 'solo_ui.dart';

class _CopyChip extends StatefulWidget {
  const _CopyChip({required this.text, this.label = '复制话术'});
  final String text;
  final String label;

  @override
  State<_CopyChip> createState() => _CopyChipState();
}

class _CopyChipState extends State<_CopyChip> {
  bool _copied = false;
  Timer? _timer;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: _copied ? '已复制' : widget.label,
    child: InkWell(
      onTap: _copy,
      borderRadius: BorderRadius.circular(rpx(12)),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: rpx(16), vertical: rpx(10)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(rpx(12)),
          border: Border.all(color: SoloColor.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _copied ? Icons.check_rounded : Icons.copy_rounded,
              size: rpx(22),
              color: _copied ? SoloColor.teal : SoloColor.secondary,
            ),
            SizedBox(width: rpx(6)),
            Text(
              _copied ? '已复制' : widget.label,
              style: TextStyle(
                fontSize: rpx(21),
                fontWeight: FontWeight.w600,
                color: _copied ? SoloColor.teal : SoloColor.ink,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The pure-white "机会体检与排期提案" card. Teal = true hourly rate,
/// coral = incoming quote, tabular figures throughout.
class OpportunityCard extends StatelessWidget {
  const OpportunityCard({
    super.key,
    required this.message,
    required this.onConfirm,
    required this.onDismiss,
    required this.onOpenTask,
  });

  final SoloChatMessage message;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;
  final VoidCallback onOpenTask;

  @override
  Widget build(BuildContext context) {
    final d = message.data;
    final state = '${d['state'] ?? 'pending'}';
    final rate = (d['hourlyRate'] as num?)?.toInt() ?? 0;
    final delta = (d['deltaPct'] as num?)?.toInt() ?? 0;
    final total = (d['totalHours'] as num?)?.toDouble() ?? 0;
    final price = (d['price'] as num?)?.toDouble() ?? 0;
    final base = (d['baseHours'] as num?)?.toDouble() ?? 0;
    final revisions = (d['revisions'] as num?)?.toInt() ?? 0;
    final slot = '${d['slotLabel'] ?? ''}';
    final minRate = (d['minRate'] as num?)?.toInt() ?? 200;
    final pill = switch (state) {
      'confirmed' => ('已写入周六排期', SoloColor.green, SoloColor.greenSoft),
      'dismissed' => ('已暂不安排', SoloColor.secondary, SoloColor.soft),
      _ => ('待你确认', SoloColor.goldInk, SoloColor.goldSoft),
    };
    return Container(
      key: ValueKey(message.id),
      decoration: soloCard(radius: 24),
      padding: EdgeInsets.all(rpx(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: rpx(36),
                height: rpx(36),
                decoration: BoxDecoration(
                  color: SoloColor.tealSoft,
                  borderRadius: BorderRadius.circular(rpx(11)),
                ),
                child: Icon(
                  Icons.insights_rounded,
                  size: rpx(21),
                  color: SoloColor.teal,
                ),
              ),
              SizedBox(width: rpx(10)),
              Expanded(
                child: Text(
                  '${d['title'] ?? '机会体检与排期提案'}',
                  style: TextStyle(
                    fontSize: rpx(26),
                    fontWeight: FontWeight.w800,
                    color: SoloColor.ink,
                  ),
                ),
              ),
              SoloPill(pill.$1, fg: pill.$2, bg: pill.$3),
            ],
          ),
          SizedBox(height: rpx(22)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Metric(
                  label: '真实有效时薪',
                  value: '¥$rate',
                  suffix: '/h',
                  color: SoloColor.teal,
                  note: '高于底线 +$delta%',
                  noteColor: SoloColor.teal,
                ),
              ),
              Container(width: 1, height: rpx(80), color: SoloColor.hairline),
              Expanded(
                child: _Metric(
                  label: '真实总投入',
                  value: hourText(total),
                  suffix: 'h',
                  color: SoloColor.ink,
                  note: '${hourText(base)}h + $revisions 轮改稿',
                ),
              ),
              Container(width: 1, height: rpx(80), color: SoloColor.hairline),
              Expanded(
                child: _Metric(
                  label: '本单报价',
                  value: '+${yuan(price, cents: false)}',
                  color: SoloColor.coral,
                  note: '到账 ${yuan(price)}',
                ),
              ),
            ],
          ),
          SizedBox(height: rpx(20)),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: rpx(16),
              vertical: rpx(13),
            ),
            decoration: BoxDecoration(
              color: SoloColor.soft,
              borderRadius: BorderRadius.circular(rpx(14)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: rpx(7),
              children: [
                _Line(
                  icon: Icons.event_available_rounded,
                  color: SoloColor.teal,
                  text: '$slot 空闲无冲突，完整档期刚好放得下',
                ),
                _Line(
                  icon: Icons.balance_rounded,
                  color: SoloColor.muted,
                  text:
                      '按你的底线 ¥$minRate/h 判断 · ${state == 'pending' ? '写入前不会改你的日程' : (state == 'confirmed' ? '已真实写入 Store · 日程/任务同步' : '未写入任何日程')}',
                ),
              ],
            ),
          ),
          SizedBox(height: rpx(20)),
          if (state == 'pending') ...[
            Row(
              children: [
                Expanded(
                  child: SoloButton(
                    label: '暂不安排',
                    kind: SoloButtonKind.outline,
                    onPressed: onDismiss,
                    height: 46,
                    fontSize: 23,
                  ),
                ),
                SizedBox(width: rpx(12)),
                Expanded(
                  flex: 2,
                  child: SoloButton(
                    label: '确认写入周六排期',
                    onPressed: onConfirm,
                    height: 46,
                    fontSize: 23,
                  ),
                ),
              ],
            ),
          ] else if (state == 'confirmed')
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: rpx(24),
                        color: SoloColor.green,
                      ),
                      SizedBox(width: rpx(8)),
                      Text(
                        '已写入周六排期',
                        style: TextStyle(
                          fontSize: rpx(23),
                          fontWeight: FontWeight.w700,
                          color: SoloColor.green,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onOpenTask,
                  style: TextButton.styleFrom(
                    foregroundColor: SoloColor.ink,
                    padding: EdgeInsets.symmetric(horizontal: rpx(10)),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '查看详情',
                        style: TextStyle(
                          fontSize: rpx(23),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: rpx(24)),
                    ],
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Icon(
                  Icons.remove_circle_outline,
                  size: rpx(22),
                  color: SoloColor.muted,
                ),
                SizedBox(width: rpx(6)),
                Text(
                  '已暂不安排 · 未写入排期',
                  style: TextStyle(
                    fontSize: rpx(22),
                    color: SoloColor.secondary,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.suffix,
    this.color = SoloColor.ink,
    this.note,
    this.noteColor,
  });
  final String label, value;
  final String? suffix;
  final Color color;
  final String? note;
  final Color? noteColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: rpx(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: rpx(18),
            color: SoloColor.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: rpx(5)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: tabular(
                    size: 38,
                    weight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ),
            if (suffix != null)
              Text(
                suffix!,
                style: tabular(size: 19, weight: FontWeight.w600, color: color),
              ),
          ],
        ),
        if (note != null)
          Padding(
            padding: EdgeInsets.only(top: rpx(5)),
            child: Text(
              note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: rpx(17.5),
                color: noteColor ?? SoloColor.muted,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: rpx(20), color: color),
      SizedBox(width: rpx(8)),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontSize: rpx(21),
            height: 1.45,
            color: SoloColor.secondary,
          ),
        ),
      ),
    ],
  );
}

/// The red-left-bar guardrail card. It never writes a task; it explains the
/// two reasons, offers a ready-to-copy polite refusal/raise script, and lets
/// the user explicitly keep their original schedule.
class GuardrailCard extends StatelessWidget {
  const GuardrailCard({
    super.key,
    required this.message,
    required this.onGenerateScript,
    required this.onKeep,
  });

  final SoloChatMessage message;
  final VoidCallback onGenerateScript;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final d = message.data;
    final state = '${d['state'] ?? 'blocked'}';
    final reasons = [for (final r in (d['reasons'] as List? ?? const [])) '$r'];
    final rate = (d['hourlyRate'] as num?)?.toInt() ?? 120;
    final gap = (d['gapPct'] as num?)?.toInt() ?? 40;
    final total = (d['totalHours'] as num?)?.toDouble() ?? 5;
    final minRate = (d['minRate'] as num?)?.toInt() ?? 200;
    final scriptShown = d['scriptShown'] == true || state == 'script';
    final kept = state == 'kept';
    final pill = kept
        ? ('已保持原排期', SoloColor.secondary, SoloColor.soft)
        : ('guarding · 已拦截', SoloColor.red, SoloColor.redSoft);
    return Container(
      key: ValueKey(message.id),
      decoration: soloCard(radius: 24)
          .copyWith(border: Border.all(color: SoloColor.hairline, width: 1)),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3.5, color: SoloColor.red),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  rpx(24),
                  rpx(26),
                  rpx(26),
                  rpx(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: rpx(36),
                          height: rpx(36),
                          decoration: BoxDecoration(
                            color: SoloColor.redSoft,
                            borderRadius: BorderRadius.circular(rpx(11)),
                          ),
                          child: Icon(
                            Icons.shield_outlined,
                            size: rpx(22),
                            color: SoloColor.red,
                          ),
                        ),
                        SizedBox(width: rpx(10)),
                        Expanded(
                          child: Text(
                            '${d['title'] ?? '护栏已拦截'}',
                            style: TextStyle(
                              fontSize: rpx(26),
                              fontWeight: FontWeight.w800,
                              color: SoloColor.ink,
                            ),
                          ),
                        ),
                        SoloPill(pill.$1, fg: pill.$2, bg: pill.$3),
                      ],
                    ),
                    SizedBox(height: rpx(10)),
                    Text(
                      '${d['quoteTitle'] ?? '600 元加急海报单'} · ${d['requestedLabel'] ?? '周六 15:00–17:00'}',
                      style: tabular(
                        size: 24,
                        weight: FontWeight.w700,
                        color: SoloColor.ink,
                      ),
                    ),
                    SizedBox(height: rpx(14)),
                    for (var i = 0; i < reasons.length; i++)
                      Padding(
                        padding: EdgeInsets.only(bottom: rpx(10)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: rpx(30),
                              height: rpx(30),
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: SoloColor.red,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${i + 1}',
                                style: tabular(
                                  size: 17,
                                  weight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            SizedBox(width: rpx(10)),
                            Expanded(
                              child: Text(
                                reasons[i],
                                style: TextStyle(
                                  fontSize: rpx(22),
                                  color: SoloColor.ink,
                                  height: 1.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(height: rpx(8)),
                    Row(
                      children: [
                        Expanded(
                          child: _Stat(
                            '折算时薪',
                            '¥$rate/h',
                            color: SoloColor.red,
                          ),
                        ),
                        Expanded(child: _Stat('含改稿投入', '${hourText(total)}h')),
                        Expanded(
                          child: _Stat('低于底线', '-$gap%', color: SoloColor.red),
                        ),
                      ],
                    ),
                    SizedBox(height: rpx(6)),
                    Text(
                      '底线 ¥$minRate/h · 原排期未被修改',
                      style: TextStyle(
                        fontSize: rpx(19),
                        color: SoloColor.muted,
                      ),
                    ),
                    if (scriptShown) ...[
                      SizedBox(height: rpx(16)),
                      Container(
                        padding: EdgeInsets.all(rpx(18)),
                        decoration: BoxDecoration(
                          color: SoloColor.redSoft,
                          borderRadius: BorderRadius.circular(rpx(16)),
                          border: Border.all(
                            color: SoloColor.red.withValues(alpha: .14),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: rpx(20),
                                  color: SoloColor.red,
                                ),
                                SizedBox(width: rpx(6)),
                                Text(
                                  '可直接复制的委婉拒单 / 抬价话术',
                                  style: TextStyle(
                                    fontSize: rpx(20),
                                    color: SoloColor.red,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                _CopyChip(text: '${d['script'] ?? ''}'),
                              ],
                            ),
                            SizedBox(height: rpx(12)),
                            Text(
                              '${d['script'] ?? ''}',
                              style: TextStyle(
                                fontSize: rpx(22),
                                height: 1.65,
                                color: SoloColor.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: rpx(16)),
                    ],
                    if (!kept) ...[
                      if (!scriptShown)
                        Row(
                          children: [
                            Expanded(
                              child: SoloButton(
                                label: '生成委婉拒单话术',
                                kind: SoloButtonKind.outline,
                                onPressed: onGenerateScript,
                                height: 46,
                                fontSize: 22,
                              ),
                            ),
                            SizedBox(width: rpx(12)),
                            Expanded(
                              child: SoloButton(
                                label: '保持原排期',
                                onPressed: onKeep,
                                height: 46,
                                fontSize: 22,
                              ),
                            ),
                          ],
                        )
                      else
                        SoloButton(
                          label: '保持原排期',
                          kind: SoloButtonKind.outline,
                          onPressed: onKeep,
                          height: 46,
                          fontSize: 22,
                        ),
                    ] else
                      Row(
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: rpx(22),
                            color: SoloColor.secondary,
                          ),
                          SizedBox(width: rpx(8)),
                          Text(
                            '已保持原排期 · 未写入日程，也没有改动账本',
                            style: TextStyle(
                              fontSize: rpx(21),
                              color: SoloColor.secondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.color = SoloColor.ink});
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(fontSize: rpx(18), color: SoloColor.muted),
      ),
      SizedBox(height: rpx(4)),
      Text(
        value,
        style: tabular(size: 26, weight: FontWeight.w800, color: color),
      ),
    ],
  );
}

/// Pure-white arrears recovery card. The amount and due label are read from
/// the canonical Store; the reminder button writes tomorrow 10:00 into the
/// real schedule/reminders list.
class ArrearsCard extends StatelessWidget {
  const ArrearsCard({
    super.key,
    required this.message,
    required this.paid,
    required this.onSetReminder,
    required this.onOpenTask,
    required this.onOpenSchedule,
  });

  final SoloChatMessage message;
  final bool paid;
  final VoidCallback onSetReminder;
  final VoidCallback onOpenTask;
  final VoidCallback onOpenSchedule;

  @override
  Widget build(BuildContext context) {
    final d = message.data;
    final state = paid ? 'paid' : '${d['state'] ?? 'open'}';
    final reminded = state == 'reminded';
    final amount = (d['amount'] as num?)?.toDouble() ?? 1800;
    final script = '${d['script'] ?? ''}';
    final pill = paid
        ? ('已到账', SoloColor.green, SoloColor.greenSoft)
        : reminded
        ? ('已设提醒', SoloColor.teal, SoloColor.tealSoft)
        : ('到期催收', SoloColor.coral, SoloColor.coralSoft);
    return Container(
      key: ValueKey(message.id),
      decoration: soloCard(radius: 24),
      padding: EdgeInsets.all(rpx(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: rpx(36),
                height: rpx(36),
                decoration: BoxDecoration(
                  color: SoloColor.coralSoft,
                  borderRadius: BorderRadius.circular(rpx(11)),
                ),
                child: Icon(
                  Icons.request_quote_outlined,
                  size: rpx(21),
                  color: SoloColor.coral,
                ),
              ),
              SizedBox(width: rpx(10)),
              Expanded(
                child: Text(
                  '${d['title'] ?? '尾款催收行动卡'}',
                  style: TextStyle(
                    fontSize: rpx(26),
                    fontWeight: FontWeight.w800,
                    color: SoloColor.ink,
                  ),
                ),
              ),
              SoloPill(pill.$1, fg: pill.$2, bg: pill.$3),
            ],
          ),
          SizedBox(height: rpx(18)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d['project'] ?? '品牌 Logo 升级项目'}',
                      style: TextStyle(
                        fontSize: rpx(25),
                        fontWeight: FontWeight.w700,
                        color: SoloColor.ink,
                      ),
                    ),
                    SizedBox(height: rpx(6)),
                    Text(
                      '${d['client'] ?? '小红书老客'} · ${d['dueLabel'] ?? '上周交付'} · 已交付待收尾款',
                      style: TextStyle(
                        fontSize: rpx(20),
                        height: 1.5,
                        color: SoloColor.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: rpx(12)),
              Text(
                yuan(amount),
                style: tabular(
                  size: 44,
                  weight: FontWeight.w800,
                  color: SoloColor.coral,
                ),
              ),
            ],
          ),
          SizedBox(height: rpx(18)),
          Container(
            padding: EdgeInsets.all(rpx(18)),
            decoration: BoxDecoration(
              color: SoloColor.soft,
              borderRadius: BorderRadius.circular(rpx(16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.chat_rounded,
                      size: rpx(20),
                      color: SoloColor.secondary,
                    ),
                    SizedBox(width: rpx(6)),
                    Expanded(
                      child: Text(
                        '礼貌催款话术 · 可直接复制发送',
                        style: TextStyle(
                          fontSize: rpx(20),
                          fontWeight: FontWeight.w700,
                          color: SoloColor.secondary,
                        ),
                      ),
                    ),
                    _CopyChip(text: script, label: '复制催款话术'),
                  ],
                ),
                SizedBox(height: rpx(12)),
                Text(
                  script,
                  style: TextStyle(
                    fontSize: rpx(22),
                    height: 1.65,
                    color: SoloColor.ink,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: rpx(18)),
          if (paid)
            Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: rpx(24),
                  color: SoloColor.green,
                ),
                SizedBox(width: rpx(8)),
                Expanded(
                  child: Text(
                    '尾款已到账，无需再催收',
                    style: TextStyle(
                      fontSize: rpx(22),
                      fontWeight: FontWeight.w700,
                      color: SoloColor.green,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onOpenTask,
                  child: Text(
                    '查看详情',
                    style: TextStyle(fontSize: rpx(22), color: SoloColor.ink),
                  ),
                ),
              ],
            )
          else ...[
            if (reminded)
              Row(
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    size: rpx(23),
                    color: SoloColor.teal,
                  ),
                  SizedBox(width: rpx(8)),
                  Expanded(
                    child: Text(
                      '已设提醒 · ${d['reminderLabel'] ?? '明日 10:00'}',
                      style: TextStyle(
                        fontSize: rpx(22),
                        fontWeight: FontWeight.w700,
                        color: SoloColor.teal,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenSchedule,
                    style: TextButton.styleFrom(
                      foregroundColor: SoloColor.ink,
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      '查看日程',
                      style: TextStyle(
                        fontSize: rpx(22),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              )
            else
              SoloButton(
                label: '加入明日 10:00 催收提醒',
                icon: Icons.notifications_active_outlined,
                onPressed: onSetReminder,
                height: 48,
                fontSize: 24,
              ),
            SizedBox(height: rpx(10)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onOpenTask,
                style: TextButton.styleFrom(
                  foregroundColor: SoloColor.secondary,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '查看 ${d['project'] ?? '品牌 Logo 升级项目'} 详情 ›',
                  style: TextStyle(fontSize: rpx(21)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
