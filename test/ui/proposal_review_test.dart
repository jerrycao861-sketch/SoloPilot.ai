import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zhuanqiandazi/domain/models/conversation.dart';
import 'package:zhuanqiandazi/ui/features/conversation/views/cards/card_style.dart';
import 'package:zhuanqiandazi/ui/features/conversation/views/cards/pa_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CatalogImplementation catalog;
  setUpAll(() async => catalog = await loadPaCatalog(rootBundle));

  /// Renders one ProposalReview surface built exactly as Agent 服务 sends it.
  Future<(MessageProcessor<ComponentImplementation>, List<A2uiRendererAction>)>
  render(WidgetTester tester, Map<String, Object?> root) async {
    final actions = <A2uiRendererAction>[];
    final processor = MessageProcessor<ComponentImplementation>(
      catalogs: [catalog],
      onAction: actions.add,
    );
    processor.processMessages({
      'version': '1.0',
      'createSurface': {
        'surfaceId': 'proposal.review',
        'catalogId': 'pa/delegation/v1',
        'components': [root],
        'dataModel': <String, Object?>{},
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardScope(
            busy: false,
            search: (_) async => (nearby: false, places: const <Place>[]),
            child: A2uiSurface(
              surface: processor.model.getSurface('proposal.review')!,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (processor, actions);
  }

  Map<String, Object?> proposal({
    Object? lines = const ['日期：2026-12-01', '时段：14:00–18:00'],
    String kind = 'dispatch.slots',
    String state = 'open',
    bool labels = true,
    bool actions = true,
  }) => {
    'id': 'root',
    'component': 'ProposalReview',
    'proposalId': 'abc123',
    'kind': kind,
    'title': '更新可接时段',
    'lines': lines,
    if (labels) 'confirmLabel': '确认保存',
    if (labels) 'cancelLabel': '先不改',
    'state': state,
    if (actions)
      'confirm': {
        'event': {
          'name': 'acceptProposal',
          'context': {'proposalId': 'abc123'},
          'userMessage': '确认保存',
        },
      },
    if (actions)
      'cancel': {
        'event': {
          'name': 'declineProposal',
          'context': {'proposalId': 'abc123'},
          'userMessage': '先不改',
        },
      },
  };

  testWidgets('the card shows the proposal and dispatches confirm and cancel', (
    tester,
  ) async {
    final (_, actions) = await render(tester, proposal());

    expect(find.text('更新可接时段'), findsOneWidget);
    expect(find.text('日期：2026-12-01'), findsOneWidget);
    expect(find.text('时段：14:00–18:00'), findsOneWidget);
    expect(find.widgetWithText(PaButton, '确认保存'), findsOneWidget);
    expect(find.widgetWithText(PaButton, '先不改'), findsOneWidget);

    await tester.tap(find.widgetWithText(PaButton, '确认保存'));
    await tester.pumpAndSettle();
    expect(actions, hasLength(1));
    final confirm = actions.single;
    expect(confirm.name, 'acceptProposal');
    expect(confirm.surfaceId, 'proposal.review');
    expect(confirm.sourceComponentId, 'root');
    expect(confirm.context, {'proposalId': 'abc123'});
    expect(confirm.userMessage, '确认保存');

    await tester.tap(find.widgetWithText(PaButton, '先不改'));
    await tester.pumpAndSettle();
    expect(actions, hasLength(2));
    final cancel = actions.last;
    expect(cancel.name, 'declineProposal');
    expect(cancel.context, {'proposalId': 'abc123'});
    expect(cancel.userMessage, '先不改');
  });

  testWidgets('a handled proposal keeps its content but renders no buttons', (
    tester,
  ) async {
    // Exactly what Agent 服务's cards.retired keeps: no action fields or labels.
    final (_, actions) = await render(tester, {
      'id': 'root',
      'component': 'ProposalReview',
      'proposalId': 'abc123',
      'kind': 'dispatch.slots',
      'title': '更新可接时段',
      'lines': ['日期：2026-12-01', '时段：14:00–18:00'],
      'state': 'history',
      'futureField': 'ignored',
    });

    expect(find.text('更新可接时段'), findsOneWidget);
    expect(find.text('日期：2026-12-01'), findsOneWidget);
    expect(find.text('时段：14:00–18:00'), findsOneWidget);
    expect(find.byType(PaButton), findsNothing);
    expect(find.text('确认保存'), findsNothing);
    expect(find.text('先不改'), findsNothing);
    expect(actions, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an open proposal without lines or labels and with an unknown kind still '
      'renders with default labels', (tester) async {
    final (processor, actions) = await render(tester, {
      ...proposal(lines: const [], labels: false),
      'kind': 'dispatch.unknown',
      'futureField': 'ignored',
    });

    expect(processor.model.getSurface('proposal.review'), isNotNull);
    expect(find.text('更新可接时段'), findsOneWidget);
    // No lines: nothing to bullet, but the card and both buttons still render.
    expect(find.byType(PaButton), findsNWidgets(2));
    expect(find.widgetWithText(PaButton, '确认保存'), findsOneWidget);
    expect(find.widgetWithText(PaButton, '先不改'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(PaButton, '确认保存'));
    await tester.pumpAndSettle();
    expect(actions.single.name, 'acceptProposal');
    expect(actions.single.context, {'proposalId': 'abc123'});
  });

  testWidgets('both buttons wait while a turn is running', (tester) async {
    final processor = MessageProcessor<ComponentImplementation>(
      catalogs: [catalog],
    );
    processor.processMessages({
      'version': '1.0',
      'createSurface': {
        'surfaceId': 'proposal.review',
        'catalogId': 'pa/delegation/v1',
        'components': [proposal()],
        'dataModel': <String, Object?>{},
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardScope(
            busy: true,
            search: (_) async => (nearby: false, places: const <Place>[]),
            child: A2uiSurface(
              surface: processor.model.getSurface('proposal.review')!,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<PaButton>(find.widgetWithText(PaButton, '确认保存')).onPressed,
      isNull,
    );
    expect(
      tester.widget<PaButton>(find.widgetWithText(PaButton, '先不改')).onPressed,
      isNull,
    );
  });
}
