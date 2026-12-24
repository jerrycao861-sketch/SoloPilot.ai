/// 首单组合卡：找活成功后这一批任务 + 首单确认入口。
///
/// 数据与文案全部来自 Agent 服务 的 FirstTaskBundle 组件（契约 pa/delegation/v1）；
/// 卡内只剩三件事：点任务看详情、点《履约规则》看规则、点倒计时按钮确认接单。
/// 倒计时以服务端 expiresAt 为准；超时后按钮置灰，服务端也会拒绝接单。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';
import 'promise_rules_sheet.dart';

/// 一条候选任务。锁定行只展示锁标记，不可点。
class FirstTaskItem {
  const FirstTaskItem({
    required this.id,
    required this.title,
    required this.store,
    required this.time,
    required this.pay,
    required this.status,
    required this.locked,
    this.date,
    this.start,
    this.end,
    this.orderId,
  });

  final String id, title, store, time, pay, status;
  final bool locked;
  final String? date, start, end, orderId;
}

class FirstTaskBundle extends StatefulWidget {
  const FirstTaskBundle({
    super.key,
    required this.title,
    required this.tasks,
    required this.lockedCount,
    required this.lockedTitle,
    required this.promiseTitle,
    required this.promiseLines,
    required this.rulesLabel,
    required this.state,
    this.expiresAt,
    this.countdownSeconds = 0,
    this.confirmedLabel,
    this.expiredLabel,
    this.confirmLabel,
    this.onConfirm,
    this.onOpenTask,
    this.now,
  });

  final String title;
  final List<FirstTaskItem> tasks;
  final int lockedCount;
  final String lockedTitle;
  final String promiseTitle;
  final List<String> promiseLines;
  final String rulesLabel;

  /// open / confirmed / expired / history。
  final String state;
  final String? expiresAt;
  final int countdownSeconds;
  final String? confirmedLabel, expiredLabel, confirmLabel;
  final VoidCallback? onConfirm;
  final ValueChanged<FirstTaskItem>? onOpenTask;

  /// 测试注入的时钟；空则用真实时间。
  final DateTime Function()? now;

  @override
  State<FirstTaskBundle> createState() => _FirstTaskBundleState();
}

class _FirstTaskBundleState extends State<FirstTaskBundle> {
  Timer? _ticker;
  late DateTime _now;

  DateTime get _clock => widget.now?.call() ?? DateTime.now();

  DateTime? get _deadline {
    final raw = widget.expiresAt;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  @override
  void initState() {
    super.initState();
    _now = _clock;
    _startTicker();
  }

  @override
  void didUpdateWidget(FirstTaskBundle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiresAt != widget.expiresAt ||
        oldWidget.state != widget.state ||
        oldWidget.countdownSeconds != widget.countdownSeconds) {
      _ticker?.cancel();
      _now = _clock;
      _startTicker();
    }
  }

  void _startTicker() {
    if (widget.state != 'open') return;
    if (_remainingSeconds <= 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _now = _clock);
      if (_remainingSeconds <= 0) timer.cancel();
    });
  }

  /// 服务端 expiresAt 优先；缺失时用签发时的剩余秒数兜底。
  int get _remainingSeconds {
    final deadline = _deadline;
    if (deadline != null) {
      return deadline.difference(_now).inSeconds.clamp(0, 1 << 31);
    }
    final elapsed = _now.difference(_startedAt).inSeconds;
    return (widget.countdownSeconds - elapsed).clamp(0, 1 << 31);
  }

  DateTime get _startedAt => _start;

  /// initState 的时刻：没有 expiresAt 时用它 + countdownSeconds 推算。
  late final DateTime _start = _now;

  bool get _expired =>
      widget.state == 'expired' ||
      (widget.state == 'open' && _remainingSeconds <= 0);

  bool get _confirmed => widget.state == 'confirmed';

  String get _countdownText {
    final seconds = _remainingSeconds;
    final text =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return '$text 后上面的活将自动取消，请及时确认';
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.tasks.where((task) => task.locked).toList();
    final openTasks = widget.tasks.where((task) => !task.locked).toList();
    final lockedCount = locked.isNotEmpty ? locked.length : widget.lockedCount;
    return Container(
      padding: EdgeInsets.fromLTRB(rpx(30), rpx(34), rpx(30), rpx(26)),
      decoration: BoxDecoration(
        color: Pa.card,
        borderRadius: BorderRadius.circular(rpx(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: TextStyle(
              fontSize: rpx(35),
              fontWeight: FontWeight.w700,
              color: Pa.text,
            ),
          ),
          SizedBox(height: rpx(22)),
          for (final task in openTasks) ...[
            _TaskRow(
              task: task,
              onTap: task.locked || widget.onOpenTask == null
                  ? null
                  : () => widget.onOpenTask!(task),
            ),
            SizedBox(height: rpx(19)),
          ],
          if (lockedCount > 0 && widget.lockedTitle.isNotEmpty) ...[
            SizedBox(height: rpx(4)),
            Text(
              widget.lockedTitle,
              style: TextStyle(
                fontSize: rpx(24),
                color: Pa.secondary,
                height: 1.6,
              ),
            ),
            SizedBox(height: rpx(19)),
            Wrap(
              spacing: rpx(19),
              runSpacing: rpx(19),
              children: [
                for (var index = 0; index < lockedCount; index++)
                  const _LockTile(),
              ],
            ),
          ],
          if (_confirmed) _ConfirmedLine(label: widget.confirmedLabel),
          if (!_confirmed) ...[
            SizedBox(height: rpx(26)),
            const DashedLine(),
            SizedBox(height: rpx(26)),
            if (_expired) ...[
              Text(
                widget.expiredLabel ?? '已超过确认时间，这批活已自动取消',
                style: TextStyle(
                  fontSize: rpx(24),
                  fontWeight: FontWeight.w600,
                  color: Color(0xffe0413a),
                  height: 1.6,
                ),
              ),
              SizedBox(height: rpx(19)),
              PaButton(
                key: const ValueKey('first-bundle-confirm'),
                label: widget.confirmLabel ?? '确认',
                height: rpx(86),
                onPressed: null,
              ),
            ] else ...[
              Text(
                widget.promiseTitle,
                style: TextStyle(
                  fontSize: rpx(26),
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
              SizedBox(height: rpx(15)),
              for (final line in widget.promiseLines) ...[
                _PromiseLine(
                  text: line,
                  rulesLabel: line == widget.promiseLines.last
                      ? widget.rulesLabel
                      : null,
                  onRules: () => showPromiseRulesSheet(context),
                ),
                SizedBox(height: rpx(11)),
              ],
              SizedBox(height: rpx(15)),
              PaButton(
                key: const ValueKey('first-bundle-confirm'),
                label: widget.confirmLabel ?? '确认',
                height: rpx(86),
                onPressed: _remainingSeconds > 0 && widget.onConfirm != null
                    ? widget.onConfirm
                    : null,
              ),
              if (_remainingSeconds > 0)
                Padding(
                  padding: EdgeInsets.only(top: rpx(15)),
                  child: Text(
                    _countdownText,
                    key: const ValueKey('first-bundle-countdown'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: rpx(22),
                      fontWeight: FontWeight.w500,
                      color: Color(0xffe0413a),
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, this.onTap});
  final FirstTaskItem task;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(rpx(26)),
      child: Semantics(
        container: true,
        button: onTap != null,
        label: '${task.title}，待开始',
        excludeSemantics: true,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xffe8f7ef), Color(0xffeaf3fd)],
            ),
            borderRadius: BorderRadius.circular(rpx(26)),
          ),
          padding: EdgeInsets.all(rpx(19)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _TaskThumb(),
              SizedBox(width: rpx(19)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: rpx(28),
                              fontWeight: FontWeight.w700,
                              color: Pa.text,
                            ),
                          ),
                        ),
                        Text(
                          task.pay,
                          style: TextStyle(
                            fontSize: rpx(32),
                            fontWeight: FontWeight.w700,
                            color: Pa.primary,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: rpx(6)),
                    Text(
                      task.store,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
                    ),
                    SizedBox(height: rpx(6)),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.time,
                            style: TextStyle(
                              fontSize: rpx(22),
                              color: Pa.secondary,
                            ),
                          ),
                        ),
                        Text(
                          task.status,
                          style: TextStyle(fontSize: rpx(22), color: Pa.muted),
                        ),
                        SizedBox(width: rpx(4)),
                        Icon(
                          Icons.chevron_right,
                          size: rpx(28),
                          color: Pa.muted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TaskThumb extends StatelessWidget {
  const _TaskThumb();

  @override
  Widget build(BuildContext context) => Container(
    width: rpx(93),
    height: rpx(93),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(rpx(19)),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xffcfe9dc), Color(0xffdbe7f7)],
      ),
    ),
    child: Icon(
      Icons.storefront_outlined,
      size: rpx(45),
      color: Color(0xff4f7d68),
    ),
  );
}

class _LockTile extends StatelessWidget {
  const _LockTile();

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: '任务暂未开放',
    excludeSemantics: true,
    child: Container(
      width: rpx(116),
      height: rpx(90),
      decoration: BoxDecoration(
        color: const Color(0xfff0ebfd),
        borderRadius: BorderRadius.circular(rpx(22)),
      ),
      child: Icon(Icons.lock_outline, size: rpx(35), color: Color(0xff8d78d8)),
    ),
  );
}

class _PromiseLine extends StatelessWidget {
  const _PromiseLine({required this.text, this.rulesLabel, this.onRules});
  final String text;
  final String? rulesLabel;
  final VoidCallback? onRules;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: rpx(24),
      height: 1.6,
      color: Pa.secondary,
    );
    final linkStyle = style.copyWith(color: Pa.primary);
    return GestureDetector(
      key: rulesLabel == null ? null : const ValueKey('promise-rules'),
      behavior: HitTestBehavior.opaque,
      onTap: rulesLabel == null ? null : onRules,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '· $text', style: style),
            if (rulesLabel case final label?)
              TextSpan(
                text: label,
                style: linkStyle.copyWith(
                  decoration: TextDecoration.underline,
                  decorationColor: Pa.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmedLine extends StatelessWidget {
  const _ConfirmedLine({this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: rpx(22)),
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: rpx(21), vertical: rpx(17)),
      decoration: BoxDecoration(
        color: Pa.primary1,
        borderRadius: BorderRadius.circular(rpx(19)),
      ),
      child: Row(
        children: [
          Container(
            width: rpx(32),
            height: rpx(32),
            decoration: const BoxDecoration(
              color: Pa.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check, size: rpx(21), color: Colors.white),
          ),
          SizedBox(width: rpx(13)),
          Expanded(
            child: Text(
              label ?? '已确认履约承诺',
              style: TextStyle(
                fontSize: rpx(22),
                fontWeight: FontWeight.w600,
                color: Pa.primary,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
