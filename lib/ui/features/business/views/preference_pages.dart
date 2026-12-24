import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/rpx.dart';
import '../../../../data/repositories/biz_repository.dart';
import '../../../../data/repositories/pa_repository.dart' show searchPlaces;
import '../../../../domain/models/availability.dart';
import '../../../../domain/models/session.dart';
import '../../../../routing/zhuanle_routes.dart' show homePath;
import '../../../core/page_kit.dart';
import '../../conversation/views/cards/card_style.dart';
import '../../conversation/views/cards/job_pick.dart';
import '../../conversation/views/cards/place_pick.dart';
import '../../conversation/views/cards/time_lines.dart';
import '../../conversation/views/cards/weekly_time_sheet.dart';
import '../../../core/pa_icon.dart';

/// 接单偏好、休工档期、我的委托、AI 经纪人记住了什么。

/* ---------------- 接单偏好 ---------------- */

class PreferencesPage extends StatelessWidget {
  const PreferencesPage({super.key, required this.biz});
  final BizRepository biz;

  @override
  Widget build(BuildContext context) => Material(
    color: Pa.page,
    child: BizLoader<Json>(
      biz: biz,
      load: () => biz.map('dispatchSetting'),
      build: (_, saved) => _PreferencesForm(biz: biz, saved: saved),
    ),
  );
}

class _PreferencesForm extends StatefulWidget {
  const _PreferencesForm({required this.biz, required this.saved});
  final BizRepository biz;
  final Json saved;
  @override
  State<_PreferencesForm> createState() => _PreferencesFormState();
}

class _PreferencesFormState extends State<_PreferencesForm> {
  late var _accepting = widget.saved['accepting'] != false;
  late var _urgent = widget.saved['urgent'] == true;
  late var _distance = (widget.saved['distance'] as num? ?? 0).toInt();
  late final _days = {..._of<num>('days').map((d) => d.toInt())};
  late final _times = {..._of<String>('times')};
  late final _hours = {..._of<num>('hours').map((h) => h.toInt())};

  List<T> _of<T>(String key) => [
    ...(widget.saved[key] as List? ?? const []).cast<T>(),
  ];

  /// 一行等宽的选项。
  Widget _row<T>(
    Map<T, String> options,
    bool Function(T) selected,
    ValueChanged<T> onTap,
  ) => Row(
    spacing: rpx(12),
    children: [
      for (final MapEntry(:key, value: label) in options.entries)
        Expanded(
          child: PaChip(
            label: label,
            wide: true,
            selected: selected(key),
            onTap: () => setState(() => onTap(key)),
          ),
        ),
    ],
  );

  Widget _many<T>(Set<T> picked, Map<T, String> options) => _row(
    options,
    picked.contains,
    (key) => picked.contains(key) ? picked.remove(key) : picked.add(key),
  );

  Widget _switch(
    String title,
    String note,
    bool value,
    ValueChanged<bool> onChanged,
  ) => PaBox(
    child: Row(
      spacing: rpx(22),
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: rpx(8),
            children: [
              PaTitle(title, size: rpx(28)),
              PaNote(note),
            ],
          ),
        ),
        Semantics(
          label: title,
          child: Switch(value: value, onChanged: onChanged),
        ),
      ],
    ),
  );

  Widget _group(List<(String, Widget)> parts) => PaBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rpx(22),
      children: [
        for (final (title, body) in parts) ...[PaTitle(title), body],
      ],
    ),
  );

  Future<void> _save() async {
    final ok = await submit(context, () async {
      await widget.biz.write('dispatchSettingSave', {'accepting': _accepting});
      return widget.biz.write('dispatchSettingSaveSlot', {
        'days': [..._days],
        'times': [..._times],
      });
    }, done: '接单偏好已保存');
    if (ok && mounted) goBack(context);
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '接单偏好',
    footer: SubmitButton(label: '保存偏好', onSubmit: _save),
    body: PaList(
      children: [
        _switch(
          '接受新任务',
          _accepting ? 'AI 经营助手会按下面的偏好为你接单' : '已暂停接单，已有订单照常履约',
          _accepting,
          (v) => setState(() => _accepting = v),
        ),
        _group([
          (
            '可接单的日子',
            _many(_days, {
              for (final d in [1, 2, 3, 4, 5, 6, 0]) d: '周${'日一二三四五六'[d]}',
            }),
          ),
          (
            '可接单的时段',
            _many(_times, const {
              '上午': '上午\n06:00–12:00',
              '下午': '下午\n12:00–18:00',
              '晚上': '晚上\n18:00–23:30',
            }),
          ),
        ]),
        _group([
          ('单次服务时长', _many(_hours, const {1: '1 小时', 2: '2 小时', 4: '4 小时'})),
          (
            '最远通勤距离',
            _row(
              const {3: '3 公里', 5: '5 公里', 10: '10 公里', 0: '不限'},
              (d) => _distance == d,
              (d) => _distance = d,
            ),
          ),
        ]),
        _switch(
          '接受当天加急任务',
          '距离服务开始不足 6 小时的订单，通常服务费更高',
          _urgent,
          (v) => setState(() => _urgent = v),
        ),
      ],
    ),
  );
}

/* ---------------- 休工档期 ---------------- */

class OffSchedulePage extends StatefulWidget {
  const OffSchedulePage({super.key, required this.biz});
  final BizRepository biz;
  @override
  State<OffSchedulePage> createState() => _OffSchedulePageState();
}

class _OffSchedulePageState extends State<OffSchedulePage> {
  String? _start, _end;
  var _allDay = true;

  Future<String?> _pick(String? current) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current ?? '') ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    return date == null ? null : dateKey(date);
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: '休工档期',
    body: BizLoader<List<Json>>(
      biz: widget.biz,
      load: () => widget.biz.list('offSchedule'),
      build: (context, rows) => PaList(
        children: [
          if (rows.isEmpty)
            const PaEmpty(
              icon: Icons.calendar_today_outlined,
              title: '还没有休工档期',
              desc: '添加后这段时间不会给你安排任务',
            ),
          for (final r in rows)
            PaBox(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: rpx(8),
                      children: [
                        PaTitle(
                          r['dateRangeDisplay'] as String? ?? '',
                          size: rpx(28),
                        ),
                        PaNote(
                          r['isAllDay'] == true
                              ? '全天不接单'
                              : (r['timeSlotsDisplay'] as String?)
                                        ?.isNotEmpty ==
                                    true
                              ? '${r['timeSlotsDisplay']}'
                              : '部分时段不接单',
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => submit(
                      context,
                      () => widget.biz.write('offScheduleDelete', {
                        'id': r['id'],
                      }),
                      done: '已删除',
                    ),
                    child: const Text('删除', style: TextStyle(color: paDanger)),
                  ),
                ],
              ),
            ),
          PaBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: rpx(22),
              children: [
                PaTitle('新增休工档期', size: rpx(28)),
                Row(
                  spacing: rpx(14),
                  children: [
                    PaChip(
                      label: _start ?? '开始日期',
                      selected: _start != null,
                      onTap: () async {
                        final d = await _pick(_start);
                        if (d != null && mounted) setState(() => _start = d);
                      },
                    ),
                    const PaNote('至'),
                    PaChip(
                      label: _end ?? '结束日期',
                      selected: _end != null,
                      onTap: () async {
                        final d = await _pick(_end ?? _start);
                        if (d != null && mounted) setState(() => _end = d);
                      },
                    ),
                  ],
                ),
                Row(
                  spacing: rpx(14),
                  children: [
                    Semantics(
                      label: '全天不接单',
                      child: Switch(
                        value: _allDay,
                        onChanged: (v) => setState(() => _allDay = v),
                      ),
                    ),
                    PaNote('全天不接单', size: rpx(24)),
                  ],
                ),
                SubmitButton(
                  label: '保存休工档期',
                  onSubmit: () async {
                    final ok = await submit(
                      context,
                      () => widget.biz.write('offScheduleSave', {
                        'startDate': _start ?? '',
                        'endDate': _end ?? '',
                        'isAllDay': _allDay,
                      }),
                      done: '已保存',
                    );
                    if (ok && mounted) setState(() => _start = _end = null);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/* ---------------- 我的委托 ---------------- */

class EntrustPage extends StatefulWidget {
  const EntrustPage({super.key, required this.biz});
  final BizRepository biz;
  @override
  State<EntrustPage> createState() => _EntrustPageState();
}

class _EntrustPageState extends State<EntrustPage> {
  var _switching = false;

  Future<void> _entrust(bool on) async {
    setState(() => _switching = true);
    await submit(
      context,
      () => widget.biz.write('dispatchSettingSave', {'accepting': on}),
      done: on ? '好，我接着打理你的时间' : '好，这段时间我先不接新活，已经接下的照常进行',
    );
    if (mounted) setState(() => _switching = false);
  }

  Future<void> _save(String route, Json change, String done) =>
      submit(context, () => widget.biz.write(route, change), done: done);

  Future<void> _jobs(Json d) async {
    List<String> of(String key) => [
      ...(d[key] as List? ?? const []).cast<String>(),
    ];
    final picked = await showJobPickSheet(
      context,
      of('options'),
      of('entries'),
      10,
      const [],
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    await _save('dispatchSettingSaveJobTypes', {
      'jobs': picked,
    }, '擅长干的已更新，从下一单开始按这些找。');
  }

  Future<void> _place() async {
    final place = await showMapPickSheet(
      context,
      null,
      (keyword) =>
          searchPlaces(widget.biz.gateway, widget.biz.session, keyword),
    );
    if (place == null || !mounted) return;
    await _save('dispatchSettingSaveAddress', {
      'placeId': place.id,
    }, '出发地已更新，从下一单开始按这里算通勤。');
  }

  Future<void> _time(Availability current, String today) async {
    final next = await showWeeklyTimeSheet(context, current, today);
    if (next == null || !mounted) return;
    await _save('dispatchSettingSaveSlot', {
      'availability': next.toJson(),
    }, '新的时间从下一单开始用，已经接下的单照常按时履约。');
  }

  Widget _edit(VoidCallback onTap, String what) => Semantics(
    // 只有「修改」能点：单独成一个按钮，不和整张卡合并。
    container: true,
    label: '修改$what',
    button: true,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.only(left: rpx(22)),
        child: Text(
          '修改',
          style: TextStyle(
            fontSize: rpx(26),
            fontWeight: FontWeight.w500,
            color: Pa.primary,
          ),
        ),
      ),
    ),
  );

  /// 白卡：标题一行，通栏细线，下面是内容。
  Widget _card(String title, Widget child, {Widget? trailing}) => PaBox(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(30), rpx(34), rpx(30), rpx(22)),
          child: PaTitle(title, trailing: trailing),
        ),
        const Divider(height: 1, thickness: 1, color: Pa.divider),
        child,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => PaPage(
    title: '我的委托',
    body: BizLoader<Json>(
      biz: widget.biz,
      load: () async {
        try {
          return await widget.biz.map('delegation');
        } catch (_) {
          // 读取失败（如尚未完成首单）时退回空态。
          return const <String, dynamic>{};
        }
      },
      build: (context, d) {
        if (d['handed'] != true) {
          return PaEmpty(
            icon: Icons.calendar_today_outlined,
            title: '尚未设置委托',
            desc: '在会话中把可用时间交给助理，就能在这里查看和调整',
            action: '返回会话',
            onAction: () => goBack(context),
          );
        }
        final on = d['paused'] != true;
        final place = d['place'] as String? ?? '';
        final availability = Availability.fromJson(d['availability']);
        final entries = d['entries'] as List? ?? const [];
        final times = [
          summarizeSlots(availability),
          if (availability.weeklyHours > 0)
            '每周约 ${formatHours(availability.weeklyHours)} 小时',
        ].where((part) => part.isNotEmpty).join(' · ');
        return PaList(
          children: [
            PaBox(
              padding: EdgeInsets.symmetric(
                horizontal: rpx(30),
                vertical: rpx(14),
              ),
              child: Row(
                spacing: rpx(14),
                children: [
                  Container(
                    width: rpx(14),
                    height: rpx(14),
                    decoration: BoxDecoration(
                      color: on ? paSuccess : Pa.disabled,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(child: PaTitle(on ? '正在委托中' : '委托已停止')),
                  Semantics(
                    label: '委托开关',
                    child: Switch(
                      value: on,
                      onChanged: _switching ? null : _entrust,
                    ),
                  ),
                ],
              ),
            ),
            _card(
              '擅长干的',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PaNote('共 ${entries.length} 项', color: Pa.secondary),
                  SizedBox(width: rpx(14)),
                  _edit(() => _jobs(d), '擅长干的'),
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  rpx(30),
                  rpx(26),
                  rpx(30),
                  rpx(34),
                ),
                child: Wrap(
                  spacing: rpx(14),
                  runSpacing: 8,
                  children: [
                    for (final job in entries)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: rpx(22),
                          vertical: rpx(14),
                        ),
                        decoration: BoxDecoration(
                          color: Pa.primary1,
                          borderRadius: BorderRadius.circular(rpx(34)),
                        ),
                        child: Text(
                          '$job',
                          style: TextStyle(
                            fontSize: rpx(24),
                            fontWeight: FontWeight.w600,
                            color: Pa.primary8,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _card(
              '常用出发地',
              Semantics(
                container: true,
                button: true,
                label: '修改常用出发地',
                child: InkWell(
                  onTap: _place,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      rpx(30),
                      rpx(22),
                      rpx(30),
                      rpx(30),
                    ),
                    child: Row(
                      spacing: rpx(14),
                      children: [
                        PaIcon(
                          Icons.location_on_outlined,
                          size: rpx(30),
                          color: Pa.text,
                        ),
                        Expanded(
                          child: Text(
                            place.isEmpty ? '通过地图搜索' : place,
                            style: TextStyle(
                              fontSize: rpx(26),
                              fontWeight: FontWeight.w600,
                              color: Pa.text,
                            ),
                          ),
                        ),
                        Text(
                          '›',
                          style: TextStyle(
                            fontSize: rpx(38),
                            height: 1.1,
                            color: Pa.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _card(
              '可接活的时间',
              trailing: _edit(
                () => _time(availability, d['today'] as String? ?? ''),
                '可接活的时间',
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  rpx(30),
                  rpx(22),
                  rpx(30),
                  rpx(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (times.isNotEmpty)
                      Text(
                        times,
                        style: TextStyle(
                          fontSize: rpx(24),
                          height: 1.6,
                          color: Pa.text,
                        ),
                      ),
                    TimeLines(availability, maxRows: 3),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: rpx(8)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: rpx(10),
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: rpx(8)),
                    child: PaIcon(
                      Icons.info_outline,
                      size: rpx(24),
                      color: Pa.secondary,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '委托修改后，下一次找活开始生效。已经安排的活要照常履约',
                      style: TextStyle(
                        fontSize: rpx(22),
                        height: 1.7,
                        color: Pa.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

/* ---------------- AI 经纪人记住了什么 ---------------- */

class MemoryPage extends StatelessWidget {
  const MemoryPage({super.key, required this.biz});
  final BizRepository biz;

  Future<Json> _post(String name, Json data) => biz.gateway.request(
    'POST',
    '/agent/memory/$name',
    token: biz.session.token,
    data: data,
  );

  Future<(List<Json>, num)> _load() async {
    final result = await _post('list', const {});
    final data = result['data'] as Map? ?? const {};
    return (
      [
        for (final item in data['items'] as List? ?? const [])
          Json.from((item as Map)['view'] as Map),
      ],
      result['resetEpoch'] as num? ?? 0,
    );
  }

  static const _icons = {
    'medal': Icons.workspace_premium_outlined,
    'clock': Icons.schedule,
    'location': Icons.location_on_outlined,
    'home': Icons.storefront_outlined,
    'check-circle': Icons.check_circle_outline,
  };

  Future<void> _remove(BuildContext context, Json row, num epoch) async {
    final sure = await ask(
      context,
      title: '删掉这条记忆？',
      content:
          '${row['kindLabel']}：${row['valueText']}。${row['canEdit'] == true ? '删掉后 AI 经纪人就不再按「${row['valueText']}」来推荐了，删除后无法恢复。' : '这条经历由履约记录汇总，删掉后不会自动恢复。'}',
      confirm: '删除',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await submit(
      context,
      () => _post('delete', {
        'itemId': row['id'],
        'expectedVersion': row['version'],
        'resetEpoch': epoch,
      }),
      done: '已删掉这条记忆',
    );
    biz.invalidate();
  }

  Future<void> _clear(BuildContext context, int total, num epoch) async {
    final sure = await ask(
      context,
      title: '清空全部记忆？',
      content: 'AI 经纪人会忘掉当前全部 $total 条信息（长期与临时都会清掉），清空后无法恢复。',
      confirm: '清空全部',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await submit(
      context,
      () => _post('clear', {
        'scope': 'all',
        'confirmAll': true,
        'resetEpoch': epoch,
      }),
      done: '已清空全部记忆',
    );
    biz.invalidate();
  }

  @override
  Widget build(BuildContext context) => PaPage(
    title: 'AI 经纪人记住了什么',
    body: BizLoader<(List<Json>, num)>(
      biz: biz,
      load: _load,
      build: (context, value) {
        final (rows, epoch) = value;
        void chat() => context.go(homePath);
        return PaList(
          children: [
            PaNote('这些是 AI 经纪人记住的关于你的信息，可以改也可以删', size: rpx(24)),
            if (rows.isEmpty)
              PaEmpty(
                icon: Icons.auto_awesome_outlined,
                title: 'AI 经纪人还没记住什么',
                desc: '在对话里说说你的班次、区域或门店偏好，AI 经纪人会记下来',
                action: '去和 AI 经纪人说',
                onAction: chat,
              ),
            for (final (title, temporary) in const [
              ('长期记住的', false),
              ('临时记住的', true),
            ])
              if (rows.where((r) => (r['isTemporary'] == true) == temporary)
                  case final group when group.isNotEmpty)
                PaCells(
                  title: '$title（${group.length} 条）',
                  children: [for (final r in group) _row(context, r, epoch)],
                ),
            if (rows.isNotEmpty) ...[
              PaButton(
                label: '清空全部记忆',
                kind: PaButtonKind.soft,
                height: rpx(82),
                onPressed: () => _clear(context, rows.length, epoch),
              ),
              PaNote('会清掉 AI 经纪人记住的全部 ${rows.length} 条信息，清空后无法恢复'),
              PaBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: rpx(14),
                  children: [
                    PaNote(
                      '要改哪条？直接跟 AI 经纪人说就行，比如「以后只上早班」或「换成徐汇区」。',
                      size: rpx(24),
                      color: Pa.secondary,
                    ),
                    TextButton(
                      onPressed: chat,
                      child: const Text('去和 AI 经纪人说'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    ),
  );

  Widget _row(BuildContext context, Json r, num epoch) => PaCell(
    icon: _icons[r['icon']] ?? Icons.auto_awesome_outlined,
    title: r['valueText'] as String? ?? '',
    desc: [
      '${r['kindLabel']}',
      '${r['metaText']}',
      if (r['canEdit'] != true) '以履约记录为准，不能手动修改',
    ].join('\n'),
    trailing: TextButton(
      onPressed: () => _remove(context, r, epoch),
      child: const Text('删除', style: TextStyle(color: paDanger)),
    ),
  );
}
