import 'package:material_ui/material_ui.dart';

import '../../../../../domain/models/availability.dart';
import '../../../../core/rpx.dart';
import 'card_style.dart';
import 'time_pick.dart';

/// The conditions about to be handed over, the agent's assessment of them, and what the
/// user can do; once handed, only what the agent confirmed it saved.
class WorkReview extends StatefulWidget {
  const WorkReview({
    super.key,
    required this.title,
    required this.jobs,
    required this.place,
    required this.availability,
    required this.analysis,
    required this.state,
    required this.doneText,
    required this.confirmLabel,
    required this.adjustLabel,
    required this.enabled,
    required this.onConfirm,
    required this.onAdjust,
    this.savedAt,
    this.edits = const {},
  });
  final Map<String, ({String label, VoidCallback action})> edits;
  final String title;
  final List<String> jobs;
  final String? place, doneText, confirmLabel, adjustLabel;
  final Availability availability;
  final Map<Object?, Object?>? analysis;

  /// `open`, `handed`, or `history` for a review a newer one replaced.
  final String state;
  final bool enabled;
  final VoidCallback? onConfirm, onAdjust;
  final DateTime? savedAt;

  @override
  State<WorkReview> createState() => _WorkReviewState();
}

class _WorkReviewState extends State<WorkReview> {
  Widget _editButton(String field) {
    final edit = widget.edits[field];
    if (edit == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: edit.label,
      onPressed: widget.enabled ? edit.action : null,
      style: IconButton.styleFrom(
        padding: EdgeInsets.zero,
        fixedSize: Size(rpx(60), field == 'time' ? rpx(60) : rpx(37)),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: Pa.primary,
        disabledForegroundColor: Pa.muted,
        visualDensity: VisualDensity.standard,
      ),
      icon: Icon(Icons.edit_outlined, size: rpx(26)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jobs = widget.jobs;
    final analysis = widget.analysis;
    return Container(
      padding: EdgeInsets.only(top: rpx(34), bottom: rpx(30)),
      decoration: BoxDecoration(
        color: Pa.card,
        borderRadius: BorderRadius.circular(rpx(26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (analysis != null) ...[
            _side(_conditions(jobs)),
            _Analysis(analysis),
            _side(_actions()),
          ] else
            _side(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _conditions(jobs),
                  Padding(
                    padding: EdgeInsets.only(top: rpx(26), bottom: rpx(22)),
                    child: DashedLine(color: Pa.divider),
                  ),
                  _actions(),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _side(Widget child) => Padding(
    padding: EdgeInsets.symmetric(horizontal: rpx(30)),
    child: child,
  );

  Widget _conditions(List<String> jobs) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: EdgeInsets.only(bottom: rpx(22)),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Pa.divider)),
        ),
        child: Text(
          widget.title,
          style: TextStyle(
            fontSize: rpx(32),
            height: 1.5,
            fontWeight: FontWeight.w700,
            color: Pa.text,
          ),
        ),
      ),
      SizedBox(height: rpx(22)),
      _Item(
        label: '擅长干的活',
        edit: _editButton('jobs'),
        value: jobs.length < 3 ? jobs.join('、') : '共 ${jobs.length} 项',
      ),
      if (jobs.length >= 3)
        Padding(
          padding: EdgeInsets.only(top: rpx(11)),
          child: Text(
            jobs.join('、'),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: rpx(24),
              height: 1.6,
              color: Pa.secondary,
            ),
          ),
        ),
      if (widget.place case final place?) ...[
        SizedBox(height: rpx(19)),
        _Item(label: '常用出发地', edit: _editButton('place'), value: place),
      ],
      SizedBox(height: rpx(19)),
      _Item(
        label: '可接活时间',
        edit: _editButton('time'),
        value: [
          if (widget.availability.weekdays.isNotEmpty)
            '每周约 ${formatHours(widget.availability.weeklyHours)} 小时',
          if (widget.availability.hasDates)
            '${widget.availability.dates.length} 天单独设置',
        ].join('，'),
      ),
      TimeLines(widget.availability, maxRows: 3),
    ],
  );

  Widget _actions() {
    if (widget.state == 'handed' && widget.doneText != null) {
      return Semantics(
        liveRegion: true,
        child: Row(
          children: [
            Container(
              width: rpx(34),
              height: rpx(34),
              decoration: const BoxDecoration(
                color: Pa.primary1,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check, size: rpx(24), color: Pa.primary),
            ),
            SizedBox(width: rpx(13)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.doneText!,
                    style: TextStyle(
                      fontSize: rpx(24),
                      fontWeight: FontWeight.w600,
                      color: Pa.primary,
                    ),
                  ),
                  if (widget.savedAt case final saved?)
                    Text(
                      '${saved.month}月${saved.day}日 ${saved.hour.toString().padLeft(2, '0')}:${saved.minute.toString().padLeft(2, '0')}',
                      style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (widget.state != 'open' || widget.confirmLabel == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: rpx(30)),
        PaButton(
          label: widget.confirmLabel!,
          height: rpx(78),
          minWidth: double.infinity,
          onPressed: widget.enabled ? widget.onConfirm : null,
        ),
        if (widget.adjustLabel != null && widget.edits.isEmpty) ...[
          SizedBox(height: rpx(15)),
          PaButton(
            label: widget.adjustLabel!,
            kind: PaButtonKind.soft,
            height: rpx(78),
            minWidth: double.infinity,
            onPressed: widget.enabled ? widget.onAdjust : null,
          ),
        ],
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.label, required this.edit, required this.value});
  final String label, value;
  final Widget edit;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        label,
        style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
      ),
      edit,
      SizedBox(width: rpx(15)),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: rpx(26),
            fontWeight: FontWeight.w600,
            color: Pa.text,
          ),
        ),
      ),
    ],
  );
}

/// The agent's assessment. When orders are few, each line is a fact and, in the accent colour,
/// what to change.
class _Analysis extends StatelessWidget {
  const _Analysis(this.analysis);
  final Map<Object?, Object?> analysis;

  @override
  Widget build(BuildContext context) {
    final poor = analysis['level'] == 'poor';
    final lines = strings(analysis['lines']);
    final parts = analysis['parts'] is List
        ? analysis['parts']! as List
        : const <Object?>[];
    return Container(
      margin: EdgeInsets.fromLTRB(rpx(30), rpx(26), rpx(30), 0),
      padding: EdgeInsets.symmetric(horizontal: rpx(26), vertical: rpx(22)),
      decoration: BoxDecoration(
        color: Pa.primary1,
        borderRadius: BorderRadius.circular(rpx(22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, line) in lines.indexed)
            Padding(
              padding: EdgeInsets.symmetric(vertical: rpx(7)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: rpx(11),
                    height: rpx(11),
                    margin: EdgeInsets.only(top: rpx(15)),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Pa.primary,
                    ),
                  ),
                  SizedBox(width: rpx(15)),
                  Expanded(
                    child: Text.rich(
                      switch (i < parts.length ? parts[i] : null) {
                        {
                          'fact': final String fact,
                          'advice': final String advice,
                        }
                            when poor && advice.isNotEmpty =>
                          TextSpan(
                            children: [
                              TextSpan(text: '$fact，'),
                              TextSpan(
                                text: advice,
                                style: const TextStyle(
                                  color: Color(0xff1677ff),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        _ => TextSpan(text: line),
                      },
                      style: TextStyle(
                        fontSize: rpx(24),
                        height: 1.6,
                        color: Pa.text,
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
}
