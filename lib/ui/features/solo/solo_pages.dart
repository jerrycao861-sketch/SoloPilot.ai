import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/rpx.dart';
import '../../../data/solo_store.dart';
import 'solo_ui.dart';

Color _taskPillFg(String s) => switch (s) {
  taskPendingConfirm => SoloColor.goldInk,
  taskScheduled => SoloColor.teal,
  taskInProgress => SoloColor.coral,
  taskAwaitingSettlement => SoloColor.coral,
  taskSettled => SoloColor.green,
  _ => SoloColor.secondary,
};

Color _taskPillBg(String s) => switch (s) {
  taskPendingConfirm => SoloColor.goldSoft,
  taskScheduled => SoloColor.tealSoft,
  taskInProgress => SoloColor.coralSoft,
  taskAwaitingSettlement => SoloColor.coralSoft,
  taskSettled => SoloColor.greenSoft,
  _ => SoloColor.soft,
};

class _CapacityCard extends StatelessWidget {
  const _CapacityCard({
    required this.store,
    required this.onAdjust,
    required this.onDelegation,
  });
  final SoloStore store;
  final VoidCallback onAdjust;
  final VoidCallback onDelegation;

  @override
  Widget build(BuildContext context) {
    final total = store.delegatedHours;
    final assigned = store.assignedHours;
    final unassigned = store.unassignedHours;
    return Container(
      decoration: soloCard(radius: 24),
      padding: EdgeInsets.all(rpx(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '每周可接 · 我的委托',
                      style: TextStyle(
                        fontSize: rpx(20),
                        color: SoloColor.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: rpx(4)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          hourText(total),
                          style: tabular(
                            size: 54,
                            weight: FontWeight.w800,
                            color: SoloColor.ink,
                          ),
                        ),
                        SizedBox(width: rpx(6)),
                        Text(
                          '小时 / 周',
                          style: TextStyle(
                            fontSize: rpx(23),
                            fontWeight: FontWeight.w600,
                            color: SoloColor.secondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onDelegation,
                style: TextButton.styleFrom(
                  foregroundColor: SoloColor.ink,
                  padding: EdgeInsets.symmetric(horizontal: rpx(8)),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '查看我的委托 ›',
                  style: TextStyle(
                    fontSize: rpx(21),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: rpx(14)),
          Row(
            children: [
              Expanded(
                child: _CapStat(
                  label: '已安排',
                  value: '${hourText(assigned)} 小时',
                  color: SoloColor.ink,
                ),
              ),
              Container(width: 1, height: rpx(42), color: SoloColor.hairline),
              Expanded(
                child: _CapStat(
                  label: '待安排',
                  value: '${hourText(unassigned)} 小时',
                  color: SoloColor.teal,
                ),
              ),
              Container(width: 1, height: rpx(42), color: SoloColor.hairline),
              Expanded(
                child: _CapStat(
                  label: '底线时薪',
                  value: '${yuan(store.minHourlyRate, cents: false)}/h',
                  color: SoloColor.ink,
                ),
              ),
            ],
          ),
          SizedBox(height: rpx(12)),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: total <= 0 ? 0 : (assigned / total).clamp(0, 1),
              minHeight: rpx(7),
              backgroundColor: SoloColor.soft,
              color: SoloColor.ink,
            ),
          ),
          SizedBox(height: rpx(8)),
          Text(
            '已安排 + 待安排 = ${hourText(total)} 小时；时段来自我的委托',
            style: TextStyle(fontSize: rpx(19), color: SoloColor.muted),
          ),
          SizedBox(height: rpx(14)),
          Wrap(
            spacing: rpx(8),
            runSpacing: rpx(8),
            children: [
              for (final slot in store.sortedWeeklySlots) SoloPill(slot.label),
            ],
          ),
          SizedBox(height: rpx(16)),
          SoloButton(
            label: '调整可接活时间',
            kind: SoloButtonKind.outline,
            icon: Icons.edit_calendar_outlined,
            onPressed: onAdjust,
            height: 44,
            fontSize: 22,
          ),
        ],
      ),
    );
  }
}

class _CapStat extends StatelessWidget {
  const _CapStat({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Text(
        label,
        style: TextStyle(fontSize: rpx(18), color: SoloColor.muted),
      ),
      SizedBox(height: rpx(4)),
      Text(
        value,
        style: tabular(size: 24, weight: FontWeight.w800, color: color),
      ),
    ],
  );
}

/// Schedule tab: weekly delegation summary, reminders and every upcoming task
/// in strict start-time order.
class SoloSchedulePage extends StatelessWidget {
  const SoloSchedulePage({
    super.key,
    required this.store,
    required this.onOpenTask,
    required this.onAdjust,
    required this.onDelegation,
  });

  final SoloStore store;
  final void Function(String taskId) onOpenTask;
  final VoidCallback onAdjust;
  final VoidCallback onDelegation;

  @override
  Widget build(BuildContext context) {
    final upcoming = store.upcomingTasks;
    final reminders = store.sortedReminders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoloTopBar(title: '日程', subtitle: '把时间花在真正值钱的事上'),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(40)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CapacityCard(
                  store: store,
                  onAdjust: onAdjust,
                  onDelegation: onDelegation,
                ),
                if (reminders.isNotEmpty) ...[
                  SizedBox(height: rpx(26)),
                  const SoloSectionTitle('提醒'),
                  for (final r in reminders) _ReminderRow(reminder: r),
                ],
                SizedBox(height: rpx(26)),
                SoloSectionTitle(
                  '接下来',
                  trailing: Text(
                    '${upcoming.length} 项 · 按开始时间排序',
                    style: TextStyle(fontSize: rpx(19), color: SoloColor.muted),
                  ),
                ),
                if (upcoming.isEmpty)
                  Container(
                    decoration: soloCard(radius: 20),
                    padding: EdgeInsets.all(rpx(26)),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_outlined,
                          size: rpx(42),
                          color: SoloColor.muted,
                        ),
                        SizedBox(height: rpx(10)),
                        Text(
                          '接下来还没有已确认的排期',
                          style: TextStyle(
                            fontSize: rpx(24),
                            fontWeight: FontWeight.w700,
                            color: SoloColor.ink,
                          ),
                        ),
                        SizedBox(height: rpx(6)),
                        Text(
                          '和有余额度聊聊，或者调整可接时间，把空档留给值得的单。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: rpx(21),
                            color: SoloColor.muted,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final t in upcoming)
                    Padding(
                      padding: EdgeInsets.only(bottom: rpx(12)),
                      child: SoloTaskTile(
                        task: t,
                        showTime: true,
                        onTap: () => onOpenTask(t.id),
                      ),
                    ),
                SizedBox(height: rpx(10)),
                Text(
                  '所有日程、任务与详情读取同一个 taskId；没有额外的离线副本。',
                  style: TextStyle(fontSize: rpx(18), color: SoloColor.muted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({required this.reminder});
  final SoloReminder reminder;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(bottom: rpx(10)),
    padding: EdgeInsets.all(rpx(18)),
    decoration: BoxDecoration(
      color: SoloColor.tealSoft,
      borderRadius: BorderRadius.circular(rpx(18)),
      border: Border.all(color: SoloColor.teal.withValues(alpha: .16)),
    ),
    child: Row(
      children: [
        Icon(
          Icons.notifications_active_outlined,
          size: rpx(26),
          color: SoloColor.teal,
        ),
        SizedBox(width: rpx(12)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reminder.title,
                style: TextStyle(
                  fontSize: rpx(23),
                  fontWeight: FontWeight.w700,
                  color: SoloColor.ink,
                ),
              ),
              SizedBox(height: rpx(4)),
              Text(
                '${reminder.detail} · ${_reminderTime(reminder.at)}',
                style: TextStyle(fontSize: rpx(20), color: SoloColor.secondary),
              ),
            ],
          ),
        ),
        SoloPill('已设提醒', fg: SoloColor.teal, bg: Colors.white),
      ],
    ),
  );
}

String _pad2(int n) => n.toString().padLeft(2, '0');

String _reminderTime(DateTime at) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  final diff = day.difference(today).inDays;
  final label = diff == 0
      ? '今天'
      : diff == 1
      ? '明天'
      : '${at.month} 月 ${at.day} 日';
  return '$label ${_pad2(at.hour)}:${_pad2(at.minute)}';
}

/// Shared task row for 日程 / 任务 / 账单等; subtitle is always
/// "客户来源 · 折算 ¥N/h" and never the user's own name.
class SoloTaskTile extends StatelessWidget {
  const SoloTaskTile({
    super.key,
    required this.task,
    required this.onTap,
    this.showTime = false,
    this.trailing,
  });
  final SoloTask task;
  final VoidCallback onTap;
  final bool showTime;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final time = taskWhenFor(task);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(rpx(22)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(rpx(22)),
        child: Container(
          padding: EdgeInsets.all(rpx(20)),
          decoration: soloCard(radius: 22).copyWith(boxShadow: const []),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SoloTaskMark(label: task.title.characters.first),
              SizedBox(width: rpx(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            style: TextStyle(
                              fontSize: rpx(25),
                              fontWeight: FontWeight.w700,
                              color: SoloColor.ink,
                              height: 1.3,
                            ),
                          ),
                        ),
                        SizedBox(width: rpx(8)),
                        SoloPill(
                          taskStatusLabel(task.status),
                          fg: _taskPillFg(task.status),
                          bg: _taskPillBg(task.status),
                        ),
                      ],
                    ),
                    SizedBox(height: rpx(7)),
                    Text(
                      '${task.source} · 折算 ¥${task.hourlyRate.round()}/h',
                      style: TextStyle(
                        fontSize: rpx(20),
                        color: SoloColor.secondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: rpx(7)),
                    Row(
                      children: [
                        Icon(
                          showTime
                              ? Icons.schedule_rounded
                              : Icons.person_outline_rounded,
                          size: rpx(20),
                          color: SoloColor.muted,
                        ),
                        SizedBox(width: rpx(5)),
                        Expanded(
                          child: Text(
                            showTime ? time : '${task.client} · $time',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: rpx(20),
                              color: SoloColor.secondary,
                            ),
                          ),
                        ),
                        SizedBox(width: rpx(8)),
                        Text(
                          yuan(task.price),
                          style: tabular(
                            size: 24,
                            weight: FontWeight.w800,
                            color:
                                task.status == taskSettled ||
                                    task.status == taskAwaitingSettlement
                                ? SoloColor.coral
                                : SoloColor.ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// A tiny local time formatter so tiles don't need a BuildContext clock.
String taskWhenFor(SoloTask t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  if (t.start != null) {
    final end =
        t.end ?? t.start!.add(Duration(minutes: (t.hours * 60).round()));
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(t.start!.year, t.start!.month, t.start!.day);
    final diff = day.difference(today).inDays;
    final label = diff == 0
        ? '今天'
        : diff == 1
        ? '明天'
        : '${t.start!.month} 月 ${t.start!.day} 日';
    return '$label ${_pad2(t.start!.hour)}:${_pad2(t.start!.minute)}–${_pad2(end.hour)}:${_pad2(end.minute)}';
  }
  if (t.status == taskAwaitingSettlement) {
    final d = t.deliveredAt ?? n;
    final diff = DateTime(
      n.year,
      n.month,
      n.day,
    ).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (diff == 0) return '今天交付 · 待结算';
    if (diff == 1) return '昨天交付 · 待结算';
    if (diff <= 14) return '上周交付 · 待结算';
    return '${d.month} 月 ${d.day} 日交付 · 待结算';
  }
  if (t.status == taskSettled) {
    final d = t.paidAt ?? n;
    if (d.year == n.year && d.month == n.month) return '本月 ${d.day} 日已到账';
    return '${d.month} 月 ${d.day} 日已到账';
  }
  return '时间待定';
}

/// Tasks tab with real filters over the canonical task list. Default is the
/// active set; 已完成 includes settled + declined, 全部 shows every task.
class SoloTasksPage extends StatefulWidget {
  const SoloTasksPage({
    super.key,
    required this.store,
    required this.onOpenTask,
  });
  final SoloStore store;
  final void Function(String taskId) onOpenTask;

  @override
  State<SoloTasksPage> createState() => _SoloTasksPageState();
}

class _SoloTasksPageState extends State<SoloTasksPage> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final all = [...store.tasks];
    final active = store.activeTasks;
    final done = store.completedTasks;
    final List<SoloTask> rows;
    switch (_filter) {
      case 1:
        rows = done;
      case 2:
        rows = [...active, ...done];
      default:
        rows = active;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoloTopBar(title: '任务', subtitle: '每一单的状态、金额与交付都在同一本账里'),
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(12)),
          child: Row(
            children: [
              _FilterChip(
                label: '进行中 ${active.length}',
                selected: _filter == 0,
                onTap: () => setState(() => _filter = 0),
              ),
              SizedBox(width: rpx(8)),
              _FilterChip(
                label: '已完成 ${done.length}',
                selected: _filter == 1,
                onTap: () => setState(() => _filter = 1),
              ),
              SizedBox(width: rpx(8)),
              _FilterChip(
                label: '全部 ${all.length}',
                selected: _filter == 2,
                onTap: () => setState(() => _filter = 2),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(40)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (rows.isEmpty)
                  Container(
                    decoration: soloCard(radius: 20),
                    padding: EdgeInsets.all(rpx(28)),
                    child: Text(
                      '这一栏还没有任务。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: rpx(23),
                        color: SoloColor.muted,
                      ),
                    ),
                  )
                else
                  for (final t in rows)
                    Padding(
                      padding: EdgeInsets.only(bottom: rpx(12)),
                      child: SoloTaskTile(
                        task: t,
                        showTime: false,
                        onTap: () => widget.onOpenTask(t.id),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? SoloColor.ink : Colors.white,
    borderRadius: BorderRadius.circular(999),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: rpx(16), vertical: rpx(10)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? SoloColor.ink : SoloColor.hairline,
          ),
        ),
        child: Text(
          label,
          style: tabular(
            size: 21,
            weight: FontWeight.w700,
            color: selected ? Colors.white : SoloColor.secondary,
          ),
        ),
      ),
    ),
  );
}

/// Wallet tab. Every figure is derived from the task ledger: available,
/// pending and bill count can never disagree with the list.
class SoloWalletPage extends StatelessWidget {
  const SoloWalletPage({
    super.key,
    required this.store,
    required this.onOpenTask,
    required this.onOpenBills,
  });
  final SoloStore store;
  final void Function(String taskId) onOpenTask;
  final VoidCallback onOpenBills;

  @override
  Widget build(BuildContext context) {
    final bills = store.bills;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoloTopBar(title: '钱包', subtitle: '每一笔流水都从同一本账来，收支笔数自动对齐'),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(40)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  decoration: soloCard(radius: 24),
                  padding: EdgeInsets.all(rpx(26)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '可提现',
                            style: TextStyle(
                              fontSize: rpx(21),
                              color: SoloColor.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: onOpenBills,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: rpx(12),
                                vertical: rpx(7),
                              ),
                              decoration: BoxDecoration(
                                color: SoloColor.soft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '收支明细 ${store.billsCount} 笔',
                                    style: tabular(
                                      size: 19,
                                      weight: FontWeight.w700,
                                      color: SoloColor.secondary,
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: rpx(21),
                                    color: SoloColor.secondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: rpx(4)),
                      Text(
                        yuan(store.availableBalance),
                        style: tabular(
                          size: 62,
                          weight: FontWeight.w800,
                          color: SoloColor.ink,
                        ),
                      ),
                      SizedBox(height: rpx(16)),
                      Container(height: 1, color: SoloColor.hairline),
                      SizedBox(height: rpx(16)),
                      Row(
                        children: [
                          Expanded(
                            child: _WalletStat(
                              label: '待结算（待收尾款）',
                              value: yuan(store.pendingBalance),
                              color: SoloColor.coral,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: rpx(48),
                            color: SoloColor.hairline,
                          ),
                          Expanded(
                            child: _WalletStat(
                              label: '本月预计总计',
                              value: yuan(store.expectedTotal),
                              color: SoloColor.ink,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: rpx(18)),
                      Row(
                        children: [
                          Text(
                            '本月收入目标 ${yuan(store.monthlyGoal, cents: false)}',
                            style: TextStyle(
                              fontSize: rpx(20),
                              color: SoloColor.secondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '已到账 ${store.goalProgress}%',
                            style: tabular(
                              size: 20,
                              weight: FontWeight.w800,
                              color: SoloColor.teal,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: rpx(8)),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (store.availableBalance / store.monthlyGoal)
                              .clamp(0, 1),
                          minHeight: rpx(8),
                          backgroundColor: SoloColor.soft,
                          color: SoloColor.teal,
                        ),
                      ),
                      SizedBox(height: rpx(8)),
                      Text(
                        '已到账 ${yuan(store.availableBalance)} + 待结算 ${yuan(store.pendingBalance)} = 本月预计 ${yuan(store.expectedTotal)}',
                        style: TextStyle(
                          fontSize: rpx(18.5),
                          color: SoloColor.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: rpx(24)),
                SoloSectionTitle(
                  '收支明细 · ${store.billsCount} 笔',
                  trailing: TextButton(
                    onPressed: onOpenBills,
                    style: TextButton.styleFrom(
                      foregroundColor: SoloColor.ink,
                      minimumSize: const Size(0, 32),
                      padding: EdgeInsets.symmetric(horizontal: rpx(6)),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      '查看全部 ›',
                      style: TextStyle(
                        fontSize: rpx(21),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                for (final bill in bills)
                  Padding(
                    padding: EdgeInsets.only(bottom: rpx(10)),
                    child: SoloBillTile(
                      bill: bill,
                      onTap: () => onOpenTask(bill.task.id),
                    ),
                  ),
                SizedBox(height: rpx(6)),
                Text(
                  '流水条数 = 收支明细笔数 = 已到账 + 待结算任务数；全部由任务台账实时推导。',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: rpx(18), color: SoloColor.muted),
                ),
                SizedBox(height: rpx(18)),
                SoloButton(
                  label: '查看全部收支明细（${store.billsCount} 笔）',
                  kind: SoloButtonKind.outline,
                  onPressed: onOpenBills,
                  height: 44,
                  fontSize: 22,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WalletStat extends StatelessWidget {
  const _WalletStat({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: rpx(4)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: rpx(18), color: SoloColor.muted),
        ),
        SizedBox(height: rpx(4)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: tabular(size: 30, weight: FontWeight.w800, color: color),
          ),
        ),
      ],
    ),
  );
}

class SoloBillTile extends StatelessWidget {
  const SoloBillTile({super.key, required this.bill, required this.onTap});
  final SoloBill bill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(rpx(18)),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(rpx(18)),
      child: Container(
        padding: EdgeInsets.all(rpx(17)),
        decoration: soloCard(radius: 18).copyWith(boxShadow: const []),
        child: Row(
          children: [
            Container(
              width: rpx(48),
              height: rpx(48),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bill.received
                    ? SoloColor.greenSoft
                    : SoloColor.coralSoft,
                borderRadius: BorderRadius.circular(rpx(14)),
              ),
              child: Icon(
                bill.received
                    ? Icons.south_west_rounded
                    : Icons.schedule_rounded,
                size: rpx(24),
                color: bill.received ? SoloColor.green : SoloColor.coral,
              ),
            ),
            SizedBox(width: rpx(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bill.title,
                    style: TextStyle(
                      fontSize: rpx(24),
                      fontWeight: FontWeight.w700,
                      color: SoloColor.ink,
                    ),
                  ),
                  SizedBox(height: rpx(5)),
                  Text(
                    '${bill.timeLabel} · ${bill.status}',
                    style: TextStyle(
                      fontSize: rpx(19),
                      color: SoloColor.secondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: rpx(8)),
            Text(
              '+${yuan(bill.amount)}',
              style: tabular(
                size: 24,
                weight: FontWeight.w800,
                color: bill.received ? SoloColor.ink : SoloColor.coral,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class SoloBillsPage extends StatelessWidget {
  const SoloBillsPage({
    super.key,
    required this.store,
    required this.onOpenTask,
    required this.onBack,
  });
  final SoloStore store;
  final void Function(String taskId) onOpenTask;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final bills = store.bills;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SoloTopBar(
              title: '收支明细',
              subtitle: '共 ${bills.length} 笔 · 与钱包入口角标严格一致',
              onBack: onBack,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(40)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: soloCard(radius: 22),
                      padding: EdgeInsets.all(rpx(22)),
                      child: Row(
                        children: [
                          Expanded(
                            child: _WalletStat(
                              label: '已到账 / 可提现',
                              value: yuan(store.availableBalance),
                              color: SoloColor.ink,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: rpx(48),
                            color: SoloColor.hairline,
                          ),
                          Expanded(
                            child: _WalletStat(
                              label: '待结算',
                              value: yuan(store.pendingBalance),
                              color: SoloColor.coral,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: rpx(18)),
                    for (final b in bills)
                      Padding(
                        padding: EdgeInsets.only(bottom: rpx(10)),
                        child: SoloBillTile(
                          bill: b,
                          onTap: () => onOpenTask(b.task.id),
                        ),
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

class SoloMinePage extends StatelessWidget {
  const SoloMinePage({
    super.key,
    required this.store,
    required this.onOpenDelegation,
    required this.onAdjust,
    required this.onOpenAbout,
    required this.onLogout,
  });
  final SoloStore store;
  final VoidCallback onOpenDelegation;
  final VoidCallback onAdjust;
  final VoidCallback onOpenAbout;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SoloTopBar(title: '我的', subtitle: '你的经营底盘与个人档案'),
      Expanded(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(40)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: soloCard(radius: 24),
                padding: EdgeInsets.all(rpx(24)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: rpx(86),
                          height: rpx(86),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: SoloColor.soft,
                            shape: BoxShape.circle,
                            border: Border.all(color: SoloColor.hairline),
                          ),
                          child: Text(
                            store.name.characters.first,
                            style: TextStyle(
                              fontSize: rpx(36),
                              fontWeight: FontWeight.w800,
                              color: SoloColor.ink,
                            ),
                          ),
                        ),
                        SizedBox(width: rpx(16)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    store.name,
                                    style: TextStyle(
                                      fontSize: rpx(34),
                                      fontWeight: FontWeight.w800,
                                      color: SoloColor.ink,
                                    ),
                                  ),
                                  SizedBox(width: rpx(8)),
                                  SoloPill(
                                    '信用分 ${store.credit} / ${store.creditMax}',
                                    fg: SoloColor.teal,
                                    bg: SoloColor.tealSoft,
                                  ),
                                ],
                              ),
                              SizedBox(height: rpx(6)),
                              Text(
                                store.role,
                                style: TextStyle(
                                  fontSize: rpx(22),
                                  color: SoloColor.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: rpx(14)),
                    Wrap(
                      spacing: rpx(8),
                      runSpacing: rpx(8),
                      children: [for (final s in store.skills) SoloPill(s)],
                    ),
                    SizedBox(height: rpx(20)),
                    Container(height: 1, color: SoloColor.hairline),
                    SizedBox(height: rpx(16)),
                    Row(
                      children: [
                        Expanded(
                          child: _MineStat(
                            label: '本月已到账',
                            value: yuan(store.availableBalance),
                          ),
                        ),
                        Expanded(
                          child: _MineStat(
                            label: '待收尾款',
                            value: yuan(store.pendingBalance),
                            color: SoloColor.coral,
                          ),
                        ),
                        Expanded(
                          child: _MineStat(
                            label: '每周可接',
                            value: '${hourText(store.delegatedHours)} 小时',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: rpx(22)),
              _MineEntry(
                icon: Icons.assignment_ind_outlined,
                title: '我的委托',
                subtitle:
                    '每周 ${hourText(store.delegatedHours)} 小时 · 底线 ${yuan(store.minHourlyRate, cents: false)}/h · ${store.skills.length} 项技能',
                onTap: onOpenDelegation,
              ),
              SizedBox(height: rpx(10)),
              _MineEntry(
                icon: Icons.edit_calendar_outlined,
                title: '调整可接活时间',
                subtitle: store.sortedWeeklySlots.map((s) => s.label).join('、'),
                onTap: onAdjust,
              ),
              SizedBox(height: rpx(10)),
              _MineEntry(
                icon: Icons.info_outline_rounded,
                title: '关于这个作品',
                subtitle: '个人经营副驾的设计说明与演示边界',
                onTap: onOpenAbout,
              ),
              SizedBox(height: rpx(22)),
              Container(
                padding: EdgeInsets.all(rpx(18)),
                decoration: BoxDecoration(
                  color: SoloColor.soft,
                  borderRadius: BorderRadius.circular(rpx(18)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.sync_rounded,
                      size: rpx(22),
                      color: SoloColor.secondary,
                    ),
                    SizedBox(width: rpx(8)),
                    Expanded(
                      child: Text(
                        '全部 5 个 Tab 共用同一份 Store，已持久化到本机；官网「重置演示」会恢复初始预置数据。',
                        style: TextStyle(
                          fontSize: rpx(20),
                          color: SoloColor.secondary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: rpx(20)),
              TextButton(
                onPressed: onLogout,
                style: TextButton.styleFrom(
                  foregroundColor: SoloColor.secondary,
                  minimumSize: const Size(0, 40),
                ),
                child: Text('退出登录', style: TextStyle(fontSize: rpx(22))),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _MineStat extends StatelessWidget {
  const _MineStat({required this.label, required this.value, this.color});
  final String label, value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(fontSize: rpx(18), color: SoloColor.muted),
      ),
      SizedBox(height: rpx(4)),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: tabular(
            size: 24,
            weight: FontWeight.w800,
            color: color ?? SoloColor.ink,
          ),
        ),
      ),
    ],
  );
}

class _MineEntry extends StatelessWidget {
  const _MineEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(rpx(20)),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(rpx(20)),
      child: Container(
        padding: EdgeInsets.all(rpx(18)),
        decoration: soloCard(radius: 20).copyWith(boxShadow: const []),
        child: Row(
          children: [
            Container(
              width: rpx(46),
              height: rpx(46),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: SoloColor.soft,
                borderRadius: BorderRadius.circular(rpx(13)),
              ),
              child: Icon(icon, size: rpx(24), color: SoloColor.ink),
            ),
            SizedBox(width: rpx(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: rpx(25),
                      fontWeight: FontWeight.w700,
                      color: SoloColor.ink,
                    ),
                  ),
                  SizedBox(height: rpx(4)),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: rpx(19),
                      color: SoloColor.secondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: rpx(26),
              color: SoloColor.muted,
            ),
          ],
        ),
      ),
    ),
  );
}

/// 我的委托 page: the single source for the baseline (skills,
/// weekly slots, minimum hourly rate, red lines) and the exact 12h calculation.
class SoloDelegationPage extends StatelessWidget {
  const SoloDelegationPage({
    super.key,
    required this.store,
    required this.onBack,
    required this.onAdjust,
  });
  final SoloStore store;
  final VoidCallback onBack;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SoloTopBar(
            title: '我的委托',
            subtitle: '给有余的长期委托：按这套底线帮我判断每一单',
            onBack: onBack,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(40)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: soloCard(radius: 24),
                    padding: EdgeInsets.all(rpx(24)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${store.name} · ${store.role}',
                          style: TextStyle(
                            fontSize: rpx(24),
                            fontWeight: FontWeight.w700,
                            color: SoloColor.ink,
                          ),
                        ),
                        SizedBox(height: rpx(4)),
                        Text(
                          '信用分 ${store.credit} / ${store.creditMax}',
                          style: TextStyle(
                            fontSize: rpx(20),
                            color: SoloColor.muted,
                          ),
                        ),
                        SizedBox(height: rpx(16)),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '每周可接 ${hourText(store.delegatedHours)} 小时',
                              style: tabular(
                                size: 38,
                                weight: FontWeight.w800,
                                color: SoloColor.ink,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: rpx(5)),
                        Text(
                          '已安排 ${hourText(store.assignedHours)} 小时 · 待安排 ${hourText(store.unassignedHours)} 小时 · 两者相加 = ${hourText(store.delegatedHours)} 小时',
                          style: TextStyle(
                            fontSize: rpx(21),
                            color: SoloColor.secondary,
                            height: 1.5,
                          ),
                        ),
                        SizedBox(height: rpx(14)),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: store.delegatedHours <= 0
                                ? 0
                                : (store.assignedHours / store.delegatedHours)
                                      .clamp(0, 1),
                            minHeight: rpx(8),
                            backgroundColor: SoloColor.soft,
                            color: SoloColor.ink,
                          ),
                        ),
                        SizedBox(height: rpx(16)),
                        SoloButton(
                          label: '调整可接活时间',
                          kind: SoloButtonKind.outline,
                          icon: Icons.edit_calendar_outlined,
                          onPressed: onAdjust,
                          height: 44,
                          fontSize: 22,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: rpx(24)),
                  const SoloSectionTitle('每周可接时段'),
                  Container(
                    decoration: soloCard(radius: 22),
                    padding: EdgeInsets.all(rpx(20)),
                    child: Column(
                      children: [
                        for (
                          var i = 0;
                          i < store.sortedWeeklySlots.length;
                          i++
                        ) ...[
                          if (i > 0)
                            Divider(height: 1, color: SoloColor.hairline),
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: rpx(11)),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    store.sortedWeeklySlots[i].label,
                                    style: TextStyle(
                                      fontSize: rpx(24),
                                      fontWeight: FontWeight.w700,
                                      color: SoloColor.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${hourText(store.sortedWeeklySlots[i].hours)} 小时',
                                  style: tabular(
                                    size: 22,
                                    weight: FontWeight.w700,
                                    color: SoloColor.teal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        Divider(height: 1, color: SoloColor.hairline),
                        Padding(
                          padding: EdgeInsets.only(top: rpx(12)),
                          child: Row(
                            children: [
                              Text(
                                '合计',
                                style: TextStyle(
                                  fontSize: rpx(22),
                                  fontWeight: FontWeight.w700,
                                  color: SoloColor.ink,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${hourText(store.delegatedHours)} 小时 / 周',
                                style: tabular(
                                  size: 24,
                                  weight: FontWeight.w800,
                                  color: SoloColor.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: rpx(24)),
                  const SoloSectionTitle('技能方向'),
                  Wrap(
                    spacing: rpx(8),
                    runSpacing: rpx(8),
                    children: [for (final s in store.skills) SoloPill(s)],
                  ),
                  SizedBox(height: rpx(24)),
                  const SoloSectionTitle('底线时薪'),
                  Container(
                    decoration: soloCard(radius: 20),
                    padding: EdgeInsets.all(rpx(18)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '真实有效时薪底线',
                            style: TextStyle(
                              fontSize: rpx(24),
                              fontWeight: FontWeight.w700,
                              color: SoloColor.ink,
                            ),
                          ),
                        ),
                        Text(
                          '${yuan(store.minHourlyRate, cents: false)}/h',
                          style: tabular(
                            size: 34,
                            weight: FontWeight.w800,
                            color: SoloColor.teal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: rpx(24)),
                  const SoloSectionTitle('拒接红线'),
                  Wrap(
                    spacing: rpx(8),
                    runSpacing: rpx(8),
                    children: [
                      for (final r in store.redLines)
                        SoloPill(r, fg: SoloColor.red, bg: SoloColor.redSoft),
                    ],
                  ),
                  SizedBox(height: rpx(22)),
                  Container(
                    padding: EdgeInsets.all(rpx(16)),
                    decoration: BoxDecoration(
                      color: SoloColor.soft,
                      borderRadius: BorderRadius.circular(rpx(16)),
                    ),
                    child: Text(
                      '这些数字来自 Store.delegation：引导页、日程顶栏、我的委托、调整回显四处都从同一份数据动态计算，没有第二份写死的数字。',
                      style: TextStyle(
                        fontSize: rpx(20),
                        color: SoloColor.secondary,
                        height: 1.55,
                      ),
                    ),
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

/// Bottom sheet that echoes the current weekly slots from the Store and lets
/// the user change them. It refuses a total below the currently assigned hours
/// so "已安排 + 待安排 = 总委托小时数" never goes negative.
Future<void> showSoloSlotsSheet(BuildContext context, SoloStore store) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SlotsSheet(store: store),
    );

class _SlotsSheet extends StatefulWidget {
  const _SlotsSheet({required this.store});
  final SoloStore store;

  @override
  State<_SlotsSheet> createState() => _SlotsSheetState();
}

class _SlotsSheetState extends State<_SlotsSheet> {
  late List<WeeklySlot> _slots;
  late Set<int> _picked;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _slots = [...widget.store.weeklySlots];
    _picked = {for (var i = 0; i < _slots.length; i++) i};
  }

  double get _total => _picked.fold(0.0, (s, i) => s + _slots[i].hours);

  void _toggle(int i) {
    if (_busy) return;
    setState(() {
      _error = null;
      if (_picked.contains(i)) {
        _picked.remove(i);
      } else {
        _picked.add(i);
      }
    });
  }

  void _resetDefault() {
    if (_busy) return;
    setState(() {
      _slots = [
        WeeklySlot(weekday: DateTime.tuesday, start: '20:00', end: '22:30'),
        WeeklySlot(weekday: DateTime.thursday, start: '20:00', end: '22:30'),
        WeeklySlot(weekday: DateTime.saturday, start: '14:00', end: '18:30'),
        WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
      ];
      _picked = {0, 1, 2, 3};
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final assigned = widget.store.assignedHours;
    if (_total <= 0) {
      setState(() => _error = '至少保留 1 个可接时段');
      return;
    }
    if (_total + 1e-9 < assigned) {
      setState(() {
        _error = '当前已安排 ${hourText(assigned)} 小时，可接时段不能少于这个数';
      });
      return;
    }
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 160));
    final ok = widget.store.updateWeeklySlots([
      for (var i = 0; i < _slots.length; i++)
        if (_picked.contains(i)) _slots[i],
    ]);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      setState(() => _error = '保存失败：可接时段少于已安排小时');
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final assigned = widget.store.assignedHours;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: EdgeInsets.fromLTRB(rpx(30), rpx(12), rpx(30), rpx(24)),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: rpx(72),
                    height: rpx(8),
                    decoration: BoxDecoration(
                      color: SoloColor.hairline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                SizedBox(height: rpx(16)),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '调整可接活时间',
                        style: TextStyle(
                          fontSize: rpx(32),
                          fontWeight: FontWeight.w800,
                          color: SoloColor.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: SoloColor.secondary,
                      tooltip: '关闭',
                    ),
                  ],
                ),
                Text(
                  '回显自 Store.delegation.weeklySlots · 修改后四处小时数同步重算',
                  style: TextStyle(fontSize: rpx(20), color: SoloColor.muted),
                ),
                SizedBox(height: rpx(16)),
                for (var i = 0; i < _slots.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: rpx(8)),
                    child: Material(
                      color: _picked.contains(i)
                          ? SoloColor.soft
                          : Colors.white,
                      borderRadius: BorderRadius.circular(rpx(15)),
                      child: InkWell(
                        onTap: () => _toggle(i),
                        borderRadius: BorderRadius.circular(rpx(15)),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: rpx(14),
                            vertical: rpx(12),
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(rpx(15)),
                            border: Border.all(
                              color: _picked.contains(i)
                                  ? SoloColor.ink.withValues(alpha: .28)
                                  : SoloColor.hairline,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _picked.contains(i)
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: rpx(24),
                                color: _picked.contains(i)
                                    ? SoloColor.ink
                                    : SoloColor.muted,
                              ),
                              SizedBox(width: rpx(10)),
                              Expanded(
                                child: Text(
                                  _slots[i].label,
                                  style: TextStyle(
                                    fontSize: rpx(23),
                                    fontWeight: FontWeight.w700,
                                    color: SoloColor.ink,
                                  ),
                                ),
                              ),
                              Text(
                                '${hourText(_slots[i].hours)}h',
                                style: tabular(
                                  size: 22,
                                  weight: FontWeight.w700,
                                  color: SoloColor.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                SizedBox(height: rpx(4)),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: rpx(16),
                    vertical: rpx(13),
                  ),
                  decoration: BoxDecoration(
                    color: SoloColor.tealSoft,
                    borderRadius: BorderRadius.circular(rpx(14)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '合计 ${hourText(_total)} 小时/周',
                          style: tabular(
                            size: 25,
                            weight: FontWeight.w800,
                            color: SoloColor.teal,
                          ),
                        ),
                      ),
                      Text(
                        '已安排 ${hourText(assigned)}h · 待安排 ${hourText(math.max(0, _total - assigned))}h',
                        style: tabular(
                          size: 19,
                          weight: FontWeight.w600,
                          color: SoloColor.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: EdgeInsets.only(top: rpx(8)),
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: rpx(20), color: SoloColor.red),
                    ),
                  ),
                SizedBox(height: rpx(14)),
                Row(
                  children: [
                    Expanded(
                      child: SoloButton(
                        label: '恢复默认 12h',
                        kind: SoloButtonKind.outline,
                        onPressed: _busy ? null : _resetDefault,
                        height: 46,
                        fontSize: 22,
                      ),
                    ),
                    SizedBox(width: rpx(10)),
                    Expanded(
                      flex: 2,
                      child: SoloButton(
                        label: _busy ? '保存中…' : '保存并同步',
                        onPressed: _busy ? null : _save,
                        height: 46,
                        fontSize: 23,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Canonical task detail. It always reads the latest task from the Store by
/// taskId, never a stale list copy, and exposes the real next-state buttons.
class SoloTaskDetailPage extends StatelessWidget {
  const SoloTaskDetailPage({
    super.key,
    required this.store,
    required this.taskId,
    required this.onBack,
  });
  final SoloStore store;
  final String taskId;
  final VoidCallback onBack;

  void _say(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, style: const TextStyle(fontSize: 13)),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(rpx(24), 0, rpx(24), rpx(190)),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      final t = store.taskById(taskId);
      if (t == null) {
        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Column(
              children: [
                SoloTopBar(title: '任务详情', onBack: onBack),
                const Spacer(),
                Text(
                  '这个任务已不存在',
                  style: TextStyle(fontSize: 15, color: SoloColor.muted),
                ),
                const Spacer(),
              ],
            ),
          ),
        );
      }
      final actions = <Widget>[];
      if (t.status == taskPendingConfirm) {
        actions.addAll([
          Expanded(
            child: SoloButton(
              label: '暂不接单',
              kind: SoloButtonKind.outline,
              onPressed: () {
                store.declineTask(t.id);
                _say(context, '已暂不接单，未写入排期');
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: SoloButton(
              label: '确认接单',
              onPressed: () {
                final ok = store.confirmTask(t.id);
                if (ok != null) {
                  _say(
                    context,
                    '已确认接单：${taskWhenFor(t)}，已占用 ${hourText(t.hours)} 小时排期',
                  );
                }
              },
            ),
          ),
        ]);
      } else if (t.status == taskScheduled || t.status == taskInProgress) {
        actions.add(
          Expanded(
            child: SoloButton(
              label: '标记已交付',
              onPressed: () {
                if (store.markDelivered(t.id)) {
                  _say(context, '已标记交付，待结算 ${yuan(t.price)} 已记入钱包');
                }
              },
            ),
          ),
        );
      } else if (t.status == taskAwaitingSettlement) {
        actions.add(
          Expanded(
            child: SoloButton(
              label: '标记尾款已到账',
              onPressed: () {
                if (store.markArrearsReceived(t.id)) {
                  _say(context, '${yuan(t.price)} 已到账，可提现余额已实时更新');
                }
              },
            ),
          ),
        );
      } else {
        actions.add(
          Expanded(
            child: SoloButton(
              label: '返回',
              kind: SoloButtonKind.outline,
              onPressed: onBack,
            ),
          ),
        );
      }
      final reminder = t.reminderAt;
      return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SoloTopBar(title: '任务详情', onBack: onBack),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(rpx(32), 0, rpx(32), rpx(28)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          SoloPill(
                            taskStatusLabel(t.status),
                            fg: _taskPillFg(t.status),
                            bg: _taskPillBg(t.status),
                          ),
                          SizedBox(width: rpx(8)),
                          Expanded(
                            child: Text(
                              '${t.source} · 折算 ¥${t.hourlyRate.round()}/h',
                              style: TextStyle(
                                fontSize: rpx(21),
                                color: SoloColor.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: rpx(12)),
                      Text(
                        t.title,
                        style: TextStyle(
                          fontSize: rpx(40),
                          fontWeight: FontWeight.w800,
                          color: SoloColor.ink,
                          height: 1.25,
                        ),
                      ),
                      SizedBox(height: rpx(8)),
                      Text(
                        t.client,
                        style: TextStyle(
                          fontSize: rpx(23),
                          color: SoloColor.secondary,
                        ),
                      ),
                      SizedBox(height: rpx(18)),
                      Container(
                        decoration: soloCard(radius: 22),
                        padding: EdgeInsets.all(rpx(22)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.status == taskSettled
                                        ? '已到账金额'
                                        : t.status == taskAwaitingSettlement
                                        ? '待收尾款'
                                        : '本单金额',
                                    style: TextStyle(
                                      fontSize: rpx(19),
                                      color: SoloColor.muted,
                                    ),
                                  ),
                                  SizedBox(height: rpx(3)),
                                  Text(
                                    yuan(t.price),
                                    style: tabular(
                                      size: 46,
                                      weight: FontWeight.w800,
                                      color: t.status == taskSettled
                                          ? SoloColor.green
                                          : SoloColor.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${hourText(t.hours)} 小时',
                                  style: tabular(
                                    size: 24,
                                    weight: FontWeight.w700,
                                    color: SoloColor.ink,
                                  ),
                                ),
                                SizedBox(height: rpx(4)),
                                Text(
                                  '折算 ¥${t.hourlyRate.round()}/h',
                                  style: tabular(
                                    size: 20,
                                    weight: FontWeight.w600,
                                    color: SoloColor.teal,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: rpx(18)),
                      Container(
                        decoration: soloCard(radius: 22),
                        padding: EdgeInsets.all(rpx(20)),
                        child: Column(
                          children: [
                            _DetailRow(
                              label: '当前状态',
                              value: taskStatusLabel(t.status),
                            ),
                            _DetailRow(label: '时间', value: taskWhenFor(t)),
                            _DetailRow(label: '客户', value: t.client),
                            _DetailRow(label: '客户来源', value: t.source),
                            _DetailRow(
                              label: '真实时薪',
                              value:
                                  '¥${t.hourlyRate.round()}/h（底线 ${yuan(store.minHourlyRate, cents: false)}/h）',
                            ),
                            if (reminder != null)
                              _DetailRow(
                                label: '催收提醒',
                                value: _reminderTime(reminder),
                              ),
                            _DetailRow(label: '任务编号', value: t.id, last: true),
                          ],
                        ),
                      ),
                      SizedBox(height: rpx(18)),
                      const SoloSectionTitle('服务内容'),
                      Text(
                        t.description.isEmpty ? '暂无补充说明。' : t.description,
                        style: TextStyle(
                          fontSize: rpx(24),
                          height: 1.7,
                          color: SoloColor.secondary,
                        ),
                      ),
                      SizedBox(height: rpx(20)),
                      Container(
                        padding: EdgeInsets.all(rpx(16)),
                        decoration: BoxDecoration(
                          color: SoloColor.soft,
                          borderRadius: BorderRadius.circular(rpx(16)),
                        ),
                        child: Text(
                          switch (t.status) {
                            taskPendingConfirm =>
                              '待确认：确认后会占用对应可接时段，并同步到日程；暂不接单则不会写入日程与账本。',
                            taskScheduled || taskInProgress =>
                              '待开始：完成后点「标记已交付」，金额会进入待结算，钱包流水同步增加一笔。',
                            taskAwaitingSettlement =>
                              '待结算：点「标记尾款已到账」后，可提现余额与本月已到账会实时变化。',
                            taskSettled => '已结算：这笔钱已记入可提现余额，流水状态为已到账。',
                            taskDeclined => '已谢绝：这笔委托没有写入日程，也没有进入账本。',
                            _ => '',
                          },
                          style: TextStyle(
                            fontSize: rpx(21),
                            height: 1.55,
                            color: SoloColor.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: SoloColor.hairline)),
                ),
                padding: EdgeInsets.fromLTRB(
                  rpx(32),
                  rpx(12),
                  rpx(32),
                  rpx(12) + MediaQuery.paddingOf(context).bottom,
                ),
                child: Row(children: actions),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.last = false,
  });
  final String label, value;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(vertical: rpx(10)),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: SoloColor.hairline)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: rpx(118),
          child: Text(
            label,
            style: TextStyle(fontSize: rpx(21), color: SoloColor.muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: rpx(22),
              color: SoloColor.ink,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}
