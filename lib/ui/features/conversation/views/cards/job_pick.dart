import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import 'card_style.dart';

/// Pick up to [max] jobs. The selection lives in the card's data model.
class JobPick extends StatefulWidget {
  const JobPick({
    super.key,
    required this.options,
    required this.common,
    required this.selected,
    required this.max,
    required this.confirmed,
    required this.enabled,
    required this.onSelect,
    required this.onSubmit,
    required this.onWrite,
  });
  final List<String> options, selected;
  final int common, max;
  final bool confirmed, enabled;
  final ValueChanged<List<String>> onSelect;
  final VoidCallback? onSubmit, onWrite;

  @override
  State<JobPick> createState() => _JobPickState();
}

class _JobPickState extends State<JobPick> {
  /// Jobs beyond the common ones stay on the card once they have been picked or said.
  late final Set<String> _retained = {...widget.selected};
  String? _hint;

  @override
  void didUpdateWidget(JobPick old) {
    super.didUpdateWidget(old);
    _retained.addAll(widget.selected);
    if (widget.confirmed) _hint = null;
  }

  List<String> get _tags => widget.confirmed
      ? widget.selected
      : [
          for (final (i, name) in widget.options.indexed)
            if (i < widget.common || _retained.contains(name)) name,
        ];

  void _toggle(String name) {
    final selected = [...widget.selected];
    if (selected.remove(name)) {
      setState(() => _hint = null);
      widget.onSelect(selected);
    } else if (selected.length >= widget.max) {
      setState(() => _hint = '最多选 ${widget.max} 个，先取消一个再选。');
    } else {
      setState(() => _hint = null);
      widget.onSelect([...selected, name]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = widget.confirmed, count = widget.selected.length;
    return PaCard(
      children: [
        CardHead(
          title: confirmed ? '擅长干的' : '先说说，你擅长干什么',
          trailing: confirmed ? '共 $count 项' : null,
          subtitle: confirmed ? null : '可多选',
        ),
        CardSection(
          top: rpx(26),
          child: Wrap(
            spacing: rpx(15),
            runSpacing: rpx(15),
            children: [
              for (final name in _tags)
                _Tag(
                  label: name,
                  picked: widget.selected.contains(name),
                  done: confirmed,
                  onTap: widget.enabled ? () => _toggle(name) : null,
                ),
            ],
          ),
        ),
        if (!confirmed) ...[
          CardSection(top: rpx(26), child: DashedLine()),
          CardSection(
            top: rpx(22),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: rpx(15),
              runSpacing: rpx(4),
              children: [
                Text(
                  '你擅长的不在上面？',
                  style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                ),
                WriteLink(
                  label: '自己说一个',
                  onTap: widget.enabled ? widget.onWrite : null,
                ),
              ],
            ),
          ),
          if (_hint case final hint?)
            CardSection(
              top: rpx(19),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  hint,
                  style: TextStyle(fontSize: rpx(22), color: Pa.primary),
                ),
              ),
            ),
          CardSection(
            top: rpx(34),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '已选 $count 项',
                    style: TextStyle(fontSize: rpx(22), color: Pa.secondary),
                  ),
                ),
                PaButton(
                  label: '选好了',
                  minWidth: rpx(224),
                  onPressed: widget.enabled && count > 0
                      ? widget.onSubmit
                      : null,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.picked,
    required this.done,
    this.suggested = false,
    required this.onTap,
  });
  final String label;
  final bool picked, done, suggested;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = !picked
        ? (suggested ? Pa.primary : Pa.border)
        : (done ? Pa.primary1 : Pa.primary);
    final color = !picked
        ? (suggested ? Pa.primary : Pa.text)
        : (done ? const Color(0xff3c2a9c) : Pa.primary);
    final weight = !picked
        ? FontWeight.w400
        : (done ? FontWeight.w500 : FontWeight.w600);
    return Semantics(
      hint: suggested && !picked ? '经纪人建议的相近岗位' : null,
      checked: done ? null : picked,
      enabled: done ? null : onTap != null,
      excludeSemantics: true,
      label: label,
      onTap: done ? null : onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: done ? null : onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: rpx(22),
                vertical: rpx(13),
              ),
              decoration: BoxDecoration(
                color: picked ? Pa.primary1 : Pa.card,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: rpx(24),
                  height: 1.4,
                  color: color,
                  fontWeight: weight,
                ),
              ),
            ),
            if (picked && !done)
              Positioned(
                top: rpx(-7),
                right: rpx(-4),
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
                      fontSize: rpx(19),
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

Future<List<String>?> showJobPickSheet(
  BuildContext context,
  List<String> options,
  List<String> initial,
  int max,
  List<String> suggested,
) {
  final selected = [...initial];
  String? hint;
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: Colors.black54,
    backgroundColor: Pa.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(rpx(37))),
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, update) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(rpx(37), rpx(19), rpx(37), rpx(34)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const DelegationSheetHeader(title: '修改擅长干的', subtitle: '可多选'),
              SizedBox(height: rpx(34)),
              Wrap(
                spacing: rpx(19),
                runSpacing: rpx(19),
                children: [
                  for (final option in {...options, ...initial})
                    _Tag(
                      label: option,
                      picked: selected.contains(option),
                      suggested: suggested.contains(option),
                      done: false,
                      onTap: () => update(() {
                        hint = null;
                        if (selected.remove(option)) return;
                        if (selected.length >= max) {
                          hint = '最多选 $max 个，先取消一个再选。';
                          return;
                        }
                        selected.add(option);
                      }),
                    ),
                ],
              ),
              if (hint != null)
                Text(hint!, style: const TextStyle(color: Pa.primary)),
              SizedBox(height: rpx(30)),
              const Divider(color: Pa.divider, height: 1),
              SizedBox(height: rpx(22)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '已选 ${selected.length} 项',
                      style: TextStyle(fontSize: rpx(24), color: Pa.secondary),
                    ),
                  ),
                  PaButton(
                    label: '确定',
                    height: rpx(56),
                    onPressed: selected.isEmpty
                        ? null
                        : () => Navigator.pop(context, selected),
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
