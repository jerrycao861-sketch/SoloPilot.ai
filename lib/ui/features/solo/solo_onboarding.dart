import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/availability.dart'
    hide availabilityFromSlots, hourText;
import '../../core/rpx.dart';
import '../../../data/solo_store.dart';
import 'solo_ui.dart';
import 'weekly_time_sheet.dart';

const _defaultSkills = ['电商详情页设计', '品牌 Logo / VI', '独立站 UI'];
const _defaultReds = ['无定金', '无限改稿', '撞期急单'];
const _rateOptions = [150.0, 200.0, 250.0];

List<WeeklySlot> _defaultSlots() => [
  WeeklySlot(weekday: DateTime.tuesday, start: '20:00', end: '22:30'),
  WeeklySlot(weekday: DateTime.thursday, start: '20:00', end: '22:30'),
  WeeklySlot(weekday: DateTime.saturday, start: '14:00', end: '18:30'),
  WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
];

/// Light, gallery-white onboarding card: hairline border + soft warm lift.
BoxDecoration _onboardingCardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: const Color(0xffefece6), width: 1),
  boxShadow: [
    BoxShadow(
      color: const Color.fromRGBO(32, 28, 22, 0.048),
      offset: const Offset(0, 4),
      blurRadius: 18,
    ),
  ],
);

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
  int _timeRevision = 0;
  bool _presetFilled = false;
  bool _customRate = false;
  late Availability _availability;
  late Set<String> _skills;
  late List<String> _customSkills;
  late Set<String> _reds;
  late List<String> _customReds;
  late double _rate;
  int _seenPatchRevision = 0;
  final _skillCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();

  SoloStore get store => widget.store;
  List<String> get _allSkills => [..._defaultSkills, ..._customSkills];
  List<String> get _allReds => [..._defaultReds, ..._customReds];
  double get _total => _availability.weeklyHours;
  bool get _rateValid => _rate.isFinite && _rate > 0 && _rate <= 100000;

  @override
  void initState() {
    super.initState();
    _step = store.onboardingStep.clamp(0, 2);
    _seenPatchRevision = store.onboardingPatchRevision;
    _syncFieldsFromStore();
  }

  /// Only runs on init and when a chat onboardingPatch bumps the revision; the
  /// card's own edits write through to Store silently and keep local state.
  void _syncFieldsFromStore() {
    _customSkills = [...store.skills.where((s) => !_defaultSkills.contains(s))];
    _skills = {...store.skills};
    _customReds = [...store.redLines.where((r) => !_defaultReds.contains(r))];
    _reds = {...store.redLines};
    _availability = weeklyAvailabilityFromSlots(
      store.weeklySlots.isEmpty ? _defaultSlots() : store.weeklySlots,
    );
    _timeRevision++;
    _rate = store.minHourlyRate > 0 ? store.minHourlyRate : 200;
    _customRate = !_rateOptions.contains(_rate);
    if (_customRate) {
      _rateCtrl.text = _rate.round().toString();
    } else {
      _rateCtrl.clear();
    }
    _skillCtrl.clear();
    _step = store.onboardingStep.clamp(0, 2);
    _presetFilled = false;
  }

  @override
  void didUpdateWidget(covariant OnboardingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.store.onboardingPatchRevision != _seenPatchRevision) {
      _seenPatchRevision = widget.store.onboardingPatchRevision;
      _syncFieldsFromStore();
    }
  }

  void _commitSkills() {
    store.setOnboardingSkills([
      for (final skill in _allSkills)
        if (_skills.contains(skill)) skill,
    ]);
  }

  void _commitReds() {
    store.setOnboardingRedLines([
      for (final red in _allReds)
        if (_reds.contains(red)) red,
    ]);
  }

  @override
  void dispose() {
    _skillCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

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
      if (_step == 1 &&
          (_availability.isEmpty ||
              availabilityHasShortRuns(_availability) ||
              _total + 1e-9 < store.assignedHours)) {
        return;
      }
      if (_step == 2 && (_reds.isEmpty || !_rateValid)) return;
      if (_step == 0) _commitSkills();
      if (_step == 1) {
        store.updateWeeklySlots(
          slotsFromAvailability(_availability),
          silent: true,
        );
      }
      if (_step == 2) {
        store.setOnboardingRateDraft(_rate);
        _commitReds();
        _finish();
        return;
      }
      setState(() {
        _step += 1;
        _presetFilled = false;
      });
      store.setOnboardingStep(_step);
    });
  }

  Future<void> _prev() {
    return _guard(() async {
      if (_step > 0) {
        setState(() {
          _step -= 1;
          _presetFilled = false;
        });
        store.setOnboardingStep(_step);
      }
    });
  }

  void _finish() {
    store.completeOnboarding(
      selectedSkills: [
        for (final skill in _allSkills)
          if (_skills.contains(skill)) skill,
      ],
      slots: slotsFromAvailability(_availability),
      minRate: _rate,
      reds: [
        for (final red in _allReds)
          if (_reds.contains(red)) red,
      ],
    );
  }

  /// The top-right shortcut only fills a default profile into the three
  /// questions; it never completes onboarding. Users can keep editing time
  /// cells, skills, rate and red lines afterwards.
  void _usePreset() {
    if (_busy) return;
    final defaults = _defaultSlots();
    setState(() {
      _skills = {..._defaultSkills};
      _customSkills = [];
      _skillCtrl.clear();
      _availability = weeklyAvailabilityFromSlots(defaults);
      _timeRevision++;
      _rate = 200;
      _customRate = false;
      _rateCtrl.clear();
      _reds = {..._defaultReds};
      _presetFilled = true;
    });
    store.setOnboardingSkills(_defaultSkills);
    store.setOnboardingRateDraft(200);
    store.setOnboardingRedLines(_defaultReds);
    store.updateWeeklySlots(defaults, silent: true);
  }

  void _onAvailability(Availability next) {
    setState(() {
      _availability = next;
      _presetFilled = false;
    });
    final slots = slotsFromAvailability(next);
    if (!availabilityHasShortRuns(next) &&
        slots.isNotEmpty &&
        next.hours + 1e-9 >= store.assignedHours) {
      store.updateWeeklySlots(slots, silent: true);
    }
  }

  void _addCustomSkill() {
    final raw = _skillCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (raw.isEmpty) return;
    setState(() {
      if (!_allSkills.contains(raw)) _customSkills.add(raw);
      _skills.add(raw);
      _skillCtrl.clear();
      _presetFilled = false;
    });
    _commitSkills();
  }

  void _onRateInput(String value) {
    final parsed = double.tryParse(value.trim());
    setState(() {
      _rate = parsed ?? 0;
      _customRate = true;
      _presetFilled = false;
    });
    if (parsed != null) store.setOnboardingRateDraft(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final assigned = store.assignedHours;
    final total = _total;
    final canNext = _step == 0
        ? _skills.isNotEmpty
        : _step == 1
        ? (!_availability.isEmpty &&
              !availabilityHasShortRuns(_availability) &&
              total + 1e-9 >= assigned)
        : (_reds.isNotEmpty && _rateValid);
    return Container(
      decoration: _onboardingCardDecoration(),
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
                      '3 步 · 约 10 秒，之后每一单都按它帮你把关',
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
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: i <= _step ? SoloColor.teal : SoloColor.hairline,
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
          if (_presetFilled)
            Padding(
              padding: EdgeInsets.only(top: rpx(8)),
              child: Text(
                '已填入默认预设，可以继续增减每一项；准备好了再点下一步。',
                style: TextStyle(
                  fontSize: rpx(19),
                  color: SoloColor.teal,
                  height: 1.4,
                ),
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
          if (_step == 1 && (_availability.isEmpty || total + 1e-9 < assigned))
            Padding(
              padding: EdgeInsets.only(top: rpx(8)),
              child: Text(
                _availability.isEmpty
                    ? '先在上面点选或拖选你的可接活时间'
                    : '当前已安排 ${hourText(assigned)} 小时，可接时段不能少于这个数',
                style: TextStyle(fontSize: rpx(19), color: SoloColor.red),
              ),
            ),
          if (_step == 2 &&
              _customRate &&
              _rateCtrl.text.trim().isNotEmpty &&
              !_rateValid)
            Padding(
              padding: EdgeInsets.only(top: rpx(8)),
              child: Text(
                '请输入一个大于 0 的底线时薪，如 220',
                style: TextStyle(fontSize: rpx(19), color: SoloColor.red),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _skillsStep() => [
    Text(
      '先说说，你擅长干什么？',
      style: TextStyle(
        fontSize: rpx(30),
        fontWeight: FontWeight.w800,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(6)),
    Text(
      '可多选，常见方向都在下面；没找到合适的，就自己说一个。',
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
        for (final skill in _allSkills)
          _Choice(
            label: skill,
            selected: _skills.contains(skill),
            onTap: _busy
                ? null
                : () {
                    setState(() {
                      _presetFilled = false;
                      if (_skills.contains(skill)) {
                        _skills.remove(skill);
                      } else {
                        _skills.add(skill);
                      }
                    });
                    _commitSkills();
                  },
          ),
      ],
    ),
    SizedBox(height: rpx(14)),
    Row(
      children: [
        Icon(Icons.edit_outlined, size: rpx(20), color: SoloColor.secondary),
        SizedBox(width: rpx(5)),
        Text(
          '自己说一个',
          style: TextStyle(
            fontSize: rpx(22),
            fontWeight: FontWeight.w700,
            color: SoloColor.ink,
          ),
        ),
        SizedBox(width: rpx(8)),
        Expanded(
          child: Text(
            '你擅长的不在上面？直接写下来。',
            style: TextStyle(fontSize: rpx(19), color: SoloColor.muted),
          ),
        ),
      ],
    ),
    SizedBox(height: rpx(8)),
    Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(rpx(14)),
              border: Border.all(color: SoloColor.hairline),
            ),
            padding: EdgeInsets.symmetric(horizontal: rpx(14)),
            child: TextField(
              controller: _skillCtrl,
              enabled: !_busy,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addCustomSkill(),
              style: TextStyle(fontSize: rpx(22), color: SoloColor.ink),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: rpx(14)),
                hintText: '比如：小红书封面设计',
                hintStyle: TextStyle(fontSize: rpx(21), color: SoloColor.muted),
              ),
            ),
          ),
        ),
        SizedBox(width: rpx(8)),
        SoloButton(
          label: '添加',
          kind: SoloButtonKind.outline,
          expand: false,
          height: 44,
          fontSize: 21,
          onPressed: _busy ? null : _addCustomSkill,
        ),
      ],
    ),
    SizedBox(height: rpx(12)),
    Text(
      '已选 ${_skills.length} 项${_customSkills.isEmpty ? '' : ' · 其中 ${_customSkills.length} 项是你自己说的'}',
      style: TextStyle(fontSize: rpx(19), color: SoloColor.muted),
    ),
  ];

  List<Widget> _slotsStep(double total, double assigned) => [
    Text(
      '你可接活的时间段有哪些？',
      style: TextStyle(
        fontSize: rpx(30),
        fontWeight: FontWeight.w800,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(6)),
    Text(
      '在下面点选或长按拖选你每周能空出来的时间，半小时一格。',
      style: TextStyle(
        fontSize: rpx(21),
        color: SoloColor.secondary,
        height: 1.45,
      ),
    ),
    SizedBox(height: rpx(12)),
    Container(
      padding: EdgeInsets.symmetric(horizontal: rpx(16), vertical: rpx(12)),
      decoration: BoxDecoration(
        color: SoloColor.tealSoft,
        borderRadius: BorderRadius.circular(rpx(14)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '每周可接 ${hourText(total)} 小时',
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
    SizedBox(height: rpx(12)),
    Container(
      // Internal scrolling: on a 390×844 first screen this keeps the
      // 上一步 / 下一步 row above the composer instead of pushing it below.
      height: rpx(480),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(rpx(18)),
        border: Border.all(color: SoloColor.hairline),
      ),
      child: WeeklyTimeSheet(
        key: ValueKey('onboarding-time-$_timeRevision'),
        initial: _availability,
        today: dateKey(DateTime.now()),
        weeklyOnly: true,
        embedded: true,
        minHours: assigned,
        onChanged: _onAvailability,
      ),
    ),
    SizedBox(height: rpx(10)),
    Text(
      '已选 ${formatHours(total)} 小时/周，会实时同步到日程、我的接活偏好和调整时间弹窗。',
      style: TextStyle(fontSize: rpx(19), color: SoloColor.muted, height: 1.45),
    ),
  ];

  List<Widget> _rateStep(double total) => [
    Text(
      '什么价以下、什么情况，\n先替你挡掉？',
      style: TextStyle(
        fontSize: rpx(30),
        fontWeight: FontWeight.w800,
        color: SoloColor.ink,
        height: 1.35,
      ),
    ),
    SizedBox(height: rpx(6)),
    Text(
      '挑一个你的底线时薪。低于它，或者碰到下面这些情况，我会先提醒你，不擅自改你的排期。',
      style: TextStyle(
        fontSize: rpx(21),
        color: SoloColor.secondary,
        height: 1.45,
      ),
    ),
    SizedBox(height: rpx(14)),
    Text(
      '底线时薪',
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
        for (final r in _rateOptions)
          _Choice(
            label: '¥${r.round()}/h',
            selected: !_customRate && _rate == r,
            onTap: _busy
                ? null
                : () {
                    setState(() {
                      _rate = r;
                      _customRate = false;
                      _presetFilled = false;
                    });
                    store.setOnboardingRateDraft(r);
                  },
          ),
        _Choice(
          label: '自定义时薪',
          selected: _customRate,
          onTap: _busy
              ? null
              : () => setState(() {
                  _customRate = true;
                  _presetFilled = false;
                  _rateCtrl.clear();
                  _rate = 0;
                }),
        ),
      ],
    ),
    if (_customRate)
      Padding(
        padding: EdgeInsets.only(top: rpx(10)),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(rpx(14)),
            border: Border.all(color: SoloColor.hairline),
          ),
          padding: EdgeInsets.symmetric(horizontal: rpx(14)),
          child: TextField(
            controller: _rateCtrl,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onChanged: _onRateInput,
            style: TextStyle(fontSize: rpx(24), color: SoloColor.ink),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: rpx(14)),
              prefixText: '¥ ',
              suffixText: ' / 小时',
              hintText: '如 220',
              hintStyle: TextStyle(fontSize: rpx(21), color: SoloColor.muted),
            ),
          ),
        ),
      ),
    SizedBox(height: rpx(16)),
    Text(
      '哪些情况，你想让我直接帮你挡掉？',
      style: TextStyle(
        fontSize: rpx(21),
        fontWeight: FontWeight.w700,
        color: SoloColor.ink,
      ),
    ),
    SizedBox(height: rpx(4)),
    Text(
      '拒接红线 · 可多选',
      style: TextStyle(fontSize: rpx(19), color: SoloColor.muted),
    ),
    SizedBox(height: rpx(8)),
    Wrap(
      spacing: rpx(10),
      runSpacing: rpx(10),
      children: [
        for (final red in _allReds)
          _Choice(
            label: red,
            selected: _reds.contains(red),
            onTap: _busy
                ? null
                : () {
                    setState(() {
                      _presetFilled = false;
                      if (_reds.contains(red)) {
                        _reds.remove(red);
                      } else {
                        _reds.add(red);
                      }
                    });
                    _commitReds();
                  },
          ),
      ],
    ),
    SizedBox(height: rpx(14)),
    Text(
      '底线 ${_rateValid ? '${yuan(_rate, cents: false)}/h' : '待填写'} · ${_skills.length} 项技能 · 每周 ${hourText(total)} 小时',
      style: TextStyle(fontSize: rpx(20), color: SoloColor.muted, height: 1.5),
    ),
  ];
}

/// After onboarding the three questions fold into this single-line receipt so
/// the conversation stays calm; the assistant's handoff follows immediately.
class OnboardingSummaryCard extends StatelessWidget {
  const OnboardingSummaryCard({super.key, required this.store});
  final SoloStore store;

  @override
  Widget build(BuildContext context) {
    final skills = store.skills;
    final lead = skills.isEmpty ? '技能' : skills.first;
    final more = skills.length > 1 ? ' 等 ${skills.length} 项' : '';
    return Container(
      decoration: _onboardingCardDecoration(),
      padding: EdgeInsets.symmetric(horizontal: rpx(18), vertical: rpx(14)),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_rounded,
            size: rpx(27),
            color: SoloColor.teal,
          ),
          SizedBox(width: rpx(8)),
          Expanded(
            child: Text(
              '已建档 · $lead$more · ${yuan(store.minHourlyRate, cents: false)}/h · 每周 ${hourText(store.delegatedHours)}h',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: rpx(20),
                fontWeight: FontWeight.w600,
                color: SoloColor.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? const Color(0xfff5f2ec) : Colors.white,
    borderRadius: BorderRadius.circular(rpx(16)),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(rpx(16)),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: rpx(18), vertical: rpx(13)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(rpx(16)),
          border: Border.all(
            color: selected ? SoloColor.ink : const Color(0xffe8e4dc),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: rpx(22),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? SoloColor.ink : SoloColor.secondary,
          ),
        ),
      ),
    ),
  );
}
