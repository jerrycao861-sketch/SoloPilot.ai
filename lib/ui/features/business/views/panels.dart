import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/biz_repository.dart';
import '../../../../data/services/gateway.dart';
import '../../../../domain/models/availability.dart';
import '../../../../domain/models/session.dart';
import '../../../../routing/zhuanle_routes.dart';
import '../../../core/page_kit.dart';
import '../../../core/red_dots.dart';
import '../../../core/rpx.dart';
import '../../../core/solo_pilot_mascot.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../conversation/views/cards/weekly_time_sheet.dart';
import 'fulfill_pages.dart' show asMap, asMaps, contactSupport;
import 'location_row.dart';
import '../../../core/pa_icon.dart';

/// 首页四个入口打开的功能页：任务、日程、钱包、消息、我的（AssistantFunctionContent.vue）。

/// 有余的一句话概览（WeekOverviewInsight.vue、schedulePanel.vue 的本周分析）。
class BrokerInsight extends StatelessWidget {
  const BrokerInsight(this.text, {super.key, this.title, this.action});
  final String text;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: rpx(32), vertical: rpx(28)),
    decoration: BoxDecoration(
      color: Pa.card,
      border: Border.all(color: Pa.primary3),
      borderRadius: BorderRadius.circular(rpx(24)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(12),
      children: [
        Row(
          spacing: rpx(12),
          children: [
            SoloPilotMascot(
              variant: MascotVariant.icon,
              mood: MascotMood.proposing,
              size: rpx(58),
              interactive: false,
            ),
            Text(
              '有余',
              style: TextStyle(
                fontSize: rpx(25),
                fontWeight: FontWeight.w600,
                color: Pa.text,
              ),
            ),
          ],
        ),
        if (title != null) PaTitle(title!, size: rpx(32)),
        Text(
          text,
          style: TextStyle(fontSize: rpx(27), height: 1.68, color: Pa.text),
        ),
        ?action,
      ],
    ),
  );
}

/// 横向滑动的文字筛选，选中加粗配短下划线。
class FilterTabs extends StatelessWidget {
  const FilterTabs({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.dot,
  });

  /// 哪一项带红点。
  final String? dot;

  /// 键 → (名称, 数量)。
  final Map<String, (String, int)> items;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final MapEntry(:key, value: (name, count)) in items.entries)
          Semantics(
            button: true,
            selected: key == value,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(key),
              child: Padding(
                padding: EdgeInsets.only(right: rpx(40), top: 6),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      spacing: rpx(10),
                      children: [
                        Text.rich(
                          TextSpan(
                            text: name,
                            children: [
                              if (count > 0)
                                TextSpan(
                                  text: ' $count',
                                  style: TextStyle(
                                    fontFamily: paNumberFont,
                                    fontFamilyFallback: paNumberFallback,
                                    fontSize: rpx(22),
                                  ),
                                ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: rpx(26),
                            fontWeight: key == value
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: key == value ? Pa.text : Pa.muted,
                          ),
                        ),
                        Container(
                          width: rpx(34),
                          height: rpx(6),
                          decoration: BoxDecoration(
                            color: key == value
                                ? Pa.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(rpx(4)),
                          ),
                        ),
                      ],
                    ),
                    if (key == dot)
                      // 演示版红点贴着数量的右上角，这里让开一点，不压住数字。
                      Positioned(
                        top: 0,
                        right: -rpx(14),
                        child: const RedDotMark(),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/* ---------------- 任务 ---------------- */

const _filters = <String, (String, Set<String>)>{
  'all': ('全部', {}),
  'pending': ('待开始', {'waiting', 'ready'}),
  'doing': ('进行中', {'working'}),
  'settle': ('待结算', {'review'}),
  'done': ('已完成', {'done'}),
  'aftersale': ('售后', {'aftersale'}),
  'closed': ('已关闭', {'declined', 'closed'}),
};

/// 「全部」按钱的流转分组；fold 的长分组默认只露两单。
const _sections =
    <({String key, String title, Set<String> stages, bool recent, bool fold})>[
      (
        key: 'aftersale',
        title: '售后处理中',
        stages: {'aftersale'},
        recent: false,
        fold: false,
      ),
      (
        key: 'working',
        title: '进行中',
        stages: {'working'},
        recent: false,
        fold: false,
      ),
      (
        key: 'ready',
        title: '待开始',
        stages: {'ready', 'waiting'},
        recent: false,
        fold: true,
      ),
      (
        key: 'review',
        title: '待结算',
        stages: {'review'},
        recent: false,
        fold: false,
      ),
      (key: 'done', title: '已完成', stages: {'done'}, recent: true, fold: true),
      (
        key: 'closed',
        title: '已关闭',
        stages: {'declined', 'closed'},
        recent: true,
        fold: true,
      ),
    ];

String _stage(Json order) => asMap(order['view'])['stage'] as String? ?? '';

List<Json> _pick(List<Json> orders, Set<String> stages, {bool recent = false}) {
  num key(Json o) =>
      asMap(o['view'])[recent ? 'recentAt' : 'startAt'] as num? ??
      (recent ? 0 : double.infinity);
  return orders
      .where((o) => stages.isEmpty || stages.contains(_stage(o)))
      .toList()
    ..sort(
      (a, b) => recent ? key(b).compareTo(key(a)) : key(a).compareTo(key(b)),
    );
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({
    super.key,
    required this.biz,
    this.filter,
    this.dots,
    this.embedded = false,
  });
  final BizRepository biz;
  final RedDots? dots;
  final String? filter;
  final bool embedded;
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late String? _selectedTab = _filters.containsKey(widget.filter)
      ? widget.filter
      : null;
  final _open = <String>{};

  /// 正在看「待开始」。
  var _onPending = false;

  @override
  void dispose() {
    // 进来就停在「待开始」的，离开时算看过；点它则当场灭。
    if (_onPending) unawaited(widget.dots?.clear(RedDot.pending));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '我的任务',
    body: BizLoader<(List<Json>, DateTime?)>(
      biz: widget.biz,
      load: () async {
        final clock = _businessClock();
        final orders = await widget.biz.orders();
        return (orders, await clock);
      },
      build: (context, data) {
        final (orders, now) = data;
        final working = _pick(orders, _filters['doing']!.$2);
        final pending = _pick(orders, _filters['pending']!.$2);
        final current = working.firstOrNull ?? pending.firstOrNull;
        final tab =
            _selectedTab ??
            (working.isNotEmpty
                ? 'doing'
                : pending.isNotEmpty
                ? 'pending'
                : 'all');
        _onPending = tab == 'pending';
        final (_, stages) = _filters[tab]!;
        final attention = _pick(orders, const {'aftersale'});
        final visible = _pick(
          orders,
          stages,
          recent: tab == 'done' || tab == 'closed',
        );

        Widget row(Json order) => OrderRow(
          order: order,
          current: current != null && identical(order, current),
        );

        final side = rpx(32);
        final gap = rpx(24);
        return CustomScrollView(
          slivers: [
            if (now != null || attention.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(side, rpx(16), side, gap / 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: gap,
                    children: [
                      if (now != null) _WeeklyTasks(orders: orders, now: now),
                      if (attention.isNotEmpty)
                        PaBox(
                          padding: EdgeInsets.symmetric(
                            horizontal: rpx(30),
                            vertical: rpx(22),
                          ),
                          onTap: () => context.push(
                            Routes.fulfill(attention.first['id'] as String),
                          ),
                          child: Text(
                            '${attention.length} 单需要你处理：${attention.length > 1 ? '负责人发起了退款协商' : '「${attention.first['title']}」退款协商'}',
                            style: TextStyle(
                              fontSize: rpx(24),
                              color: paWarning,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            PinnedHeaderSliver(
              child: ColoredBox(
                color: Pa.page,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(side, gap / 2, side, gap / 2),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([widget.dots]),
                    builder: (context, _) => FilterTabs(
                      items: {
                        for (final MapEntry(:key, value: (name, set))
                            in _filters.entries)
                          key: (name, _pick(orders, set).length),
                      },
                      dot: (widget.dots?.lit(RedDot.pending) ?? false)
                          ? 'pending'
                          : null,
                      value: tab,
                      onChanged: (v) {
                        if (v == 'pending') {
                          unawaited(widget.dots?.clear(RedDot.pending));
                        }
                        setState(() => _selectedTab = v);
                      },
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, gap / 2, side, rpx(56)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: [
                    if (visible.isEmpty)
                      PaEmpty(
                        icon: Icons.assignment_outlined,
                        title: tab == 'all' ? '还没有任务' : '暂无这类任务',
                        desc: tab == 'all' ? '接到的订单会出现在这里，钱的进度也在这里看' : '换个状态看看',
                      )
                    else if (tab != 'all') ...[
                      Text(
                        '${_filters[tab]!.$1} ${visible.length} 单',
                        style: TextStyle(
                          fontSize: rpx(22),
                          color: Pa.secondary,
                        ),
                      ),
                      for (final order in visible) row(order),
                    ] else
                      for (final s in _sections)
                        if (_pick(orders, s.stages, recent: s.recent)
                            case final list when list.isNotEmpty) ...[
                          Padding(
                            padding: EdgeInsets.only(left: rpx(8)),
                            child: Text.rich(
                              TextSpan(
                                text: s.title,
                                children: [
                                  if (list.length > 1)
                                    TextSpan(
                                      text: '  ${list.length}',
                                      style: const TextStyle(
                                        fontFamily: paNumberFont,
                                        fontFamilyFallback: paNumberFallback,
                                      ),
                                    ),
                                ],
                              ),
                              style: TextStyle(
                                fontSize: rpx(24),
                                color: Pa.muted,
                              ),
                            ),
                          ),
                          for (final o
                              in s.fold && !_open.contains(s.key)
                                  ? list.take(2)
                                  : list)
                            row(o),
                          if (s.fold && list.length > 2)
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size.fromHeight(24),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => setState(
                                () => _open.contains(s.key)
                                    ? _open.remove(s.key)
                                    : _open.add(s.key),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: rpx(8),
                                children: [
                                  Text(
                                    _open.contains(s.key)
                                        ? '收起'
                                        : '还有 ${list.length - 2} 单',
                                    style: TextStyle(
                                      fontSize: rpx(24),
                                      color: Pa.muted,
                                    ),
                                  ),
                                  PaIcon(
                                    _open.contains(s.key)
                                        ? Icons.keyboard_arrow_up
                                        : Icons.keyboard_arrow_down,
                                    size: rpx(22),
                                    color: Pa.muted,
                                  ),
                                ],
                              ),
                            ),
                        ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Future<DateTime?> _businessClock() async {
    try {
      final data = await widget.biz.map('context');
      final now = asMap(data['clock'])['now'];
      return now is String ? DateTime.tryParse(now) : DateTime.now();
    } on GatewayFailure {
      // 真实后端没有 context 业务时钟，退回客户端当前时间。
      return DateTime.now();
    }
  }
}

class _WeeklyTasks extends StatelessWidget {
  const _WeeklyTasks({required this.orders, required this.now});

  final List<Json> orders;
  final DateTime now;
  static const _received = Color(0xff26836e);
  static const _settling = Color(0xffac681f);

  // 上海日期用 UTC 表示日历日，避免设备时区影响周界。
  static DateTime _shanghai(DateTime time) =>
      time.toUtc().add(const Duration(hours: 8));

  static DateTime? _day(Json order) {
    final schedule = asMap(asMap(order['requirements'])['schedule']);
    if (schedule['date'] case final String date when date.isNotEmpty) {
      return DateTime.tryParse('${date}T00:00:00Z');
    }
    final at = order['completed'] ?? order['created'];
    return at is num
        ? _shanghai(
            DateTime.fromMillisecondsSinceEpoch(at.toInt(), isUtc: true),
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final today = _shanghai(now);
    final monday = DateTime.utc(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    final end = monday.add(const Duration(days: 7));
    final sunday = end.subtract(const Duration(days: 1));
    var done = 0, working = 0, pending = 0;
    var paid = 0, settling = 0, unfinished = 0;
    var hasAmounts = true;
    for (final order in orders) {
      final day = _day(order);
      if (day == null || day.isBefore(monday) || !day.isBefore(end)) continue;
      final stage = _stage(order);
      switch (stage) {
        case 'done' || 'review':
          done++;
        case 'working':
          working++;
        case 'ready' || 'waiting':
          pending++;
        default:
          continue;
      }
      final settlement = asMap(asMap(order['fulfillment'])['settlement']);
      final actual = stage == 'done' ? settlement['amount'] as num? : null;
      final amount = actual ?? asMap(order['view'])['earn'] as num?;
      if (amount == null) {
        hasAmounts = false;
        continue;
      }
      final cents = (amount * 100).round();
      if (stage == 'done' && (actual != null || order['source'] != null)) {
        paid += cents;
      } else if (stage == 'done' || stage == 'review') {
        settling += cents;
      } else {
        unfinished += cents;
      }
    }
    return Container(
      padding: EdgeInsets.all(rpx(26)),
      decoration: BoxDecoration(
        color: Pa.card,
        border: Border.all(color: Pa.primary3),
        borderRadius: BorderRadius.circular(rpx(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: rpx(16),
        children: [
          Row(
            spacing: rpx(14),
            children: [
              SoloPilotMascot(
                variant: MascotVariant.icon,
                mood: MascotMood.thinking,
                size: rpx(58),
                interactive: false,
              ),
              const Expanded(
                child: Text(
                  '有余',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              PaNote(
                '${monday.month}.${monday.day} – ${sunday.month}.${sunday.day}',
              ),
            ],
          ),
          _metric('本周任务', '${done + working + pending} 单', [
            ('已完成', done, _received),
            ('进行中', working, Pa.primary),
            ('待开始', pending, Pa.primary4),
          ]),
          if (hasAmounts) ...[
            const Divider(height: 1, color: Pa.divider),
            _metric('本周预计到手', money((paid + settling + unfinished) / 100), [
              ('已到账', paid, _received),
              ('待结算', settling, _settling),
              ('待完成', unfinished, Pa.primary),
            ], amounts: true),
          ],
        ],
      ),
    );
  }

  Widget _metric(
    String title,
    String total,
    List<(String, int, Color)> values, {
    bool amounts = false,
  }) => Column(
    spacing: rpx(12),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PaTitle(
        title,
        size: rpx(24),
        trailing: Text(
          total,
          style: TextStyle(
            fontSize: rpx(38),
            fontWeight: FontWeight.w700,
            fontFamily: paNumberFont,
            fontFamilyFallback: paNumberFallback,
          ),
        ),
      ),
      ClipRRect(
        borderRadius: BorderRadius.circular(rpx(10)),
        child: SizedBox(
          height: rpx(14),
          child: ColoredBox(
            color: Pa.surface,
            child: Row(
              spacing: rpx(4),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (_, value, color) in values)
                  if (value > 0)
                    Expanded(
                      flex: value,
                      child: ColoredBox(color: color),
                    ),
              ],
            ),
          ),
        ),
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: rpx(14),
        runSpacing: 4,
        children: [
          for (final (label, value, color) in values)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: rpx(8),
              children: [
                Container(
                  width: rpx(12),
                  height: rpx(12),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(fontSize: rpx(20), color: Pa.secondary),
                ),
                Text(
                  amounts ? money(value / 100) : '$value',
                  style: TextStyle(
                    fontSize: rpx(22),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
        ],
      ),
    ],
  );
}

class OrderRow extends StatelessWidget {
  const OrderRow({super.key, required this.order, this.current = false});
  final Json order;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final view = asMap(order['view']);
    final status = asMap(view['status']);
    final closed = const {'declined', 'closed'}.contains(view['stage']);
    String line(String key, String fallback) =>
        switch (view[key] as String? ?? '') {
          '' => closed ? '' : fallback,
          final text => text,
        };
    final when = line('when', '服务时间待负责人提交');
    final place = line('place', '现场地址待负责人提交');
    final note = view['note'] as Map?;
    Widget small(String text, [Color color = Pa.muted]) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: rpx(22), height: 1.6, color: color),
    );
    final title = order['title'] as String? ?? '';
    void open() => context.push(Routes.fulfill(order['id'] as String));
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(12),
      children: [
        if (current)
          Text(
            '当前要处理',
            style: TextStyle(
              fontSize: rpx(22),
              fontWeight: FontWeight.w600,
              color: Pa.primary,
            ),
          ),
        PaTitle(
          title,
          size: rpx(28),
          trailing: StatusTag(
            status['text'] as String? ?? '',
            tone: status['tone'] as String?,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (when.isNotEmpty) small(when),
                  if (place.isNotEmpty) small(place),
                ],
              ),
            ),
            SizedBox(width: rpx(22)),
            Text.rich(
              TextSpan(
                text: '¥',
                style: TextStyle(fontSize: rpx(26)),
                children: [
                  TextSpan(
                    text: money(view['earn'] as num? ?? 0).substring(1),
                    style: TextStyle(fontSize: rpx(44)),
                  ),
                ],
              ),
              style: const TextStyle(
                fontFamily: paNumberFont,
                fontFamilyFallback: paNumberFallback,
                height: 1,
                fontWeight: FontWeight.w700,
                color: Pa.text,
              ),
            ),
          ],
        ),
        if (note != null)
          small(
            note['text'] as String,
            note['warn'] == true ? paWarning : Pa.muted,
          ),
        if (current)
          Semantics(
            button: true,
            label: '处理任务：$title',
            excludeSemantics: true,
            onTap: open,
            child: InkWell(
              onTap: open,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Pa.primary3)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(switch (view['stage']) {
                        'waiting' => '查看服务时间和要求',
                        'ready' => '查看出发准备',
                        'working' when order['deliveryMode'] != 'onsite' =>
                          '查看履约进度',
                        'working'
                            when asMap(order['punches'])['arrive'] != null =>
                          '继续交付',
                        _ => '查看到场要求',
                      }, style: TextStyle(fontSize: rpx(24), color: Pa.text)),
                    ),
                    PaIcon(
                      Icons.chevron_right,
                      size: rpx(32),
                      color: Pa.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    if (!current) return PaBox(onTap: open, child: content);
    return Material(
      color: Pa.primary1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(rpx(24)),
        side: const BorderSide(color: Pa.primary4),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: EdgeInsets.all(rpx(26)), child: content),
    );
  }
}

/* ---------------- 日程 ---------------- */

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key, required this.biz, this.embedded = false});
  final BizRepository biz;
  final bool embedded;
  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  String? _picked;

  bool _editing = false;

  static const _adjustLabel = '调整可接活时间 ›';
  static const _suggestion = '这个时间段，最近有合适你的活，建议加到可接活时间里面去。';

  String _duration(int minutes) {
    final hours = minutes ~/ 60, remainder = minutes % 60;
    if (hours == 0) return '$remainder 分钟';
    return '$hours 小时${remainder == 0 ? '' : ' $remainder 分钟'}';
  }

  Future<void> _adjust(Availability current, String today) async {
    if (_editing) return;
    _editing = true;
    try {
      final next = await showWeeklyTimeSheet(context, current, today);
      if (next == null || !mounted) return;
      await submit(
        context,
        () => widget.biz.write('delegation/profile', {
          'availability': next.toJson(),
        }, method: 'PUT'),
        done: '可接活时间已更新',
      );
    } finally {
      _editing = false;
    }
  }

  Widget _adjustAction(VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Text(
      _adjustLabel,
      style: TextStyle(
        fontSize: rpx(24),
        fontWeight: FontWeight.w600,
        color: Pa.primary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PaPage(
    title: '我的日程',
    showBack: !widget.embedded,
    body: BizLoader<Json>(
      biz: widget.biz,
      load: () => widget.biz.calendar(),
      build: (context, data) {
        final days = asMaps(data['days']);
        if (days.isEmpty) return const PaEmpty(title: '还没有日程');
        final day = days.firstWhere(
          (d) => d['key'] == (_picked ?? data['today']),
          orElse: () => days.first,
        );
        final rows = asMaps(day['rows'])
            .where((row) => row['kind'] != 'gap')
            .toList();
        final empty = asMap(day['empty']);
        final insight = data['insight'] as String? ?? '';
        final VoidCallback? adjust = switch ((
          data['availability'],
          data['today'],
        )) {
          (final Map<Object?, Object?> availability, final String today) =>
            () => _adjust(Availability.fromJson(availability), today),
          _ => null,
        };
        final week = asMap(data['weeklyTime']);
        final Widget? analysis = switch (week) {
          {
            'delegatedMinutes': final int delegated,
            'assignedMinutes': final int assigned,
            'pendingMinutes': final int pending,
          } =>
            BrokerInsight(
              '已委托了 ${_duration(delegated)}，其中 ${_duration(assigned)}已安排任务，其他时间安排好任务后，我会及时通知你',
              title: '本周还有 ${_duration(pending)}待安排',
              action: adjust == null ? null : _adjustAction(adjust),
            ),
          _ when insight.isNotEmpty => BrokerInsight(insight),
          _ => null,
        };
        final side = rpx(32);
        final gap = rpx(24);
        return NestedScrollView(
          headerSliverBuilder: (_, _) => [
            if (analysis != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(side, rpx(16), side, gap / 2),
                  child: analysis,
                ),
              ),
            PinnedHeaderSliver(
              child: ColoredBox(
                color: Pa.page,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    analysis == null ? rpx(16) : gap / 2,
                    side,
                    gap / 2,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: rpx(14),
                      children: [
                        for (final d in days)
                          _dayChip(d, d['key'] == day['key']),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(side, gap / 2, side, rpx(56)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: [
                PaTitle(
                  day['title'] as String? ?? '',
                  trailing: PaNote(day['summary'] as String? ?? ''),
                ),
                if (rows.isEmpty)
                  PaBox(
                    padding: EdgeInsets.all(rpx(44)),
                    child: Column(
                      spacing: rpx(12),
                      children: [
                        Text(
                          empty['title'] as String? ?? '',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: rpx(26),
                            fontWeight: FontWeight.w600,
                            color: Pa.text,
                          ),
                        ),
                        if (empty['desc'] case final String desc
                            when desc.isNotEmpty)
                          Text(
                            desc,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: rpx(22),
                              height: 1.6,
                              color: Pa.muted,
                            ),
                          ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: [
                      for (final (i, row) in rows.indexed)
                        _row(
                          context,
                          row,
                          last: i == rows.length - 1,
                          adjust: adjust,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _dayChip(Json d, bool on) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      onTap: () => setState(() => _picked = d['key'] as String),
      child: Container(
        width: rpx(100),
        padding: EdgeInsets.symmetric(vertical: rpx(14)),
        decoration: BoxDecoration(
          color: on ? Pa.primary : Pa.card,
          borderRadius: BorderRadius.circular(rpx(26)),
        ),
        child: Opacity(
          opacity: d['past'] == true && !on ? .5 : 1,
          child: Column(
            spacing: rpx(4),
            children: [
              Text(
                d['week'] as String,
                style: TextStyle(
                  fontSize: rpx(20),
                  color: on ? Colors.white70 : Pa.muted,
                ),
              ),
              Text(
                '${d['date']}',
                style: TextStyle(
                  fontSize: rpx(32),
                  fontWeight: FontWeight.w700,
                  color: on ? Colors.white : Pa.text,
                ),
              ),
              Text(
                d['load'] as String,
                style: TextStyle(
                  fontSize: rpx(20),
                  fontWeight: FontWeight.w600,
                  color: on
                      ? Colors.white
                      : switch (d['loadTone']) {
                          'busy' => Pa.primary,
                          'free' => paSuccess,
                          _ => Pa.disabled,
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _row(
    BuildContext context,
    Json row, {
    required bool last,
    required VoidCallback? adjust,
  }) {
    final now = row['kind'] == 'now', task = row['kind'] == 'task';
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: rpx(78),
            child: Padding(
              padding: EdgeInsets.only(top: task ? rpx(26) : rpx(4)),
              child: Text(
                row['time'] as String? ?? '',
                style: TextStyle(
                  fontSize: rpx(22),
                  color: now ? paDanger : Pa.muted,
                ),
              ),
            ),
          ),
          SizedBox(
            width: rpx(30),
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!last)
                  Positioned(
                    top: task ? 22 : 8,
                    bottom: 0,
                    child: Container(width: 1, color: Pa.border),
                  ),
                Padding(
                  padding: EdgeInsets.only(top: task ? rpx(36) : rpx(14)),
                  child: Container(
                    width: rpx(14),
                    height: rpx(14),
                    decoration: BoxDecoration(
                      color: now
                          ? paDanger
                          : task
                          ? Pa.primary
                          : Pa.border,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: rpx(12)),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: rpx(22)),
              child: switch (row['kind']) {
                'now' => Row(
                  spacing: rpx(14),
                  children: [
                    Expanded(
                      child: Divider(height: rpx(34), color: paDanger),
                    ),
                    Text(
                      '现在',
                      style: TextStyle(fontSize: rpx(20), color: paDanger),
                    ),
                  ],
                ),
                'task' => _task(context, row),
                'entrusted' || 'suggestion' => _availabilityRow(row, adjust),
                _ => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PaNote(
                      row['text'] as String? ?? '',
                      color: row['handed'] == true ? Pa.primary : Pa.muted,
                    ),
                    if (row['warn'] case final String warn when warn.isNotEmpty)
                      PaNote(warn, color: paWarning),
                  ],
                ),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _availabilityRow(Json row, VoidCallback? adjust) {
    final suggestion = row['kind'] == 'suggestion';
    final textStyle = TextStyle(
      fontSize: rpx(24),
      height: 1.55,
      color: Pa.secondary,
    );
    return Container(
      padding: EdgeInsets.all(rpx(22)),
      decoration: BoxDecoration(
        color: suggestion ? const Color(0xfffffbe6) : Colors.transparent,
        border: Border.all(color: Pa.border),
        borderRadius: BorderRadius.circular(rpx(22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: rpx(8),
        children: [
          PaTitle(
            suggestion ? '空闲 · 未委托' : '空闲 · 已委托',
            trailing: PaNote("${row['time']}–${row['end']}"),
            size: rpx(26),
          ),
          if (suggestion)
            Text.rich(
              TextSpan(
                text: _suggestion,
                children: [
                  if (adjust != null)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: _adjustAction(adjust),
                    ),
                ],
              ),
              style: textStyle,
            )
          else
            Text(
              row['paused'] == true ? '找活已暂停' : '我正在找这个时间段的活，有合适的会及时安排给你',
              style: textStyle,
            ),
        ],
      ),
    );
  }

  Widget _task(BuildContext context, Json row) {
    final locked = row['locked'] == true;
    final id = row['orderId'] as String?;
    final tone = switch (row['status']) {
      'working' => 'success',
      'review' || 'late' => 'warning',
      'missed' => 'danger',
      'ready' when !locked => 'primary',
      _ => 'neutral',
    };
    return Opacity(
      opacity: row['status'] == 'done' || locked ? .7 : 1,
      child: PaBox(
        padding: EdgeInsets.all(rpx(26)),
        onTap: locked
            ? () => toast(context, '这一单还没开放，第 1 单完成后自动开放')
            : id == null
            ? null
            : () => context.push(Routes.fulfill(id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: rpx(8),
          children: [
            Row(
              children: [
                Expanded(child: PaNote(row['span'] as String? ?? '')),
                StatusTag(row['tag'] as String? ?? '', tone: tone),
              ],
            ),
            PaTitle(row['title'] as String? ?? '', size: rpx(28)),
            PaNote(row['place'] as String? ?? ''),
            if (row['note'] case final String note when note.isNotEmpty)
              PaNote(note, color: Pa.secondary),
          ],
        ),
      ),
    );
  }
}

/* ---------------- 消息 ---------------- */

/// [panel]：首页的消息面板带筛选；独立的系统消息页打开即标为已读。
class NoticesPage extends StatefulWidget {
  const NoticesPage({super.key, required this.biz, this.panel = false});
  final BizRepository biz;
  final bool panel;
  @override
  State<NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends State<NoticesPage> {
  var _filter = 'all';

  /// 打开系统消息页就算看过；本次仍保留新消息的圆点。
  Future<({List<Json> all, List<Json> rows})>? _first;

  Future<({List<Json> all, List<Json> rows})> _load() async {
    if (!widget.panel) {
      return _first ??= _loadAll(markBusinessRead: true);
    }
    final data = await _loadAll(markBusinessRead: false);
    final rows = _filter == 'all'
        ? data.all
        : await widget.biz.list('notices', {
            'isRead': _filter == 'unread' ? '0' : '1',
          });
    return (all: data.all, rows: rows);
  }

  Future<({List<Json> all, List<Json> rows})> _loadAll({
    required bool markBusinessRead,
  }) async {
    final [rows, system] = await Future.wait([
      widget.biz.list('notices'),
      widget.biz.systemNotices(),
    ]);
    if (markBusinessRead) {
      if (rows.any((r) => r['unread'] == true)) {
        await widget.biz.write('noticesRead', {});
      }
    }
    final merged = [...rows, ...system]
      ..sort((a, b) => (b['at'] as num? ?? 0).compareTo(a['at'] as num? ?? 0));
    return (all: merged, rows: merged);
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: widget.panel ? '消息' : '系统消息',
    body: BizLoader<({List<Json> all, List<Json> rows})>(
      key: ValueKey(widget.panel ? _filter : 'notice'),
      biz: widget.biz,
      load: _load,
      build: (context, data) {
        final all = data.all;
        final rows = data.rows;
        final messages = PaList(
          children: [
            if (all.isEmpty)
              const PaEmpty(
                icon: Icons.notifications_none,
                title: '暂无系统消息',
                desc: '接单、验收和退款通知会出现在这里',
              )
            else if (rows.isEmpty)
              PaEmpty(
                icon: Icons.notifications_none,
                title: _filter == 'unread' ? '没有未读通知' : '没有已读通知',
                desc: '换个分类看看',
                action: '查看全部',
                onAction: () => setState(() => _filter = 'all'),
              )
            else
              PaCells(
                children: [for (final n in rows.take(40)) _row(context, n)],
              ),
            if (rows.length > 40) const PaNote('更早的通知没展开，这里只显示最近 40 条'),
            if (widget.panel)
              const Center(child: PaNote('消息与交付分开记录，正式成果请在订单内提交')),
          ],
        );
        if (!widget.panel) return messages;
        final unreadCount = all.where((n) => n['unread'] == true).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(rpx(32), rpx(16), rpx(32), rpx(8)),
              child: FilterTabs(
                items: {
                  'all': ('全部', all.length),
                  'unread': ('未读', unreadCount),
                  'read': ('已读', all.length - unreadCount),
                },
                value: _filter,
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            Expanded(child: messages),
          ],
        );
      },
    ),
  );

  Widget _row(BuildContext context, Json n) => InkWell(
    onTap: n['orderId'] is! String
        ? null
        : () async {
            final id = n['orderId'] as String;
            if (widget.panel && n['unread'] == true) {
              await submit(
                context,
                () => widget.biz.write('noticeRead', {'messageId': n['id']}),
              );
            }
            if (context.mounted) await context.push(Routes.fulfill(id));
          },
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: rpx(30), vertical: rpx(22)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: rpx(22),
        children: [
          Badge(
            isLabelVisible: n['unread'] == true,
            smallSize: 8,
            backgroundColor: paDanger,
            child: Container(
              width: rpx(52),
              height: rpx(52),
              decoration: const BoxDecoration(
                color: Pa.primary1,
                shape: BoxShape.circle,
              ),
              child: PaIcon(
                Icons.notifications_none,
                size: rpx(30),
                color: Pa.primary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: rpx(4),
              children: [
                PaTitle(
                  n['title'] as String? ?? '',
                  size: rpx(26),
                  trailing: PaNote(n['time'] as String? ?? ''),
                ),
                PaNote(n['text'] as String? ?? '', color: Pa.secondary),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/* ---------------- 我的 ---------------- */

class MinePage extends StatelessWidget {
  const MinePage({
    super.key,
    required this.biz,
    required this.onLogout,
    this.embedded = false,
  });
  final BizRepository biz;
  final Future<void> Function() onLogout;
  final bool embedded;

  @override
  Widget build(BuildContext context) => BizLoader<(Json, Json)>(
    biz: biz,
    // 资料读不到时入口和退出登录照样能用，只是不显示资料。
    load: () async {
      try {
        final [profile, credit] = await Future.wait([
          biz.map('profile'),
          biz.map('credit'),
        ]);
        return (profile, credit);
      } catch (_) {
        return (const <String, dynamic>{}, const <String, dynamic>{});
      }
    },
    build: (context, data) {
      final (profile, credit) = data;
      final name = profile['name'] as String? ?? '';
      final phone = profile['phone'] as String? ?? '';
      final verified = profile['verified'] == true;
      final identityColor = verified ? const Color(0xff2d771a) : Pa.primary;
      final identityBackground = verified
          ? const Color(0xfff6ffed)
          : Pa.primary1;
      void openIdentity() => context.push('/pages/account/realname');
      return PaPage(
        title: '我的',
        showBack: !embedded,
        actions: [
          // 右缘和下面的卡片对齐。
          Padding(
            padding: EdgeInsets.only(right: rpx(24)),
            child: IconButton(
              tooltip: '消息',
              padding: EdgeInsets.zero,
              onPressed: () =>
                  context.push(Routes.assistantFunction('messages')),
              icon: Container(
                width: rpx(72),
                height: rpx(72),
                alignment: Alignment.center,
                child: Badge(
                  isLabelVisible: profile['unread'] == true,
                  smallSize: 8,
                  backgroundColor: paDanger,
                  child: PaIcon(
                    Icons.chat_bubble_outline,
                    size: rpx(38),
                    color: Pa.secondary,
                  ),
                ),
              ),
            ),
          ),
        ],
        body: PaList(
          children: [
            PaBox(
              child: Row(
                spacing: rpx(22),
                children: [
                  CircleAvatar(
                    radius: rpx(56),
                    backgroundColor: const Color(0xff222222),
                    child: Text(
                      name.isEmpty ? '我' : name.substring(0, 1),
                      style: TextStyle(
                        fontSize: rpx(45),
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: rpx(14),
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              name.isEmpty
                                  ? (phone.isEmpty
                                        ? '新用户'
                                        : '${phone.substring(0, 3)}****${phone.substring(7)}')
                                  : name,
                              style: TextStyle(
                                fontSize: rpx(38),
                                fontWeight: FontWeight.w700,
                                color: Pa.text,
                              ),
                            ),
                            if (!verified || name.isNotEmpty)
                              Semantics(
                                button: true,
                                label: verified ? '已实名' : '去实名认证',
                                onTap: openIdentity,
                                excludeSemantics: true,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(rpx(30)),
                                  onTap: openIdentity,
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      vertical: rpx(6),
                                    ),
                                    child: Ink(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: rpx(13),
                                        vertical: rpx(7),
                                      ),
                                      decoration: BoxDecoration(
                                        color: identityBackground,
                                        border: Border.all(
                                          color: identityColor.withValues(
                                            alpha: 0.18,
                                          ),
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        spacing: rpx(6),
                                        children: [
                                          Icon(
                                            verified
                                                ? Icons.verified_user_outlined
                                                : Icons.shield_outlined,
                                            size: rpx(22),
                                            color: identityColor,
                                          ),
                                          Text(
                                            verified ? '已实名' : '去实名',
                                            style: TextStyle(
                                              fontSize: rpx(21),
                                              height: 1.2,
                                              fontWeight: FontWeight.w600,
                                              color: identityColor,
                                            ),
                                          ),
                                          PaIcon(
                                            Icons.chevron_right,
                                            size: rpx(17),
                                            color: identityColor,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Row(
                          children: [
                            PaNote(profile['phone'] as String? ?? '手机号未显示'),
                            Semantics(
                              button: true,
                              label: '更换手机号',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () =>
                                    context.push('/pages/account/change-phone'),
                                child: SizedBox(
                                  width: rpx(72),
                                  height: rpx(52),
                                  child: PaIcon(
                                    Icons.edit_outlined,
                                    size: rpx(26),
                                    color: Pa.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        LocationRow(biz: biz),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (credit.isNotEmpty) ...[
              const PaTitle('信用'),
              PaBox(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: rpx(32),
                        vertical: rpx(28),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: rpx(4),
                            children: [
                              Text.rich(
                                TextSpan(
                                  text: '+${credit['recentGain'] ?? 0}',
                                  style: TextStyle(
                                    fontFamily: paNumberFont,
                                    fontFamilyFallback: paNumberFallback,
                                    fontSize: rpx(72),
                                  ),
                                  children: [
                                    TextSpan(
                                      text: ' 分',
                                      style: TextStyle(fontSize: rpx(28)),
                                    ),
                                  ],
                                ),
                                style: const TextStyle(
                                  height: 1,
                                  fontWeight: FontWeight.w700,
                                  color: Pa.primary,
                                ),
                              ),
                              PaNote('近 7 天加分', size: rpx(24)),
                            ],
                          ),
                          _ring(credit),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Pa.divider),
                    PaCell(
                      title: '计分明细',
                      onTap: () =>
                          context.push('/pages/credit-records/credit-records'),
                    ),
                  ],
                ),
              ),
            ],
            PaBox(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, (title, items)) in _groups.indexed)
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(
                        rpx(14),
                        rpx(20),
                        rpx(14),
                        rpx(12),
                      ),
                      decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : Border(
                                top: BorderSide(
                                  color: Pa.divider,
                                  width: rpx(1),
                                ),
                              ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(left: rpx(12)),
                            child: Text(
                              title,
                              style: TextStyle(
                                fontSize: rpx(24),
                                height: 40 / 24,
                                fontWeight: FontWeight.w700,
                                color: Pa.text,
                              ),
                            ),
                          ),
                          LayoutBuilder(
                            builder: (context, box) => Wrap(
                              runSpacing: 4,
                              children: [
                                for (final (label, icon, path) in items)
                                  SizedBox(
                                    width: box.maxWidth / 3,
                                    height: rpx(130),
                                    child: _feature(context, label, icon, path),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            PaBox(
              padding: EdgeInsets.symmetric(vertical: rpx(26)),
              onTap: () async {
                final sure = await ask(
                  context,
                  title: '退出登录',
                  content: '退出后需要重新验证手机号才能登录。',
                  confirm: '退出登录',
                );
                if (sure) await onLogout();
              },
              child: Center(
                child: Text(
                  '退出登录',
                  style: TextStyle(fontSize: rpx(28), color: Pa.text),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  static const _groups = [
    (
      '常用功能',
      [
        ('我的赚钱偏好', Icons.calendar_today_outlined, '/pages/entrust/entrust'),
        ('我的评价', Icons.star_outline, '/pages/account/features?section=reviews'),
        (
          '技能认证',
          Icons.workspace_premium_outlined,
          '/pages/account/features?section=certificates',
        ),
        ('保单理赔', Icons.shield_outlined, '/pages/fulfill/insurance'),
        ('我的合同', Icons.description_outlined, '/pages/account/contracts'),
      ],
    ),
    (
      '通用功能',
      [
        ('关于这个作品', Icons.info_outline, '/pages/about'),
        (
          '平台规则',
          Icons.receipt_long_outlined,
          '/pages/account/features?section=rules',
        ),
      ],
    ),
  ];

  Widget _feature(
    BuildContext context,
    String label,
    IconData icon,
    String path,
  ) {
    void open() {
      if (path.isEmpty) {
        contactSupport(context);
      } else {
        context.push(path);
      }
    }

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        borderRadius: BorderRadius.circular(rpx(22)),
        onTap: open,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: rpx(10),
          children: [
            Container(
              width: rpx(64),
              height: rpx(64),
              decoration: BoxDecoration(
                color: Pa.primary1,
                borderRadius: BorderRadius.circular(rpx(20)),
              ),
              child: PaIcon(icon, size: rpx(34), color: Pa.primary),
            ),
            Text(
              label,
              style: TextStyle(fontSize: rpx(24), height: 1.4, color: Pa.text),
            ),
          ],
        ),
      ),
    );
  }

  /// 信用分圆环：深色一段是近 7 天加的分。
  Widget _ring(Json credit) {
    final score = credit['score'] as num?;
    final max = credit['maxScore'] as num? ?? 0;
    final current = score == null || max <= 0 ? 0.0 : (score / max).toDouble();
    final gain = max <= 0 ? 0 : (credit['recentGain'] as num? ?? 0) / max;
    return SizedBox.square(
      dimension: rpx(192),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _RingPainter(
              base: (current - gain).clamp(0, 1).toDouble(),
              value: current.clamp(0, 1).toDouble(),
              width: rpx(12),
            ),
          ),
          Center(
            child: SizedBox(
              width: rpx(160),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${score ?? '—'}',
                      style: TextStyle(
                        fontFamily: paNumberFont,
                        fontFamilyFallback: paNumberFallback,
                        fontSize: rpx(64),
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: Pa.text,
                      ),
                    ),
                    PaNote(max > 0 ? '信用分 / $max' : '信用分', size: rpx(22)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CreditRecordsPage extends StatelessWidget {
  const CreditRecordsPage({super.key, required this.biz});
  final BizRepository biz;

  @override
  Widget build(BuildContext context) => PaPage(
    title: '计分明细',
    body: BizLoader<List<Json>>(
      biz: biz,
      load: () => biz.creditRecords(),
      build: (context, rows) {
        if (rows.isEmpty) return const PaEmpty(title: '暂无计分明细');
        return PaList(
          children: [
            PaCells(
              children: [
                for (final row in rows)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: rpx(30),
                      vertical: rpx(22),
                    ),
                    child: Row(
                      spacing: rpx(22),
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: rpx(8),
                            children: [
                              Text.rich(
                                TextSpan(
                                  text: row['title'] as String?,
                                  children: [
                                    if (row['stars'] == true)
                                      TextSpan(
                                        text: ' ★★★★★ 5.0',
                                        style: TextStyle(
                                          fontSize: rpx(22),
                                          color: Color(0xffe59a00),
                                        ),
                                      ),
                                  ],
                                ),
                                style: TextStyle(
                                  fontSize: rpx(26),
                                  color: Pa.text,
                                ),
                              ),
                              PaNote(row['time'] as String? ?? ''),
                            ],
                          ),
                        ),
                        Text(
                          '${row['points']} 分',
                          style: TextStyle(
                            fontFamily: paNumberFont,
                            fontFamilyFallback: paNumberFallback,
                            fontSize: rpx(28),
                            fontWeight: FontWeight.w700,
                            color: Pa.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

/// 信用分的环：原有分浅紫、近 7 天加分深紫、其余灰；三段各画各的，不叠色。
class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.base,
    required this.value,
    required this.width,
  });
  final double base;
  final double value;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    void arc(double from, double to, Color color) {
      if (to <= from) return;
      canvas.drawArc(
        rect,
        (from * 2 - .5) * math.pi,
        (to - from) * 2 * math.pi,
        false,
        paint..color = color,
      );
    }

    arc(0, base, Pa.primary1);
    arc(base, value, Pa.primary);
    arc(value, 1, Pa.divider);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.base != base || old.value != value || old.width != width;
}
