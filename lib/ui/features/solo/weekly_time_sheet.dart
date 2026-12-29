import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/availability.dart';
import '../../core/rpx.dart';
import '../conversation/views/cards/card_style.dart';

/// 「选择可接活时间」抽屉（WeeklyTimeSheet.vue）：每周重复和指定日期二选一，交最后停留的那一套。
Future<Availability?> showWeeklyTimeSheet(
  BuildContext context,
  Availability current,
  String today, {
  String title = '选择可接活时间',
  bool weeklyOnly = false,
  double minHours = 0,
}) => showModalBottomSheet<Availability>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: Colors.black54,
  backgroundColor: Pa.card,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(32))),
  ),
  builder: (_) => SafeArea(
    top: false,
    child: WeeklyTimeSheet(
      initial: current,
      today: today,
      title: title,
      weeklyOnly: weeklyOnly,
      minHours: minHours,
    ),
  ),
);

class WeeklyTimeSheet extends StatefulWidget {
  const WeeklyTimeSheet({
    super.key,
    required this.initial,
    required this.today,
    this.title = '选择可接活时间',
    this.weeklyOnly = false,
    this.minHours = 0,
    this.embedded = false,
    this.onChanged,
    this.gridHeight,
  });
  final Availability initial;
  final String today;
  final String title;

  /// Only the recurring weekday grid (used by the P0 onboarding + adjust
  /// sheet; the Store's weeklySlots has no dated rows).
  final bool weeklyOnly;

  /// Confirm is blocked below this many selected hours (0 = no minimum).
  final double minHours;

  /// Embedded inside the onboarding card instead of a bottom sheet: no sheet
  /// header / date tabs and the caller owns the next/confirm action.
  final bool embedded;
  final ValueChanged<Availability>? onChanged;
  final double? gridHeight;

  @override
  State<WeeklyTimeSheet> createState() => _WeeklyTimeSheetState();
}

class _WeeklyTimeSheetState extends State<WeeklyTimeSheet> {
  static const rowHeight = 22.0,
      axisWidth = 44.0,
      dateWidth = 46.0,
      gridTop = 14.0;

  /// 每个时段至少 2 小时（4 个半小时格）。
  static const _minHalves = 4;

  late final _halves = <Object, Set<int>>{
    for (final MapEntry(:key, :value) in widget.initial.halves.entries)
      if (value.isNotEmpty) key: {...value},
  };
  late bool _weekly;
  late final _dates = windowDates(widget.today);
  late final _vertical = ScrollController(
    initialScrollOffset: _offsetOf(_firstHour()),
  );
  final _gridScroll = ScrollController(), _headScroll = ScrollController();
  (int, int)? _anchor;
  bool _adding = false;

  /// 开始拖选时底部有没有「不足 2 小时」那行字：拖动中保持原来的高度，格子不会在手指下移位。
  bool _hinted = false;
  Map<Object, Set<int>> _before = {};

  List<Object> get _columns => _weekly ? const [0, 1, 2, 3, 4, 5, 6] : _dates;
  bool _inTab(Object scope) => (scope is int) == _weekly;

  /// 这一页选了的时段（另一页的不算）。
  Availability get _current => Availability({
    for (final MapEntry(:key, :value) in _halves.entries)
      if (_inTab(key) && value.isNotEmpty) key: value,
  });

  /// 不足 2 小时的连续时段。30 天以外的旧日期在这里改不了，不查。
  List<(Object, int, int)> get _short => [
    for (final scope in _columns)
      for (final (start, end) in halfRuns(_halves[scope] ?? const {}))
        if (end - start < _minHalves) (scope, start, end),
  ];

  int _firstHour() {
    final all = [for (final halves in _halves.values) ...halves];
    return all.isEmpty ? 9 : all.reduce(math.min) ~/ 2;
  }

  /// Puts [hour]'s line at the top with its label still readable.
  double _offsetOf(int hour) =>
      math.max(0, gridTop + hour * 2 * rowHeight - rowHeight / 2);

  @override
  void initState() {
    super.initState();
    _weekly =
        widget.weeklyOnly || !_halves.keys.any((scope) => scope is String);
    // 浏览器的长按菜单会打断长按拖选：抽屉开着时关掉，关抽屉再恢复。
    if (kIsWeb) BrowserContextMenu.disableContextMenu();
    _gridScroll.addListener(() {
      if (_headScroll.hasClients) _headScroll.jumpTo(_gridScroll.offset);
    });
  }

  void _emit() => widget.onChanged?.call(_current);

  /// 两套只能留一套：切过去就把另一套的选择清掉。
  void _setTab(bool weekly) {
    if (widget.weeklyOnly || weekly == _weekly) return;
    setState(() {
      _weekly = weekly;
      _halves.removeWhere((scope, _) => !_inTab(scope));
    });
    if (_vertical.hasClients) _vertical.jumpTo(_offsetOf(9));
    if (_gridScroll.hasClients) _gridScroll.jumpTo(0);
    _emit();
  }

  (int, int)? _cellAt(Offset local, double width) {
    final column = (local.dx / width).floor();
    final half = ((local.dy - gridTop) / rowHeight).floor();
    return column < 0 || column >= _columns.length || half < 0 || half >= 48
        ? null
        : (column, half);
  }

  void _toggle(int column, int half) {
    setState(() {
      final halves = _halves[_columns[column]] ??= {};
      if (!halves.remove(half)) halves.add(half);
    });
    _emit();
  }

  void _dragStart(Offset local, double width) {
    final cell = _cellAt(local, width);
    if (cell == null) return;
    _hinted = _short.isNotEmpty;
    _anchor = cell;
    _adding = !(_halves[_columns[cell.$1]]?.contains(cell.$2) ?? false);
    _before = {
      for (final MapEntry(:key, :value) in _halves.entries) key: {...value},
    };
    _dragTo(local, width);
  }

  void _dragTo(Offset local, double width) {
    final anchor = _anchor, cell = _cellAt(local, width);
    if (anchor == null || cell == null) return;
    setState(() {
      _halves
        ..clear()
        ..addAll(_before);
      for (
        var c = math.min(anchor.$1, cell.$1);
        c <= math.max(anchor.$1, cell.$1);
        c++
      ) {
        final scope = _columns[c];
        final draft = {...?_before[scope]};
        for (
          var h = math.min(anchor.$2, cell.$2);
          h <= math.max(anchor.$2, cell.$2);
          h++
        ) {
          if (_adding) {
            draft.add(h);
          } else {
            draft.remove(h);
          }
        }
        _halves[scope] = draft;
      }
    });
    _emit();
  }

  void _dragEnd() {
    if (_anchor != null) setState(() => _anchor = null);
  }

  String _columnLabel(Object scope) => scope is int
      ? '周${dayNames[scope]}'
      : '${monthDay(scope as String)} 周${dayNames[weekdayOfDate(scope)]}';

  @override
  Widget build(BuildContext context) {
    final current = _current, short = _short;
    // 拖选中不提示不足 2 小时，松手后再提示。
    final dragging = _anchor != null;
    final belowMin =
        widget.minHours > 0 && current.hours + 1e-9 < widget.minHours;
    final shortHint = dragging ? _hinted : short.isNotEmpty;
    final small = TextStyle(fontSize: rpx(22), color: Pa.secondary);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embedded)
          Padding(
            padding: EdgeInsets.fromLTRB(rpx(40), 9, rpx(40), rpx(24)),
            child: DelegationSheetHeader(title: widget.title),
          ),
        if (!widget.weeklyOnly) _Tabs(weekly: _weekly, onChanged: _setTab),
        Padding(
          padding: EdgeInsets.fromLTRB(
            rpx(widget.embedded ? 8 : 38),
            rpx(widget.embedded ? 4 : 30),
            rpx(widget.embedded ? 8 : 38),
            rpx(widget.embedded ? 8 : 12),
          ),
          child: Text(
            '每个时段至少选 2 小时，支持点选和长按拖选。',
            style: TextStyle(
              fontSize: rpx(widget.embedded ? 21 : 24),
              color: Pa.secondary,
            ),
          ),
        ),
        if (widget.embedded)
          Expanded(
            child: SizedBox(
              height: widget.gridHeight,
              child: _gridArea(dragging, short),
            ),
          )
        else
          Flexible(
            child: SizedBox(
              height:
                  widget.gridHeight ?? MediaQuery.sizeOf(context).height * .56,
              child: _gridArea(dragging, short),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(rpx(40), rpx(24), rpx(40), rpx(24)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: (shortHint || belowMin)
                    ? Opacity(
                        opacity: dragging ? 0 : 1,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: rpx(12)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (shortHint)
                                Text(
                                  '有时段不足 2 小时，可点虚线格补足',
                                  style: TextStyle(
                                    fontSize: rpx(22),
                                    height: 1.45,
                                    color: _GridPainter.accent,
                                  ),
                                ),
                              if (belowMin)
                                Text(
                                  '当前已安排 ${formatHours(widget.minHours)} 小时，可接时段不能少于这个数',
                                  style: TextStyle(
                                    fontSize: rpx(22),
                                    height: 1.45,
                                    color: _GridPainter.accent,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Row(
                spacing: rpx(14),
                children: [
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        '${_weekly ? '已选' : '已选未来 30 天'} ${formatHours(current.hours)} 小时',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: small,
                      ),
                    ),
                  ),
                  PaButton.small(
                    label: '清空',
                    kind: PaButtonKind.outline,
                    onPressed: current.isEmpty
                        ? null
                        : () {
                            setState(
                              () => _halves.removeWhere((s, _) => _inTab(s)),
                            );
                            _emit();
                          },
                  ),
                  // 一个时段都没选、有不足 2 小时的、或低于已安排小时，先不能交。
                  if (!widget.embedded)
                    PaButton.small(
                      label: '确定',
                      onPressed: current.isEmpty || short.isNotEmpty || belowMin
                          ? null
                          : () => Navigator.pop(context, current),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _gridArea(bool dragging, List<(Object, int, int)> short) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final width = _weekly
              ? (constraints.maxWidth - axisWidth) / 7
              : dateWidth;
          return Column(
            children: [
              _head(width),
              Expanded(
                child: SingleChildScrollView(
                  controller: _vertical,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _axis(),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _gridScroll,
                          scrollDirection: Axis.horizontal,
                          physics: _weekly
                              ? const NeverScrollableScrollPhysics()
                              : null,
                          child: _grid(width, dragging ? const [] : short),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _head(double width) => Container(
    height: rpx(74),
    padding: EdgeInsets.only(bottom: rpx(8)),
    decoration: const BoxDecoration(
      color: Pa.card,
      boxShadow: [
        BoxShadow(
          color: Color(0x0f1f1f1f),
          offset: Offset(0, 2),
          blurRadius: 6,
        ),
      ],
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const SizedBox(width: axisWidth),
        Expanded(
          child: SingleChildScrollView(
            controller: _headScroll,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final scope in _columns)
                  SizedBox(
                    width: width,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (scope is String)
                            TextSpan(text: '${monthDay(scope)}\n'),
                          TextSpan(
                            text:
                                '周${dayNames[scope is int ? scope : weekdayOfDate(scope as String)]}',
                            style: scope is int
                                ? null
                                : TextStyle(
                                    fontSize: rpx(20),
                                    fontWeight: FontWeight.w400,
                                    color: Pa.secondary,
                                  ),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: rpx(22),
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: Pa.text,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _axis() => ExcludeSemantics(
    child: Column(
      children: [
        const SizedBox(height: gridTop),
        for (var h = 0; h < 48; h++)
          SizedBox(
            width: axisWidth,
            height: rowHeight,
            child: h.isOdd
                ? null
                : Transform.translate(
                    offset: const Offset(0, -rowHeight / 2),
                    child: Padding(
                      padding: EdgeInsets.only(right: rpx(16)),
                      child: Text(
                        hourText(h / 2),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: rpx(20),
                          height: rowHeight / 11,
                          color: Pa.secondary,
                        ),
                      ),
                    ),
                  ),
          ),
      ],
    ),
  );

  /// 点一格切换；手指长按 0.32 秒后拖选；鼠标按住直接拖选。
  Widget _grid(double width, List<(Object, int, int)> short) => Listener(
    onPointerCancel: (_) => _dragEnd(),
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (tap) => tap.onTapUp = (details) {
                if (_cellAt(details.localPosition, width) case (
                  final column,
                  final half,
                )) {
                  _toggle(column, half);
                }
              },
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: const Duration(milliseconds: 320),
              ),
              (press) => press
                ..onLongPressStart = ((d) => _dragStart(d.localPosition, width))
                ..onLongPressMoveUpdate = ((d) =>
                    _dragTo(d.localPosition, width))
                ..onLongPressEnd = ((_) => _dragEnd()),
            ),
        PanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
              () => PanGestureRecognizer(
                supportedDevices: {PointerDeviceKind.mouse},
              ),
              (pan) => pan
                ..dragStartBehavior = DragStartBehavior.down
                ..onStart = ((d) => _dragStart(d.localPosition, width))
                ..onUpdate = ((d) => _dragTo(d.localPosition, width))
                ..onEnd = ((_) => _dragEnd()),
            ),
      },
      child: CustomPaint(
        size: Size(width * _columns.length, gridTop + rowHeight * 48),
        painter: _GridPainter(
          cellWidth: width,
          selected: [
            for (final scope in _columns) {...?_halves[scope]},
          ],
          short: {
            for (final (scope, start, end) in short)
              for (var h = start; h < end; h++) (_columns.indexOf(scope), h),
          },
          extensions: {
            for (final (scope, start, end) in short)
              for (final h in [start - 1, end])
                if (h >= 0 && h < 48) (_columns.indexOf(scope), h),
          },
          labels: [for (final scope in _columns) _columnLabel(scope)],
          onToggle: _toggle,
        ),
      ),
    ),
  );

  @override
  void dispose() {
    if (kIsWeb) BrowserContextMenu.enableContextMenu();
    _vertical.dispose();
    _gridScroll.dispose();
    _headScroll.dispose();
    super.dispose();
  }
}

/// 「每周重复 / 指定日期」：白色滑块在两个字之间滑动。
class _Tabs extends StatelessWidget {
  const _Tabs({required this.weekly, required this.onChanged});
  final bool weekly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.symmetric(horizontal: rpx(38)),
    padding: EdgeInsets.all(rpx(6)),
    decoration: BoxDecoration(
      color: Pa.primary2,
      borderRadius: BorderRadius.circular(999),
    ),
    child: SizedBox(
      height: rpx(82),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: weekly ? Alignment.centerLeft : Alignment.centerRight,
            duration: const Duration(milliseconds: 220),
            curve: const Cubic(.2, .75, .25, 1),
            child: FractionallySizedBox(
              widthFactor: .496,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Pa.card,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x291f1f1f),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (label, value) in const [
                ('每周重复', true),
                ('指定日期', false),
              ])
                Expanded(
                  child: Semantics(
                    selected: weekly == value,
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(value),
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: rpx(26),
                            height: 1.2,
                            color: weekly == value ? Pa.primary : Pa.secondary,
                            fontWeight: weekly == value
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// 半小时格子。指定日期有 30 × 48 格，整张画比一格一个组件轻得多；每格仍可被读屏选中。
class _GridPainter extends CustomPainter {
  const _GridPainter({
    required this.cellWidth,
    required this.selected,
    required this.short,
    required this.extensions,
    required this.labels,
    required this.onToggle,
  });
  static const accent = Color(0xff6848b3);
  static const _rowHeight = _WeeklyTimeSheetState.rowHeight,
      _top = _WeeklyTimeSheetState.gridTop;

  final double cellWidth;
  final List<Set<int>> selected;

  /// 不足 2 小时的格，和点了能补足它们的相邻格：(列, 半小时)。
  final Set<(int, int)> short, extensions;
  final List<String> labels;
  final void Function(int column, int half) onToggle;

  Rect _cell(int column, int half) => Rect.fromLTWH(
    column * cellWidth,
    _top + half * _rowHeight,
    cellWidth,
    _rowHeight,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    const hourLine = Color(0xffded7e8), halfLine = Color(0xfff0ecf5);
    for (final (c, halves) in selected.indexed) {
      for (var h = 0; h < 48; h++) {
        final rect = _cell(c, h), on = halves.contains(h);
        final isShort = short.contains((c, h));
        canvas.drawRect(
          rect,
          fill
            ..color = isShort
                ? const Color(0xfff1ebf9)
                : on
                ? const Color(0xffcfc0e9)
                : const Color(0xfffbf9fd),
        );
        if (!(on && halves.contains(h - 1))) {
          canvas.drawRect(
            Rect.fromLTWH(rect.left, rect.top, rect.width, 1),
            fill..color = h.isEven ? hourLine : halfLine,
          );
        }
        canvas.drawRect(
          Rect.fromLTWH(rect.right - 1, rect.top, 1, rect.height),
          fill..color = hourLine,
        );
        if (isShort) {
          canvas.drawRect(
            Rect.fromLTWH(rect.left, rect.top, 2, rect.height),
            fill..color = accent,
          );
        }
      }
    }
    for (final (c, h) in extensions) {
      _dashed(canvas, _cell(c, h).deflate(2.5), fill..color = accent);
    }
  }

  void _dashed(Canvas canvas, Rect r, Paint paint) {
    for (var x = r.left; x < r.right; x += 5) {
      final w = math.min(3.0, r.right - x);
      canvas
        ..drawRect(Rect.fromLTWH(x, r.top, w, 1), paint)
        ..drawRect(Rect.fromLTWH(x, r.bottom - 1, w, 1), paint);
    }
    for (var y = r.top; y < r.bottom; y += 5) {
      final h = math.min(3.0, r.bottom - y);
      canvas
        ..drawRect(Rect.fromLTWH(r.left, y, 1, h), paint)
        ..drawRect(Rect.fromLTWH(r.right - 1, y, 1, h), paint);
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final (c, label) in labels.indexed)
          for (var h = 0; h < 48; h++)
            CustomPainterSemantics(
              rect: _cell(c, h),
              properties: SemanticsProperties(
                label: '$label ${hourText(h / 2)}–${hourText(h / 2 + .5)}',
                checked: selected[c].contains(h),
                textDirection: TextDirection.ltr,
                onTap: () => onToggle(c, h),
              ),
            ),
      ];

  @override
  bool shouldRepaint(_GridPainter old) => true;
}
