import 'dart:async';

import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/rpx.dart';
import '../../../../../domain/models/availability.dart';
import '../../../../../domain/models/conversation.dart';
import 'card_style.dart';
import 'daily_brief.dart';
import 'depart_card.dart';
import 'first_task_bundle.dart';
import 'fulfill_card.dart';
import 'income_card.dart';
import 'job_pick.dart';
import 'notice_cards.dart';
import 'place_pick.dart';
import 'proposal_review.dart';
import 'time_pick.dart';
import 'work_review.dart';
import 'weekly_time_sheet.dart';

/// The same document Agent 服务 validates its cards against.
const catalogAsset = 'assets/a2ui/pa-delegation-catalog-v1.json';

/// The action fields the catalog marks required on ProposalReview, and that
/// Agent 服务's `cards.retired` drops from a handled or replaced proposal.
const _proposalActionFields = {
  'confirm',
  'cancel',
  'confirmLabel',
  'cancelLabel',
};

Map<String, Object?> _acceptRetiredProposals(Map<String, Object?> document) {
  if (document['components'] case final Map<String, Object?> components) {
    if (components['ProposalReview'] case final Map<String, Object?> proposal) {
      if (proposal['required'] case final List<Object?> required) {
        required.removeWhere(_proposalActionFields.contains);
      }
    }
  }
  return document;
}

Future<CatalogImplementation> loadPaCatalog(AssetBundle bundle) async {
  final api = Catalog.fromJson(
    _acceptRetiredProposals(
      jsonDecode(await bundle.loadString(catalogAsset)) as Map<String, Object?>,
    ),
  );
  ComponentImplementation implement(
    String name,
    ComponentWidgetBuilder builder, {
    bool editable = true,
  }) => ComponentImplementation(
    name: name,
    schema: api.components[name]!.schema,
    builder: (context, node, props, child) {
      final card = builder(context, node, props, child);
      if (!editable) return card;
      final editableFields =
          props.boolean('confirmed') == true ||
          const {'open', 'handed'}.contains(props.string('state'));
      if (!editableFields || name == 'WorkReview') return card;
      return _withEditActions(
        card,
        props,
        enabled: !CardScope.of(context).busy,
      );
    },
  );
  return CatalogImplementation(
    id: api.id,
    components: [
      implement('JobPick', _jobPick),
      implement('PlacePick', _placePick),
      implement('TimePick', _timePick),
      implement('WorkReview', _workReview),
      implement('DailyBrief', _dailyBrief),
      implement('FirstTaskBundle', _firstTaskBundle, editable: false),
      implement('DepartCard', _departCard, editable: false),
      implement('FulfillCard', _fulfillCard, editable: false),
      implement('IncomeCard', _incomeCard, editable: false),
      // 确认卡没有就地编辑：服务端已经给出唯一两种操作（确认/取消）。
      implement('ProposalReview', _proposalReview, editable: false),
      // 实名 / 定位提醒（含找活实名认证卡）。
      implement('VerifyCard', (c, n, p, b) => VerifyCard(props: p)),
      implement('SystemNotice', (c, n, p, b) => SystemNoticeCard(props: p)),
    ],
    schemaId: api.schemaId,
    title: api.title,
    description: api.description,
    protocolVersion: api.protocolVersion,
    instructions: api.instructions,
    definitions: api.definitions,
  );
}

/// 打开履约详情：卡片只把事实交给外壳，导航由 App 决定（复用现有履约详情页）。
typedef OpenFulfillDetail = void Function(
  BuildContext context,
  Map<String, Object?> data,
);

/// What cards need from the conversation around them.
class CardScope extends InheritedWidget {
  const CardScope({
    super.key,
    required this.busy,
    required this.search,
    this.realname,
    required super.child,
    this.openFulfillDetail,
  });

  /// A turn is running; cards wait for it instead of starting another.
  final bool busy;
  final PlaceSearch search;

  /// 任务行 / 出发卡「查看详情」的落地页；为空时卡片不显示入口。
  final OpenFulfillDetail? openFulfillDetail;

  /// 读本人的实名资料（姓名、证件号）；实名卡认证通过后在卡上脱敏显示。没登录时为空。
  final Future<Map<String, dynamic>> Function()? realname;

  static CardScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardScope>()!;

  /// Whether a turn is running; false outside a conversation (a card shown on its own).
  static bool maybeBusy(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardScope>()?.busy ?? false;

  @override
  bool updateShouldNotify(CardScope oldWidget) =>
      busy != oldWidget.busy ||
      search != oldWidget.search ||
      openFulfillDetail != oldWidget.openFulfillDetail;
}

VoidCallback? _send(NodeAction? action) =>
    action == null ? null : () => unawaited(action());

Widget _jobPick(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final confirmed = props.boolean('confirmed') ?? false;
  final selected = props.writable('selected');
  return JobPick(
    options: strings(props.list('options')),
    common: props.number('common')?.toInt() ?? 0,
    selected: strings(selected?.value),
    max: props.number('max')?.toInt() ?? 3,
    confirmed: confirmed,
    enabled: !confirmed && !CardScope.of(context).busy,
    onSelect: (names) => selected?.set(names),
    onSubmit: _send(props.action('submit')),
    onWrite: _send(props.action('write')),
  );
}

Widget _placePick(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final scope = CardScope.of(context);
  final confirmed = props.boolean('confirmed') ?? false;
  final place = props.writable('place');
  final submit = props.action('submit');
  return PlacePick(
    place: switch (place?.value) {
      final Map<Object?, Object?> value => Place.fromJson(
        value.cast<String, dynamic>(),
      ),
      _ => null,
    },
    confirmed: confirmed,
    enabled: !confirmed && !scope.busy,
    search: scope.search,
    onPick: (picked) {
      place?.set(picked.toJson());
      if (submit != null) unawaited(submit());
    },
  );
}

Widget _timePick(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final confirmed = props.boolean('confirmed') ?? false;
  final availability = props.writable('availability');
  return TimePick(
    availability: Availability.fromJson(availability?.value),
    suggestions: [
      for (final entry in props.list('suggestions'))
        ?ScheduleSuggestion.fromJson(entry),
    ],
    today: props.string('today') ?? dateKey(DateTime.now()),
    confirmed: confirmed,
    enabled: !confirmed && !CardScope.of(context).busy,
    onChange: (next) => availability?.set(next.toJson()),
    onSubmit: _send(props.action('submit')),
  );
}

Widget _workReview(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final edits = <String, ({String label, VoidCallback action})>{};
  final scope = CardScope.of(context);
  final editor = props.value('editor');
  final binding = props.writable('editValue');
  for (final item in props.list('edits')) {
    if (item case {
      'field': final String field,
      'label': final String label,
      'action': final NodeAction legacy,
    }) {
      final apply = item['apply'];
      edits[field] = (
        label: label,
        action: () async {
          if (editor is! Map || apply is! NodeAction || binding == null) {
            await legacy();
            return;
          }
          final value = await (switch (field) {
            'jobs' => showJobPickSheet(
              context,
              strings(editor['jobs']),
              strings(props.list('jobs')),
              editor['max'] as int,
              strings(editor['suggestedJobs']),
            ),
            'time' => showWeeklyTimeSheet(
              context,
              Availability.fromJson(props.value('availability')),
              editor['today'] as String,
            ).then((value) => value?.toJson()),
            'place' => showMapPickSheet(
              context,
              editor['place'] is Map
                  ? Place.fromJson(
                      Map<String, dynamic>.from(editor['place'] as Map),
                    )
                  : null,
              scope.search,
            ).then((value) => value?.id),
            _ => Future<Object?>.value(),
          });
          if (value == null || !context.mounted) return;
          binding.set(value);
          await apply();
        },
      );
    }
  }
  return WorkReview(
    edits: edits,
    title: props.string('title') ?? '',
    jobs: strings(props.list('jobs')),
    place: props.string('place'),
    availability: Availability.fromJson(props.value('availability')),
    analysis: switch (props.value('analysis')) {
      final Map<Object?, Object?> analysis => analysis,
      _ => null,
    },
    state: props.string('state') ?? 'history',
    doneText: props.string('doneText'),
    savedAt: DateTime.tryParse(props.string('savedAt') ?? '')?.toLocal(),
    confirmLabel: props.string('confirmLabel'),
    adjustLabel: props.string('adjustLabel'),
    enabled: !CardScope.of(context).busy,
    onConfirm: _send(props.action('confirm')),
    onAdjust: _send(props.action('adjust')),
  );
}

Widget _withEditActions(
  Widget card,
  ComponentProps props, {
  required bool enabled,
}) {
  final edits = [
    for (final item in props.list('edits'))
      if (item case {
        'label': final String label,
        'action': final NodeAction action,
      })
        (label: label, onTap: () => unawaited(action())),
  ];

  if (edits.isEmpty) return card;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      card,
      Wrap(
        spacing: rpx(15),
        children: [
          for (final edit in edits)
            Padding(
              padding: EdgeInsets.only(top: rpx(7)),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Pa.secondary,
                  backgroundColor: Pa.card,
                  side: BorderSide(color: Pa.divider),
                  padding: EdgeInsets.symmetric(horizontal: rpx(19)),
                  minimumSize: Size(0, rpx(52)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(rpx(15)),
                  ),
                ),
                onPressed: enabled ? edit.onTap : null,
                icon: Icon(Icons.edit_outlined, size: rpx(22)),
                label: Text(edit.label, style: TextStyle(fontSize: rpx(22))),
              ),
            ),
        ],
      ),
    ],
  );
}

Widget _dailyBrief(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) => DailyBrief(
  date: props.string('date') ?? '',
  greeting: props.string('greeting') ?? '',
  statusLabel: props.string('statusLabel') ?? '',
  stats: [
    for (final item in props.list('stats'))
      if (item case {'label': final String label, 'value': final String value})
        BriefStat(
          label: label,
          value: value,
          hint: switch (item) {
            {'hint': final String hint} when hint.isNotEmpty => hint,
            _ => null,
          },
        ),
  ],
  suggestions: strings(props.list('suggestions')),
  updatedAt: props.string('updatedAt'),
);

Widget _proposalReview(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) => ProposalReview(
  title: props.string('title') ?? '',
  lines: strings(props.list('lines')),
  state: props.string('state') ?? 'open',
  confirmLabel: props.string('confirmLabel') ?? '',
  cancelLabel: props.string('cancelLabel') ?? '',
  enabled: !CardScope.of(context).busy,
  onConfirm: _send(props.action('confirm')),
  onCancel: _send(props.action('cancel')),
);

/// The brief carries no actions: everything on it is server-generated facts.

Widget _fulfillCard(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) => FulfillCard(
  title: props.string('title') ?? '',
  status: props.string('status') ?? '',
  when: props.string('when') ?? '',
  place: props.string('place') ?? '',
  amount: props.string('amount') ?? '',
  note: props.string('note'),
  orderId: props.string('orderId'),
  store: props.string('store'),
  address: props.string('address'),
  distanceKm: props.number('distanceKm')?.toDouble(),
  transitMinutes: props.number('transitMinutes')?.toInt(),
  lat: props.number('lat')?.toDouble(),
  lng: props.number('lng')?.toDouble(),
  steps: [
    for (final entry in props.list('steps'))
      if (entry is Map)
        (
          label: (entry['label'] ?? '').toString(),
          at: (entry['at'] ?? '').toString(),
          done: entry['done'] == true,
          active: entry['active'] == true,
          desc: (entry['desc'] ?? '').toString(),
          cta: entry['cta']?.toString(),
        ),
  ],
);

Widget _incomeCard(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) => IncomeCard(
  title: props.string('title') ?? '',
  period: props.string('period') ?? '',
  note: props.string('note'),
  stats: [
    for (final item in props.list('stats'))
      if (item case {'label': final String label, 'value': final String value})
        IncomeStat(
          label: label,
          value: value,
          hint: switch (item) {
            {'hint': final String hint} when hint.isNotEmpty => hint,
            _ => null,
          },
        ),
  ],
);

Widget _firstTaskBundle(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final scope = CardScope.of(context);
  final tasks = <FirstTaskItem>[];
  for (final entry in props.list('tasks')) {
    if (entry is! Map) continue;
    tasks.add(
      FirstTaskItem(
        id: '${entry['id'] ?? ''}',
        title: '${entry['title'] ?? ''}',
        store: '${entry['store'] ?? ''}',
        time: '${entry['time'] ?? ''}',
        pay: '${entry['pay'] ?? ''}',
        status: '${entry['status'] ?? ''}',
        locked: entry['locked'] == true,
        date: entry['date'] as String?,
        start: entry['start'] as String?,
        end: entry['end'] as String?,
        orderId: entry['orderId'] as String?,
      ),
    );
  }
  return FirstTaskBundle(
    title: props.string('title') ?? '',
    tasks: tasks,
    lockedCount: props.number('lockedCount')?.toInt() ?? 0,
    lockedTitle: props.string('lockedTitle') ?? '',
    promiseTitle: props.string('promiseTitle') ?? '',
    promiseLines: strings(props.list('promiseLines')),
    rulesLabel: props.string('rulesLabel') ?? '《履约规则》',
    state: props.string('state') ?? 'open',
    expiresAt: props.string('expiresAt'),
    countdownSeconds: props.number('countdownSeconds')?.toInt() ?? 0,
    confirmedLabel: props.string('confirmedLabel'),
    expiredLabel: props.string('expiredLabel'),
    confirmLabel: props.string('confirmLabel'),
    onConfirm: _send(props.action('confirm')),
    onOpenTask: scope.openFulfillDetail == null
        ? null
        : (task) => scope.openFulfillDetail!(context, {
            'kind': 'task',
            'id': task.id,
            'title': task.title,
            'store': task.store,
            'time': task.time,
            'pay': task.pay,
            'date': task.date,
            'start': task.start,
            'end': task.end,
            'orderId': task.orderId,
          }),
  );
}

Widget _departCard(
  BuildContext context,
  ComponentNode<ComponentImplementation> node,
  ComponentProps props,
  ChildWidgetBuilder buildChild,
) {
  final scope = CardScope.of(context);
  final steps = <DepartStep>[];
  for (final entry in props.list('steps')) {
    if (entry is! Map) continue;
    steps.add(
      DepartStep(
        label: '${entry['label'] ?? ''}',
        state: '${entry['state'] ?? 'future'}',
      ),
    );
  }
  final card = <String, Object?>{
    'kind': 'order',
    'orderId': props.string('orderId') ?? '',
    'title': props.string('title') ?? '',
    'date': props.string('date'),
    'start': props.string('start'),
    'end': props.string('end'),
    'pay': props.number('pay'),
    'store': props.string('store'),
    'address': props.string('address') ?? '',
    'lat': props.number('lat'),
    'lng': props.number('lng'),
    'distanceKm': props.number('distanceKm'),
    'transitMinutes': props.number('transitMinutes'),
  };
  return DepartCard(
    orderId: card['orderId']! as String,
    title: card['title']! as String,
    status: props.string('status') ?? '',
    subtitle: props.string('subtitle') ?? '',
    stage: props.string('stage') ?? 'prepare',
    steps: steps,
    noteTitle: props.string('noteTitle') ?? '',
    noteItems: strings(props.list('noteItems')),
    address: card['address']! as String,
    actionLabel: props.string('actionLabel'),
    tips: strings(props.list('tips')),
    tipSource: props.string('tipSource') ?? 'rule',
    date: card['date'] as String?,
    start: card['start'] as String?,
    end: card['end'] as String?,
    pay: (card['pay'] as num?)?.toDouble(),
    store: card['store'] as String?,
    lat: (card['lat'] as num?)?.toDouble(),
    lng: (card['lng'] as num?)?.toDouble(),
    distanceKm: (card['distanceKm'] as num?)?.toDouble(),
    transitMinutes: (card['transitMinutes'] as num?)?.toInt(),
    departHint: props.string('departHint'),
    departSub: props.string('departSub'),
    enabled: !CardScope.of(context).busy,
    onAction: _send(props.action('action')),
    onOpenDetail: scope.openFulfillDetail == null
        ? null
        : () => scope.openFulfillDetail!(context, card),
  );
}
