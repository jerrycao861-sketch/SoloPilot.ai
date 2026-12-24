import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/rpx.dart';
import '../../../../../../domain/models/availability.dart';
import '../../../../../../domain/models/conversation.dart';
import '../card_style.dart';
import '../pa_catalog.dart' show CardScope;
import '../job_pick.dart' show showJobPickSheet;
import '../place_pick.dart' show showMapPickSheet;
import '../weekly_time_sheet.dart' show showWeeklyTimeSheet;
import '../../../../../core/pa_icon.dart';

/// 新用户三问的四张卡（zhuanle/v1：IntakeJobs、IntakePlace、IntakeTime、IntakeReview）。
/// 卡面按 原设计稿 的 JobPickCard.vue、JourneyFinal.vue 的出发地卡、TimePickCard.vue、
/// FindWorkConfirmCard.vue 移植；尺寸按 旧版 App 的 px / rpx ÷ 2。卡上的事实（时段汇总、分组、
/// 每周小时数、评估）都由服务端算好下发，客户端只负责显示和回传选择。

const _accentSoft = Pa.primary1;
const _doneTag = Color(0xff3c2a9c);

bool _busy(BuildContext context) => CardScope.maybeBusy(context);

VoidCallback? _send(BuildContext context, NodeAction? action) =>
    action == null || _busy(context) ? null : () => unawaited(action());

List<String> _strings(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is String) item,
];

/// 三问卡的外框：白底、20 圆角、上下 20 左右 16（`.job-card` / `.time-card`）。
/// 有 [head] 时标题区单独一块，下边一条通栏细线（`__top` / `__head` 的 `margin: 0 -16px`）。
class _IntakeFrame extends StatelessWidget {
  const _IntakeFrame({
    required this.children,
    this.head,
    this.top = 20,
    this.bottom = 20,
  });
  final List<Widget> children;
  final Widget? head;
  final double top, bottom;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.only(top: top, bottom: bottom),
    decoration: BoxDecoration(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(38)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (head != null)
          Container(
            padding: EdgeInsets.fromLTRB(rpx(30), 0, rpx(30), rpx(22)),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Pa.divider)),
            ),
            child: head,
          ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: rpx(30)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    ),
  );
}

/// 标题区的内容：标题、右侧小字、副标题。
class _Head extends StatelessWidget {
  const _Head({required this.title, this.trailing, this.subtitle});
  final String title;
  final String? trailing, subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: rpx(30),
                fontWeight: FontWeight.w600,
                color: Pa.text,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
            ),
        ],
      ),
      if (subtitle != null)
        Padding(
          padding: EdgeInsets.only(top: rpx(4)),
          child: Text(
            subtitle!,
            style: TextStyle(
              fontSize: rpx(22),
              color: Pa.secondary,
              height: 1.7,
            ),
          ),
        ),
    ],
  );
}

/// `AppButton` medium；「选好了」「确定」在卡上至少 120 宽。
class IntakeButton extends StatelessWidget {
  const IntakeButton({
    super.key,
    required this.text,
    this.onPressed,
    this.minWidth = 120,
    this.block = false,
    this.height,
  });
  final String text;
  final VoidCallback? onPressed;
  final double minWidth;
  final double? height;

  /// 占满一行的大按钮。
  final bool block;
  @override
  Widget build(BuildContext context) => block && height == null
      ? PaButton.large(
          label: text,
          onPressed: onPressed,
          minWidth: double.infinity,
        )
      : PaButton(
          label: text,
          onPressed: onPressed,
          height: height,
          minWidth: block ? double.infinity : minWidth,
        );
}

/// `AppButton` small；secondary 为白底描边。
class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.text,
    this.onPressed,
    this.secondary = false,
  });
  final String text;
  final VoidCallback? onPressed;
  final bool secondary;
  @override
  Widget build(BuildContext context) => PaButton.small(
    label: text,
    onPressed: onPressed,
    kind: secondary ? PaButtonKind.outline : PaButtonKind.primary,
  );
}

/// 卡下方的修改入口（ConversationEditChip.vue）：白底描边小胶囊，铅笔 + 文字。
class _EditChip extends StatelessWidget {
  const _EditChip({required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.only(top: rpx(8)),
        alignment: Alignment.topLeft,
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: EdgeInsets.symmetric(horizontal: rpx(18), vertical: rpx(4)),
          decoration: BoxDecoration(
            color: Pa.card,
            borderRadius: BorderRadius.circular(rpx(14)),
            border: Border.all(color: Pa.divider),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PaIcon(
                Icons.edit_outlined,
                size: rpx(22),
                color: onTap == null ? Pa.disabled : Pa.secondary,
              ),
              SizedBox(width: rpx(8)),
              Text(
                label,
                style: TextStyle(
                  fontSize: rpx(22),
                  height: 1.4,
                  color: onTap == null ? Pa.disabled : Pa.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 卡下挂上修改入口（服务端只在这一项最新的一版卡上给 chip）。
Widget withEditChip(BuildContext context, ComponentProps props, Widget card) {
  final chip = props.value('chip');
  if (chip is! Map || chip['label'] is! String) return card;
  final action = chip['action'];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      card,
      Align(
        alignment: Alignment.centerLeft,
        child: _EditChip(
          label: chip['label'] as String,
          onTap: action is NodeAction && !_busy(context)
              ? () => unawaited(action())
              : null,
        ),
      ),
    ],
  );
}

/// 「✎ 自己说一个 ›」「✎ 修改一下 ›」这类文字入口。
class _WriteLink extends StatelessWidget {
  const _WriteLink({required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: EdgeInsets.only(top: rpx(8)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PaIcon(Icons.edit_outlined, size: rpx(22), color: Pa.primary),
            SizedBox(width: rpx(8)),
            Text(
              label,
              style: TextStyle(
                fontSize: rpx(24),
                fontWeight: FontWeight.w500,
                color: Pa.primary,
              ),
            ),
            SizedBox(width: rpx(8)),
            Text(
              '›',
              style: TextStyle(fontSize: rpx(28), height: 1, color: Pa.primary),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 一条虚线（`border-top: 1px dashed`）。
class _Dashed extends StatelessWidget {
  const _Dashed({this.color = Pa.border});
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 1),
    painter: _DashPainter(color),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 3, 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/* ---------------- 擅长干什么 ---------------- */

class IntakeJobsCard extends StatefulWidget {
  const IntakeJobsCard({super.key, required this.props});
  final ComponentProps props;
  @override
  State<IntakeJobsCard> createState() => _IntakeJobsCardState();
}

class _IntakeJobsCardState extends State<IntakeJobsCard> {
  /// 常见岗位之外的岗位：选中过就一直摆着，取消也不收起（JobPickCard.vue）。
  final Set<String> _shown = {};

  @override
  Widget build(BuildContext context) {
    final props = widget.props;
    final confirmed = props.boolean('confirmed') ?? false;
    final editing = props.boolean('editing') ?? false;
    final binding = props.writable('selected');
    final selected = _strings(binding?.value);
    _shown.addAll(selected);
    final options = _strings(props.list('options'));
    final common = props.number('common')?.toInt() ?? 0;
    final tags = confirmed
        ? selected
        : [
            for (final (i, name) in options.indexed)
              if (i < common || _shown.contains(name)) name,
          ];
    final enabled = !confirmed && !_busy(context);
    void toggle(String name) {
      final next = [...selected];
      if (!next.remove(name)) next.add(name);
      binding?.set(next);
    }

    final submit = selected.isEmpty
        ? null
        : _send(context, props.action('submit'));
    return withEditChip(
      context,
      props,
      _IntakeFrame(
        head: _Head(
          title: confirmed || editing
              ? '擅长干的'
              : props.string('title') ?? '先说说，你擅长干什么',
          trailing: confirmed ? '共 ${selected.length} 项' : null,
          subtitle: confirmed ? null : '可多选',
        ),
        children: [
          SizedBox(height: rpx(26)),
          Wrap(
            spacing: rpx(14),
            runSpacing: 8,
            children: [
              for (final name in tags)
                _JobTag(
                  label: name,
                  picked: selected.contains(name),
                  done: confirmed,
                  onTap: enabled ? () => toggle(name) : null,
                ),
            ],
          ),
          if (!confirmed) ...[
            SizedBox(height: rpx(26)),
            const _Dashed(),
            SizedBox(height: rpx(14)),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: rpx(14),
              children: [
                Padding(
                  padding: EdgeInsets.only(top: rpx(8)),
                  child: Text(
                    '你擅长的不在上面？',
                    style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                  ),
                ),
                _WriteLink(
                  label: '自己说一个',
                  onTap: _send(context, props.action('write')),
                ),
              ],
            ),
            SizedBox(height: rpx(34)),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '已选 ${selected.length} 项',
                    style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
                  ),
                ),
                if (editing) ...[
                  _SmallButton(
                    text: '取消',
                    secondary: true,
                    onPressed: _send(context, props.action('cancel')),
                  ),
                  SizedBox(width: rpx(14)),
                  _SmallButton(
                    text: props.string('confirmText') ?? '选好了',
                    onPressed: submit,
                  ),
                ] else
                  IntakeButton(
                    text: props.string('confirmText') ?? '选好了',
                    onPressed: submit,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _JobTag extends StatelessWidget {
  const _JobTag({
    required this.label,
    required this.picked,
    required this.done,
    this.onTap,
  });
  final String label;
  final bool picked, done;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final color = !picked
        ? Pa.text
        : done
        ? _doneTag
        : Pa.primary;
    final tag = Container(
      padding: EdgeInsets.symmetric(horizontal: rpx(22), vertical: rpx(14)),
      decoration: BoxDecoration(
        color: picked ? _accentSoft : Pa.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: !picked
              ? Pa.border
              : done
              ? _accentSoft
              : Pa.primary,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: rpx(24),
          height: 1.4,
          color: color,
          fontWeight: !picked
              ? FontWeight.w400
              : done
              ? FontWeight.w500
              : FontWeight.w600,
        ),
      ),
    );
    return Semantics(
      checked: picked,
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            tag,
            if (picked && !done)
              Positioned(
                top: -4,
                right: -2,
                child: Container(
                  width: rpx(26),
                  height: rpx(26),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Pa.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '✓',
                    style: TextStyle(
                      fontSize: rpx(18),
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- 常用出发地 ---------------- */

class IntakePlaceCard extends StatelessWidget {
  const IntakePlaceCard({super.key, required this.props});
  final ComponentProps props;
  @override
  Widget build(BuildContext context) {
    final editing = props.boolean('editing') ?? false;
    final confirmed = props.boolean('confirmed') ?? false;
    final landmark = props.string('landmark');
    final binding = props.writable('place');
    final submit = props.action('submit');
    // 有 tap：点这一行直接发动作（确认卡出来后进「复核前修改」）；有 submit：点开地图，选好提交。
    final tap = props.action('tap');
    // 2026-12-09 定：出发地确认过之后这张卡只做展示——不留修改箭头，点它也不再打开选点。
    final selectable =
        (submit != null || tap != null) && !_busy(context) && !confirmed;
    Future<void> pick() async {
      final scope = context.dependOnInheritedWidgetOfExactType<CardScope>();
      if (scope == null) return;
      final current = binding?.value;
      final place = await showMapPickSheet(
        context,
        current is Map
            ? Place.fromJson(Map<String, dynamic>.from(current))
            : null,
        scope.search,
      );
      if (place == null || !context.mounted) return;
      binding?.set(place.toJson());
      await submit!();
    }

    return withEditChip(
      context,
      props,
      _IntakeFrame(
        top: 16,
        bottom: 16,
        head: _Head(title: props.string('title') ?? ''),
        children: [
          Semantics(
            button: selectable,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: !selectable
                  ? null
                  : tap != null
                  ? () => unawaited(tap())
                  : () => unawaited(pick()),
              child: Padding(
                padding: EdgeInsets.fromLTRB(0, rpx(42), 0, rpx(4)),
                child: Row(
                  children: [
                    PaIcon(
                      Icons.location_on_outlined,
                      size: rpx(30),
                      color: Pa.text,
                    ),
                    SizedBox(width: rpx(14)),
                    Expanded(
                      child: Text(
                        landmark ?? '通过地图搜索',
                        style: TextStyle(
                          fontSize: rpx(26),
                          fontWeight: FontWeight.w600,
                          color: Pa.text,
                        ),
                      ),
                    ),
                    if (selectable)
                      Text(
                        '›',
                        style: TextStyle(
                          fontSize: rpx(38),
                          color: Pa.secondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // 帮他选好了出发地（老用户首次开启）：按钮回答标题「是的」；要换就点上面那一行打开地图。
          if (props.string('confirmText') case final label?
              when !editing && !confirmed)
            Padding(
              padding: EdgeInsets.only(top: rpx(30)),
              child: Align(
                alignment: Alignment.centerRight,
                child: IntakeButton(
                  text: label,
                  minWidth: 0,
                  onPressed: _send(context, props.action('submit')),
                ),
              ),
            ),
          if (editing)
            Padding(
              padding: EdgeInsets.only(top: rpx(22)),
              child: Align(
                alignment: Alignment.centerRight,
                child: _SmallButton(
                  text: '取消',
                  secondary: true,
                  onPressed: _send(context, props.action('cancel')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/* ---------------- 可接活时间 ---------------- */

class _Groups extends StatefulWidget {
  const _Groups({required this.groups, this.daysStyle, this.limit});
  final List<Object?> groups;
  final TextStyle? daysStyle;

  /// 先显示几行，多的点箭头展开。
  final int? limit;

  @override
  State<_Groups> createState() => _GroupsState();
}

class _GroupsState extends State<_Groups> {
  var _all = false;

  @override
  void didUpdateWidget(_Groups old) {
    super.didUpdateWidget(old);
    if ('${old.groups}' != '${widget.groups}') _all = false;
  }

  @override
  Widget build(BuildContext context) {
    final _Groups(:groups, :limit) = widget;
    if (_all || limit == null || groups.length <= limit) return _rows(groups);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _rows(groups.take(limit).toList()),
        Semantics(
          container: true,
          button: true,
          label: '显示全部时段',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _all = true),
            child: SizedBox(
              height: rpx(82),
              child: PaIcon(
                Icons.keyboard_arrow_down,
                size: rpx(34),
                color: Pa.muted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  TextStyle? get daysStyle => widget.daysStyle;

  Widget _rows(List<Object?> groups) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, group) in groups.indexed)
        if (group is Map)
          Container(
            padding: EdgeInsets.symmetric(vertical: rpx(16)),
            decoration: BoxDecoration(
              border: i == groups.length - 1 && daysStyle != null
                  ? null
                  : const Border(bottom: BorderSide(color: Pa.divider)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${group['days']}',
                    style:
                        daysStyle ??
                        TextStyle(fontSize: rpx(26), color: Pa.text),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final time in _strings(group['times']))
                      Padding(
                        padding: EdgeInsets.only(bottom: rpx(4)),
                        child: Text(
                          time,
                          style: TextStyle(
                            fontSize: daysStyle?.fontSize ?? 14,
                            color: Pa.secondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
    ],
  );
}

class IntakeTimeCard extends StatelessWidget {
  const IntakeTimeCard({super.key, required this.props});
  final ComponentProps props;
  @override
  Widget build(BuildContext context) {
    final confirmed = props.boolean('confirmed') ?? false;
    final custom = props.boolean('custom') ?? false;
    final editing = props.boolean('editing') ?? false;
    final binding = props.writable('availability');
    final availability = Availability.fromJson(binding?.value);
    final groups = props.list('groups');
    final summary = props.string('summary') ?? '';
    final edit = props.action('draft');
    final submit = availability.isEmpty
        ? null
        : _send(context, props.action('submit'));
    Future<void> change() async {
      final next = await showWeeklyTimeSheet(
        context,
        availability,
        dateKey(DateTime.now()),
      );
      if (next == null || !context.mounted) return;
      binding?.set(next.toJson());
      await edit!();
    }

    return withEditChip(
      context,
      props,
      _IntakeFrame(
        head: _Head(title: props.string('title') ?? ''),
        children: [
          SizedBox(height: rpx(22)),
          if (summary.isNotEmpty)
            Text(
              summary,
              style: TextStyle(
                fontSize: rpx(24),
                height: 1.6,
                color: Pa.secondary,
              ),
            )
          else
            Text(
              '还没挑到合适的时段，你自己定一个',
              style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
            ),
          if (groups.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: rpx(12)),
              child: _Groups(groups: groups, limit: 3),
            ),
          if (!confirmed) ...[
            SizedBox(height: rpx(22)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 说出来的时段那张没有「上面时间都不太行？」（TimePickCard.vue 的 custom）。
                Expanded(
                  child: custom
                      ? const SizedBox.shrink()
                      : OneLine(
                          children: [
                            Text(
                              '上面时间都不太行？',
                              style: TextStyle(
                                fontSize: rpx(22),
                                color: Pa.secondary,
                              ),
                            ),
                            _WriteLink(
                              label: '修改一下',
                              onTap: edit == null || _busy(context)
                                  ? null
                                  : () => unawaited(change()),
                            ),
                          ],
                        ),
                ),
                SizedBox(width: rpx(22)),
                if (editing) ...[
                  _SmallButton(
                    text: '取消',
                    secondary: true,
                    onPressed: _send(context, props.action('cancel')),
                  ),
                  SizedBox(width: rpx(14)),
                  _SmallButton(
                    text: props.string('confirmText') ?? '确定',
                    onPressed: submit,
                  ),
                ] else
                  IntakeButton(
                    text: props.string('confirmText') ?? '确定',
                    onPressed: submit,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/* ---------------- 条件确认 ---------------- */

class IntakeReviewCard extends StatelessWidget {
  const IntakeReviewCard({super.key, required this.props});
  final ComponentProps props;

  static const _labels = {'jobs': '擅长干的活', 'place': '常用出发地', 'time': '可接活时间'};
  static const _confirmedTitle = '已确认的找活条件';

  /// 三项旁的修改图标（FindWorkConfirmCard.vue 的 find-confirm__edit）：打开对应抽屉，
  /// 选好的值写进 /editValue，再发 apply（conditionEdit）。按条件标签找到挂在哪一行。
  Map<String, Widget> _pencils(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CardScope>();
    final editor = props.value('editor');
    final binding = props.writable('editValue');
    final out = <String, Widget>{};
    for (final item in props.list('edits')) {
      if (item case {
        'field': final String field,
        'label': final String hint,
        'apply': final NodeAction apply,
      }) {
        if (editor is! Map || binding == null) continue;
        Future<void> open() async {
          final Object? value = await (switch (field) {
            'jobs' => showJobPickSheet(
              context,
              _strings(editor['jobs']),
              _strings(props.list('skills')),
              (editor['max'] as num?)?.toInt() ?? 30,
              _strings(editor['suggestedJobs']),
            ),
            'time' => showWeeklyTimeSheet(
              context,
              Availability.fromJson(props.value('availability')),
              '${editor['today'] ?? dateKey(DateTime.now())}',
            ).then((v) => v?.toJson()),
            'place' when scope != null => showMapPickSheet(
              context,
              editor['place'] is Map
                  ? Place.fromJson(
                      Map<String, dynamic>.from(editor['place'] as Map),
                    )
                  : null,
              scope.search,
            ).then((v) => v?.id),
            _ => Future<Object?>.value(),
          });
          if (value == null || !context.mounted) return;
          binding.set(value);
          await apply();
        }

        final enabled = !_busy(context);
        out[_labels[field] ?? field] = Semantics(
          button: true,
          label: hint,
          enabled: enabled,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? () => unawaited(open()) : null,
            child: SizedBox(
              width: rpx(60),
              height: rpx(42),
              child: PaIcon(
                Icons.edit_outlined,
                size: rpx(26),
                color: enabled ? Pa.primary : Pa.muted,
              ),
            ),
          ),
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final skills = _strings(props.list('skills'));
    final analysis = props.value('analysis');
    final state = props.string('state') ?? 'open';
    final pencils = _pencils(context);
    final label = TextStyle(fontSize: rpx(24), color: Pa.secondary);
    final value = TextStyle(
      fontSize: rpx(26),
      fontWeight: FontWeight.w600,
      color: Pa.text,
    );
    Widget row(String l, String v) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 22),
      child: Row(
        children: [
          Text(l, style: label),
          ?pencils[l],
          Expanded(
            child: Text(v, style: value, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
    return _IntakeFrame(
      top: 18,
      bottom: 16,
      children: [
        Container(
          padding: EdgeInsets.only(bottom: rpx(22)),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Pa.divider)),
          ),
          child: Text(
            state == 'handed' ? _confirmedTitle : (props.string('title') ?? ''),
            style: TextStyle(
              fontSize: rpx(32),
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: Pa.text,
            ),
          ),
        ),
        SizedBox(height: rpx(22)),
        for (final item in props.list('items'))
          if (item is Map) ...[
            row('${item['label']}', '${item['value']}'),
            if (item['label'] == '擅长干的活' && skills.length > 2)
              Padding(
                padding: EdgeInsets.only(top: rpx(12)),
                child: Text(
                  skills.join('、'),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: rpx(24),
                    height: 1.6,
                    color: Pa.secondary,
                  ),
                ),
              ),
            SizedBox(height: rpx(18)),
          ],
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            children: [
              Text('可接活时间', style: label),
              ?pencils['可接活时间'],
              Expanded(
                child: Text(
                  props.string('hours') ?? '',
                  style: value,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
        _Groups(
          groups: props.list('groups'),
          daysStyle: TextStyle(
            fontSize: rpx(28),
            fontWeight: FontWeight.w600,
            color: Pa.text,
          ),
        ),
        if (analysis is Map)
          _Analysis(
            lines: _strings(analysis['lines']),
            highlights: _strings(analysis['highlights']),
          )
        else if (state != 'handed')
          Padding(
            padding: EdgeInsets.fromLTRB(0, rpx(26), 0, rpx(22)),
            child: _Dashed(color: Pa.divider),
          ),
        if (state == 'open')
          Padding(
            padding: EdgeInsets.only(top: analysis is Map ? rpx(26) : 0),
            child: IntakeButton(
              text: props.string('confirmLabel') ?? '好的',
              block: true,
              onPressed: _send(context, props.action('confirm')),
            ),
          ),
      ],
    );
  }
}

class _Analysis extends StatelessWidget {
  const _Analysis({required this.lines, required this.highlights});
  final List<String> lines, highlights;

  List<TextSpan> _segments(String line, String? hl) {
    const plain = TextStyle(color: Pa.text);
    final at = hl == null || hl.isEmpty ? -1 : line.indexOf(hl);
    if (at < 0) return [TextSpan(text: line, style: plain)];
    return [
      if (at > 0) TextSpan(text: line.substring(0, at), style: plain),
      TextSpan(
        text: hl,
        style: const TextStyle(color: Pa.primary, fontWeight: FontWeight.w600),
      ),
      if (at + hl!.length < line.length)
        TextSpan(text: line.substring(at + hl.length), style: plain),
    ];
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(top: rpx(26)),
    padding: EdgeInsets.fromLTRB(rpx(26), rpx(22), rpx(26), rpx(22)),
    decoration: BoxDecoration(
      color: _accentSoft,
      borderRadius: BorderRadius.circular(rpx(22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : rpx(12)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: EdgeInsets.only(top: rpx(14), right: rpx(14)),
                  width: rpx(10),
                  height: rpx(10),
                  decoration: const BoxDecoration(
                    color: Pa.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: TextStyle(fontSize: rpx(26), height: 1.6),
                      children: _segments(
                        line,
                        i < highlights.length ? highlights[i] : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/* ---------------- 快捷回复 ---------------- */

/// 追问时的快捷回复（JourneyFinal.vue 的 time-quick）：描边小胶囊，点了替用户说这一句。
class IntakeOptionsCard extends StatelessWidget {
  const IntakeOptionsCard({super.key, required this.props});
  final ComponentProps props;
  @override
  Widget build(BuildContext context) {
    // plain：白底深色字、灰边的大按钮（RePickConversation.vue 的 repick-option）；默认是追问的紫色小标签。
    final plain = props.string('tone') == 'plain';
    return Padding(
      padding: EdgeInsets.only(top: rpx(4)),
      child: Wrap(
        spacing: rpx(14),
        runSpacing: 8,
        children: [
          for (final option in props.list('options'))
            if (option case {
              'label': final String label,
              'action': final NodeAction action,
            })
              Semantics(
                button: true,
                child: GestureDetector(
                  onTap: _busy(context) ? null : () => unawaited(action()),
                  child: Container(
                    padding: plain
                        ? EdgeInsets.symmetric(
                            horizontal: rpx(26),
                            vertical: rpx(18),
                          )
                        : EdgeInsets.symmetric(
                            horizontal: rpx(22),
                            vertical: rpx(10),
                          ),
                    decoration: BoxDecoration(
                      color: Pa.card,
                      borderRadius: BorderRadius.circular(plain ? 24 : 999),
                      border: Border.all(
                        color: plain ? Pa.divider : Pa.primary,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: plain ? 14 : 13,
                        color: plain ? Pa.text : Pa.primary,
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
