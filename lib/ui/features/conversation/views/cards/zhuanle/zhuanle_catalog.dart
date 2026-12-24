import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/rpx.dart';
import '../card_style.dart';
import '../pa_catalog.dart' show CardScope;
import 'intake_cards.dart';
import 'fulfill_cards.dart';
import 'next_cards.dart';
import 'paid_cards.dart';
import 'result_cards.dart';

/// The catalog 原设计稿's business cards travel in (接口契约/zhuanle-catalog-v1.json).
const zhuanleCatalogAsset = 'assets/a2ui/zhuanle-catalog-v1.json';

/// Components whose card face this client draws. Scripted view cards only tell the
/// conversation which step it is on; they have no face of their own.
const scriptedViews = {'Onboarding', 'FirstTask', 'Task', 'RePick', 'Veteran'};

Future<CatalogImplementation> loadZhuanleCatalog(AssetBundle bundle) async {
  final api = Catalog.fromJson(
    jsonDecode(await bundle.loadString(zhuanleCatalogAsset))
        as Map<String, Object?>,
  );
  ComponentImplementation implement(
    String name,
    ComponentWidgetBuilder builder,
  ) => ComponentImplementation(
    name: name,
    schema: api.components[name]!.schema,
    builder: builder,
  );
  return CatalogImplementation(
    id: api.id,
    components: [
      implement('Income', (c, n, p, b) => IncomeCard(props: p)),
      implement('Plan', (c, n, p, b) => PlanCard(props: p)),
      implement('TaskProposal', (c, n, p, b) => TaskProposalCard(props: p)),
      implement('ScenePicker', (c, n, p, b) => ScenePickerCard(props: p)),
      implement('IntakeJobs', (c, n, p, b) => IntakeJobsCard(props: p)),
      implement('IntakePlace', (c, n, p, b) => IntakePlaceCard(props: p)),
      implement('IntakeTime', (c, n, p, b) => IntakeTimeCard(props: p)),
      implement('IntakeReview', (c, n, p, b) => IntakeReviewCard(props: p)),
      implement('IntakeOptions', (c, n, p, b) => IntakeOptionsCard(props: p)),
      implement('TaskBundle', (c, n, p, b) => TaskBundleCard(props: p)),
      implement('SingleTask', (c, n, p, b) => SingleTaskCard(props: p)),
      implement('NoMatch', (c, n, p, b) => NoMatchCard(props: p)),
      implement('FulfillStep', (c, n, p, b) => FulfillStepCard(props: p)),
      implement('HourlyPolicy', (c, n, p, b) => HourlyPolicyCard(props: p)),
      implement('TaskSchedule', (c, n, p, b) => TaskScheduleCard(props: p)),
      implement('PaidReceipt', (c, n, p, b) => PaidReceiptCard(props: p)),
      implement('CreditGain', (c, n, p, b) => CreditGainCard(props: p)),
      for (final name in scriptedViews)
        implement(name, (c, n, p, b) => const SizedBox.shrink()),
    ],
    schemaId: api.schemaId,
    title: api.title,
    description: api.description,
    protocolVersion: api.protocolVersion,
    instructions: api.instructions,
    definitions: api.definitions,
  );
}

/// 原设计稿's `.app-card`: white, 20px corners, 16px padding.
class SkillCardFrame extends StatelessWidget {
  const SkillCardFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(rpx(30)),
    decoration: BoxDecoration(
      color: Pa.card,
      borderRadius: BorderRadius.circular(rpx(38)),
    ),
    child: child,
  );
}

VoidCallback? _tap(BuildContext context, NodeAction? action) =>
    action == null || CardScope.maybeBusy(context)
    ? null
    : () => unawaited(action());

/// `.skill-card-link`: a 32px row under a divider in the primary colour.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.text, this.onTap});
  final String text;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(top: rpx(22)),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Pa.divider)),
    ),
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          alignment: Alignment.centerLeft,
          child: Text(
            '$text ›',
            style: TextStyle(
              color: Pa.primary,
              fontSize: rpx(26),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Divided extends StatelessWidget {
  const _Divided({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(top: rpx(22)),
    padding: EdgeInsets.only(top: rpx(14)),
    width: double.infinity,
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Pa.divider)),
    ),
    child: child,
  );
}

final _label = TextStyle(fontSize: rpx(20), color: Pa.muted, height: 18 / 11);
final _mini = TextStyle(fontSize: rpx(18), color: Pa.muted, height: 18 / 10);
final _body = TextStyle(
  fontSize: rpx(26),
  color: Pa.text,
  fontWeight: FontWeight.w600,
  height: 22 / 14,
);

/// 收入概览卡（IncomeSkillCard.vue）。
class IncomeCard extends StatelessWidget {
  const IncomeCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final primary = props.value('primary');
    final p = primary is Map ? primary : const <Object?, Object?>{};
    final cta = props.string('cta');
    return SkillCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                props.string('statusText') ?? '',
                style: TextStyle(
                  fontSize: rpx(32),
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
              SizedBox(width: rpx(14)),
              Text(props.string('period') ?? '', style: _mini),
            ],
          ),
          _Divided(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p['label'] ?? ''}', style: _label),
                Text(
                  '${p['amount'] ?? ''}',
                  style: TextStyle(
                    fontFamily: paNumberFont,
                    fontFamilyFallback: paNumberFallback,
                    fontSize: rpx(48),
                    fontWeight: FontWeight.w700,
                    color: Pa.primary,
                  ),
                ),
                if (p['note'] case final String note) Text(note, style: _mini),
              ],
            ),
          ),
          _Divided(
            child: Wrap(
              spacing: rpx(74),
              children: [
                for (final row in props.list('rows'))
                  if (row is Map)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('${row['label']}', style: _label),
                        SizedBox(width: rpx(14)),
                        Text('${row['value']}', style: _body),
                      ],
                    ),
              ],
            ),
          ),
          if (cta != null)
            _LinkRow(text: cta, onTap: _tap(context, props.action('open'))),
        ],
      ),
    );
  }
}

/// 后续安排卡（PlanSkillCard.vue）。
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    Map<Object?, Object?> map(String key) => switch (props.value(key)) {
      final Map<Object?, Object?> m => m,
      _ => const {},
    };
    final confirmed = map('confirmed');
    final item = map('item');
    final locked = map('locked');
    final cta = props.string('cta');
    return SkillCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                props.string('statusText') ?? '',
                style: TextStyle(
                  fontSize: rpx(30),
                  fontWeight: FontWeight.w700,
                  color: Pa.text,
                ),
              ),
              SizedBox(width: rpx(14)),
              Text(props.string('period') ?? '', style: _mini),
            ],
          ),
          _Divided(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('已确认 ${confirmed['count'] ?? 0} 项 · 预计服务费', style: _label),
                Text(
                  '${confirmed['amount'] ?? ''}',
                  style: TextStyle(
                    fontFamily: paNumberFont,
                    fontFamilyFallback: paNumberFallback,
                    fontSize: rpx(42),
                    fontWeight: FontWeight.w700,
                    color: Pa.primary,
                  ),
                ),
              ],
            ),
          ),
          _Divided(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${item['title'] ?? ''}', style: _body),
                if (item['time'] case final String time)
                  Text(time, style: _label),
              ],
            ),
          ),
          if (locked['count'] case final num count when count > 0)
            Container(
              width: double.infinity,
              margin: EdgeInsets.only(top: rpx(22)),
              padding: EdgeInsets.all(rpx(22)),
              decoration: BoxDecoration(
                color: Pa.surface,
                borderRadius: BorderRadius.circular(rpx(22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('待解锁 $count 项', style: _body)),
                      Text('预计 ${locked['amount'] ?? ''}', style: _body),
                    ],
                  ),
                  if (locked['note'] case final String note)
                    Text(note, style: _mini),
                ],
              ),
            ),
          if (cta != null)
            _LinkRow(text: cta, onTap: _tap(context, props.action('open'))),
        ],
      ),
    );
  }
}

/// 后台找活提案卡（RunProposalCard.vue）。
class TaskProposalCard extends StatelessWidget {
  const TaskProposalCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final total = props.string('total');
    final status = props.string('statusText');
    return SkillCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  props.string('title') ?? '',
                  style: TextStyle(
                    fontSize: rpx(30),
                    fontWeight: FontWeight.w700,
                    color: Pa.text,
                  ),
                ),
              ),
              Text(status ?? '待你确认', style: _label),
            ],
          ),
          _Divided(
            child: Column(
              children: [
                for (final item in props.list('items'))
                  if (item is Map)
                    Padding(
                      padding: EdgeInsets.only(bottom: rpx(14)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${item['title']}', style: _body),
                                Text('${item['time']}', style: _label),
                              ],
                            ),
                          ),
                          Text('${item['pay']}', style: _body),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          if (total != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text('预计服务费合计', style: _label)),
                Text(
                  total,
                  style: TextStyle(
                    fontFamily: paNumberFont,
                    fontFamilyFallback: paNumberFallback,
                    fontSize: rpx(38),
                    fontWeight: FontWeight.w700,
                    color: Pa.primary,
                  ),
                ),
              ],
            ),
          if (status == null) ...[
            Padding(
              padding: EdgeInsets.only(top: rpx(14)),
              child: Text('确认后才会替你接下，接单后请按时履约。', style: _mini),
            ),
            Padding(
              padding: EdgeInsets.only(top: rpx(22)),
              child: Row(
                children: [
                  OutlinedButton(
                    onPressed: _tap(context, props.action('cancel')),
                    child: const Text('先不要'),
                  ),
                  SizedBox(width: rpx(14)),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Pa.primary,
                      ),
                      onPressed: _tap(context, props.action('confirm')),
                      child: const Text('确认这组安排'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 演示场景切换卡（ScenePickerCard.vue）。
class ScenePickerCard extends StatelessWidget {
  const ScenePickerCard({super.key, required this.props});
  final ComponentProps props;

  @override
  Widget build(BuildContext context) {
    final current = props.string('current');
    Widget tag(Map<Object?, Object?> t, {bool root = false}) {
      final on = current == t['key'];
      final action = t['action'];
      return Semantics(
        button: true,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: action is NodeAction ? _tap(context, action) : null,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: rpx(18),
              vertical: rpx(12),
            ),
            decoration: BoxDecoration(
              color: on ? Pa.primary1 : const Color(0xfff5f5f5),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? Pa.primary : Colors.transparent),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${t['no']} ',
                    style: TextStyle(color: on ? Pa.primary : Pa.muted),
                  ),
                  TextSpan(text: '${t['name']}'),
                ],
              ),
              style: TextStyle(
                fontSize: root ? 14 : 13,
                fontWeight: root ? FontWeight.w600 : FontWeight.w400,
                color: on ? Pa.primary : Pa.text,
                height: 1.4,
              ),
            ),
          ),
        ),
      );
    }

    final reset = props.action('resetAction');
    return SkillCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            props.string('title') ?? '切换场景',
            style: TextStyle(
              fontSize: rpx(30),
              fontWeight: FontWeight.w700,
              color: Pa.text,
            ),
          ),
          for (final group in props.list('groups'))
            if (group is Map)
              Padding(
                padding: EdgeInsets.only(top: rpx(22)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (group['self'] == true)
                      tag(group, root: true)
                    else
                      Text(
                        '${group['name']}',
                        style: TextStyle(
                          fontSize: rpx(20),
                          fontWeight: FontWeight.w600,
                          color: Pa.muted,
                        ),
                      ),
                    if (group['children'] case final List<Object?> children
                        when children.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: rpx(14), left: rpx(22)),
                        child: Wrap(
                          spacing: rpx(14),
                          runSpacing: 8,
                          children: [
                            for (final child in children)
                              if (child is Map) tag(child),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          if (reset != null)
            Padding(
              padding: EdgeInsets.only(top: rpx(26)),
              child: SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _tap(context, reset),
                  style: TextButton.styleFrom(
                    backgroundColor: Pa.ink,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: rpx(22)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(rpx(20)),
                    ),
                    textStyle: TextStyle(
                      fontSize: rpx(26),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('按当前时间重置订单'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 兜底卡（FallbackCard.vue）：未登记的组件或版本过新时，按服务端给的 fallback 显示。
class FallbackCard extends StatelessWidget {
  const FallbackCard({super.key, required this.fallback, this.onCta});
  final Map<String, Object?> fallback;
  final ValueChanged<String>? onCta;

  @override
  Widget build(BuildContext context) {
    final cta = fallback['cta'] as String?;
    return SkillCardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fallback['title'] as String? ?? '',
            style: TextStyle(
              fontSize: rpx(30),
              fontWeight: FontWeight.w700,
              color: Pa.text,
            ),
          ),
          for (final line in fallback['lines'] as List? ?? const [])
            Padding(
              padding: EdgeInsets.only(top: rpx(8)),
              child: Text('$line', style: _label),
            ),
          if (cta != null)
            _LinkRow(
              text: cta,
              onTap: onCta == null ? null : () => onCta!(cta),
            ),
        ],
      ),
    );
  }
}
