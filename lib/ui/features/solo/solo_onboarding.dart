import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/rpx.dart';
import '../../../data/solo_store.dart';
import 'solo_ui.dart';

const _defaultSkills = ['电商详情页设计', '品牌 Logo / VI', '独立站 UI'];
const _defaultReds = ['无定金', '无限改稿', '撞期急单'];
const _rateOptions = [150.0, 200.0, 250.0];

List<WeeklySlot> _defaultSlots() => [
  WeeklySlot(weekday: DateTime.tuesday, start: '20:00', end: '22:30'),
  WeeklySlot(weekday: DateTime.thursday, start: '20:00', end: '22:30'),
  WeeklySlot(weekday: DateTime.saturday, start: '14:00', end: '18:30'),
  WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
];

/// 3-step, 10-second lightweight onboarding:
/// ① skills → ② weekly slots (live exact hours) → ③ minimum rate + red lines.
///
/// Every step transition is guarded by `_busy`; a rapid double tap can never
/// skip a step or write the onboarding snapshot twice. The final write goes
/// straight into the single [SoloStore], so every tab sees the new baseline.
class OnboardingCard extends StatefulWidget {
  const OnboardingCard({super.key, required this.store});
  final SoloStore store;

  @override
  State<OnboardingCard> createState() => _OnboardingCardState();
}

class _OnboardingCardState extends State<OnboardingCard> {
  int _step = 0;
  bool _busy = false;
  late List<WeeklySlot> _slots;
  late Set<int> _picked;
  late Set<String> _skills;
  late Set<String> _reds;
  late double _rate;

  SoloStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _skills = {...(_defaultSkills.where(store.skills.contains))};
    if (_skills.isEmpty) _skills = {..._defaultSkills};
    _slots = store.weeklySlots.isEmpty
        ? _defaultSlots()
        : [...store.weeklySlots];
    _picked = {for (var i = 0; i < _slots.length; i++) i};
    _rate = _rateOptions.contains(store.minHourlyRate)
        ? store.minHourlyRate
        : 200;
    _reds = {...(_defaultReds.where(store.redLines.contains))};
    if (_reds.isEmpty) _reds = {..._defaultReds};
  }

  double get _total => _picked.fold(0.0, (s, i) => s + _slots[i].hours);

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (!mounted) return;
    await action();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _next() {
    return _guard(() async {
      if (_step == 0 && _skills.isEmpty) return;
      if (_step == 1 && (_total <= 0 || _total + 1e-9 < store.assignedHours)) {
        return;
      }
      if (_step < 2) {
        setState(() => _step += 1);
      } else {
        _finish();
      }
    });
  }

  Future<void> _prev() {
    return _guard(() async {
      if (_step > 0) setState(() => _step -= 1);
    });
  }

  void _finish() {
    store.completeOnboarding(
      selectedSkills: _defaultSkills.where(_skills.contains).toList(),
      slots: [
        for (var i = 0; i < _slots.length; i++)
          if (_picked.contains(i)) _slots[i],
      ],
      minRate: _rate,
      reds: _defaultReds.where(_reds.contains).toList(),
    );
  }

  Future<void> _usePreset() {
    return _guard(() async {
      _finishWithPreset();
    });
  }

  void _finishWithPreset() {
    store.completeOnboarding(
      selectedSkills: [..._defaultSkills],
      slots: _defaultSlots(),
      minRate: 200,
      reds: [..._defaultReds],
    );
  }

  @override
  Widget build(BuildContext context) {
    final assigned = store.assignedHours;
    final total = _total;
    final canNext = _step == 0
        ? _skills.isNotEmpty
        : _step == 1
        ? (total > 0 && total + 1e-9 >= assigned)
        : _reds.isNotEmpty;
    return Container(
      decoration: soloCard(radius: 24),
      padding: EdgeInsets.all(rpx(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: rpx(38),
                height: rpx(38),
                decoration: BoxDecoration(
                  color: SoloColor.soft,
                  borderRadius: BorderRadius.circular(rpx(12)),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  size: rpx(22),
                  color: SoloColor.ink,
                ),
              ),
              SizedBox(width: rpx(10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '先定下你的经营底盘',
                      style: TextStyle(
                        fontSize: rpx(26),
                        fontWeight: FontWeight.w800,
                        color: SoloColor.ink,
                      ),
                    ),
                    Text(
                      '3 步 · 约 10 秒，之后全站都按它判断',
                      style: TextStyle(
                        fontSize: rpx(19),
                        color: SoloColor.muted,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _usePreset,
                style: TextButton.styleFrom(
                  foregroundColor: SoloColor.teal,
                  padding: EdgeInsets.symmetric(horizontal: rpx(8)),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '一键默认预设',
                  style: TextStyle(
                    fontSize: rpx(21),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: rpx(18)),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                Expanded(
                  child: Container(
                    height: rpx(6),
                    decoration: BoxDecoration(
                      color: i <= _step ? SoloColor.ink : SoloColor.hairline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                if (i < 2) SizedBox(width: rpx(8)),
              ],
            ],
          ),
          SizedBox(height: rpx(12)),
          Text(
            '第 ${_step + 1} / 3 步',
            style: TextStyle(
              fontSize: rpx(19),
              color: SoloColor.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: rpx(16)),
          if (_step == 0)
            ..._skillsStep()
          else if (_step == 1)
            ..._slotsStep(total, assigned)
          else
            ..._rateStep(total),
          SizedBox(height: rpx(20)),
          Row(
            children: [
              if (_step > 0) ...[
                Expanded(
                  child: SoloButton(
                    label: '上一步',
                    kind: SoloButtonKind.outline,
                    onPressed: _busy ? null : _prev,
                    height: 46,
                    fontSize: 23,
                  ),
                ),
                SizedBox(width: rpx(12)),
              ],
              Expanded(
                flex: 2,
                child: SoloButton(
                  label: _step == 2 ? '完成建档' : '下一步',
                  onPressed: _busy || !canNext ? null : _next,
                  height: 46,
                  fontSize: 23,
                ),
              ),
            ],
          ),
          if (_step == 1 && total + 1e-9 < assigned)
            Padding(
              padding: EdgeInsets.only(top: rpx(8)),
              child: Text(
                '当前已安排 ${hourText(assigned)} 小时，可接时段不能少于这个数',
                style: TextStyle(fontSize: rpx(19), color: SoloColor.red),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _skillsStep() => [
    Text(
      '① 技能方向',
      style: TextStyle(
        fontSize: rpx(30),
        fontWeight: FontWeight.w800,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(6)),
    Text(
      '你主要靠哪些技能接单？可多选，之后每单都按这些方向判断。',
      style: TextStyle(
        fontSize: rpx(21),
        color: SoloColor.secondary,
        height: 1.45,
      ),
    ),
    SizedBox(height: rpx(14)),
    Wrap(
      spacing: rpx(10),
      runSpacing: rpx(10),
      children: [
        for (final skill in _defaultSkills)
          _Choice(
            label: skill,
            selected: _skills.contains(skill),
            onTap: _busy
                ? null
                : () => setState(() {
                    if (_skills.contains(skill)) {
                      _skills.remove(skill);
                    } else {
                      _skills.add(skill);
                    }
                  }),
          ),
      ],
    ),
    SizedBox(height: rpx(12)),
    Text(
      '已选 ${_skills.length} 项 · 你的底线时薪将按这些技能来评估',
      style: TextStyle(fontSize: rpx(19), color: SoloColor.muted),
    ),
  ];

  List<Widget> _slotsStep(double total, double assigned) => [
    Text(
      '② 每周可接时段',
      style: TextStyle(
        fontSize: rpx(30),
        fontWeight: FontWeight.w800,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(6)),
    Text(
      '选你固定能留给客户交付的整块时间。小时数会精确汇总到全站。',
      style: TextStyle(
        fontSize: rpx(21),
        color: SoloColor.secondary,
        height: 1.45,
      ),
    ),
    SizedBox(height: rpx(12)),
    for (var i = 0; i < _slots.length; i++)
      Padding(
        padding: EdgeInsets.only(bottom: rpx(8)),
        child: Material(
          color: _picked.contains(i) ? SoloColor.soft : Colors.white,
          borderRadius: BorderRadius.circular(rpx(15)),
          child: InkWell(
            borderRadius: BorderRadius.circular(rpx(15)),
            onTap: _busy
                ? null
                : () => setState(() {
                    if (_picked.contains(i)) {
                      _picked.remove(i);
                    } else {
                      _picked.add(i);
                    }
                  }),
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
      padding: EdgeInsets.symmetric(horizontal: rpx(16), vertical: rpx(13)),
      decoration: BoxDecoration(
        color: SoloColor.tealSoft,
        borderRadius: BorderRadius.circular(rpx(14)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '合计 ${hourText(total)} 小时/周',
              style: tabular(
                size: 25,
                weight: FontWeight.w800,
                color: SoloColor.teal,
              ),
            ),
          ),
          Text(
            '已安排 ${hourText(assigned)}h · 待安排 ${hourText(math.max(0, total - assigned))}h',
            style: tabular(
              size: 19,
              weight: FontWeight.w600,
              color: SoloColor.secondary,
            ),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _rateStep(double total) => [
    Text(
      '③ 底线时薪与拒接红线',
      style: TextStyle(
        fontSize: rpx(30),
        fontWeight: FontWeight.w800,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(6)),
    Text(
      '报价低于底线，或碰到红线，我会先拦下来，不擅自改你的排期。',
      style: TextStyle(
        fontSize: rpx(21),
        color: SoloColor.secondary,
        height: 1.45,
      ),
    ),
    SizedBox(height: rpx(14)),
    Text(
      '真实有效时薪底线',
      style: TextStyle(
        fontSize: rpx(21),
        fontWeight: FontWeight.w700,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(8)),
    Row(
      children: [
        for (final r in _rateOptions) ...[
          Expanded(
            child: _Choice(
              label: '¥${r.round()}/h',
              selected: _rate == r,
              onTap: _busy ? null : () => setState(() => _rate = r),
              center: true,
            ),
          ),
          if (r != _rateOptions.last) SizedBox(width: rpx(8)),
        ],
      ],
    ),
    SizedBox(height: rpx(16)),
    Text(
      '拒接红线',
      style: TextStyle(
        fontSize: rpx(21),
        fontWeight: FontWeight.w700,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(8)),
    Wrap(
      spacing: rpx(10),
      runSpacing: rpx(10),
      children: [
        for (final red in _defaultReds)
          _Choice(
            label: red,
            selected: _reds.contains(red),
            onTap: _busy
                ? null
                : () => setState(() {
                    if (_reds.contains(red)) {
                      _reds.remove(red);
                    } else {
                      _reds.add(red);
                    }
                  }),
          ),
      ],
    ),
    SizedBox(height: rpx(14)),
    Text(
      '底线 ${yuan(_rate, cents: false)}/h · ${_skills.length} 项技能 · 每周 ${hourText(total)} 小时',
      style: TextStyle(fontSize: rpx(20), color: SoloColor.muted, height: 1.5),
    ),
  ];
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.center = false,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool center;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? SoloColor.ink : Colors.white,
    borderRadius: BorderRadius.circular(rpx(16)),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(rpx(16)),
      child: Container(
        alignment: center ? Alignment.center : null,
        padding: EdgeInsets.symmetric(horizontal: rpx(18), vertical: rpx(13)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(rpx(16)),
          border: Border.all(
            color: selected ? SoloColor.ink : SoloColor.hairline,
          ),
        ),
        child: Text(
          label,
          textAlign: center ? TextAlign.center : null,
          style: TextStyle(
            fontSize: rpx(22),
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : SoloColor.ink,
          ),
        ),
      ),
    ),
  );
}
