import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zhuanqiandazi/data/solo_llm.dart';
import 'package:zhuanqiandazi/data/solo_market.dart';
import 'package:zhuanqiandazi/data/solo_store.dart';
import 'package:zhuanqiandazi/domain/models/availability.dart';
import 'package:zhuanqiandazi/data/solo_store_storage.dart';

SoloStore fresh() {
  clearSoloStore();
  return SoloStore(restore: false, clock: () => DateTime(2026, 12, 30, 9, 30));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('P0 seed: 林小满 / 12h / 4150 + 1800 / 4 bills / 69%', () {
    final s = fresh();
    expect(s.name, '林小满');
    expect(s.role, '独立视觉 & 电商设计师');
    expect(s.credit, 100);
    expect(s.creditMax, 120);
    expect(s.monthlyGoal, 6000);
    expect(s.minHourlyRate, 200);
    expect(s.skills, ['电商详情页设计', '品牌 Logo / VI', '独立站 UI']);
    expect(s.redLines, ['无定金', '无限改稿', '撞期急单']);
    expect(s.delegatedHours, 12);
    expect(s.assignedHours, 5);
    expect(s.unassignedHours, 7);
    expect(s.sortedWeeklySlots.map((x) => x.label).toList(), [
      '周二 20:00–22:30',
      '周四 20:00–22:30',
      '周六 14:00–18:30',
      '周日 09:30–12:00',
    ]);
    expect(s.availableBalance, 4150);
    expect(s.pendingBalance, 1800);
    expect(s.expectedTotal, 5950);
    expect(s.goalProgress, 69);
    expect(s.billsCount, 4);
    expect(s.bills.map((b) => b.title).toList(), [
      '电商首页视觉改版',
      '独立站落地页 UI 设计',
      '老客季度素材维护包',
      '品牌 Logo 升级尾款',
    ]);
    expect(s.bills.map((b) => b.amount).toList(), [1600, 1550, 1000, 1800]);
    expect(s.bills.map((b) => b.status).toList(), [
      '已到账',
      '已到账',
      '已到账',
      '待结算（到期催收）',
    ]);
    expect(s.bills.last.timeLabel, '上周交付');
    expect(s.upcomingTasks.map((t) => t.title).toList(), [
      '独立站 UI 组件走查',
      '电商详情页模板整理',
    ]);
    expect(
      s.upcomingTasks.map((t) => t.start!).toList(),
      orderedEquals([...s.upcomingTasks.map((t) => t.start!)]..sort()),
    );
    expect(s.bills.length, s.billsCount);
    expect(s.learnedMemory.map((m) => m.content).toList(), [
      '独立站首屏视觉（相似匹配 88%）',
      '小红书商拍套图（匹配 82%）',
      '详情页通常含 1.5h 隐性改稿',
    ]);
    expect(s.learnedMemory.map((m) => m.category).toList(), [
      'skill',
      'skill',
      'habit',
    ]);
  });

  test(
    '本周赚了多少 / 明天什么排期 answer locally, with zero LLM or market calls',
    () async {
      final s = fresh();
      final llm = _FakeLlm([]);
      final market = _FakeMarket([]);
      s.llm = llm;
      s.market = market;
      await s.submitText('本周赚了多少');
      expect(llm.calls, isEmpty);
      expect(market.requests, isEmpty);
      expect(s.chat.last.kind, 'assistant');
      expect(s.chat.last.text, contains('本周还没有新到账'));
      expect(s.chat.last.text, contains('¥4,150.00'));
      expect(s.chat.last.text, contains('69%'));
      await s.submitText('明天什么排期');
      expect(llm.calls, isEmpty);
      expect(market.requests, isEmpty);
      expect(s.chat.last.text, contains('明天（12 月 31 日）'));
      expect(s.chat.last.text, contains('独立站 UI 组件走查'));
      expect(s.chat.last.text, contains('20:00–22:30'));
    },
  );

  test(
    'memoryAdd from a reply is deduped, hinted under the message and undoable',
    () async {
      final s = fresh();
      final llm = _FakeLlm([
        SoloLlmReply(
          '记下了，后面排期会避开这种急单。',
          memoryAdd: {'category': 'avoid', 'content': '周五晚不接急单'},
        ),
        SoloLlmReply(
          '这个已经记住了。',
          memoryAdd: {'category': 'avoid', 'content': '周五晚不接急单'},
        ),
      ]);
      s.llm = llm;
      await s.submitText('我最近刚学了 Figma 原型，周五晚上太累不想接急单');
      expect(s.learnedMemory.length, 4);
      expect(s.learnedMemory.last.category, 'avoid');
      expect(s.learnedMemory.last.content, '周五晚不接急单');
      final firstReply = s.chat.lastWhere(
        (m) => m.kind == 'assistant' && m.data['memoryAdded'] != null,
      );
      expect((firstReply.data['memoryAdded'] as Map)['content'], '周五晚不接急单');
      expect(llm.contexts.first['learnedMemory'], hasLength(3));
      final sentHistory = llm.calls.first;
      expect(sentHistory.last['role'], 'user');
      final encodedAssistant = [
        for (final item in sentHistory)
          if (item['role'] == 'assistant')
            jsonDecode(item['content']!) as Map<String, dynamic>,
      ];
      expect(encodedAssistant, isNotEmpty);
      expect(encodedAssistant.first['reply'], isA<String>());
      expect(encodedAssistant.first['card'], isNull);

      await s.submitText('以后别给我排周五晚上的急单');
      expect(s.learnedMemory.length, 4, reason: 'same content is deduped');
      expect(llm.contexts.last['learnedMemory'], hasLength(4));
      final secondReply = s.chat.lastWhere(
        (m) => m.kind == 'assistant' && m.data['memoryAdded'] != null,
      );
      expect(s.undoMemoryAdded(secondReply.id), isTrue);
      expect(s.learnedMemory.length, 3);
      expect(secondReply.data.containsKey('memoryAdded'), isFalse);
      expect(secondReply.data['memoryUndone'], isTrue);

      final restored = SoloStore(restore: true);
      expect(
        restored.learnedMemory.any((m) => m.content == '周五晚不接急单'),
        isFalse,
      );
    },
  );

  test('cited sources attach to the assistant reply and persist; cleanup via × works', () async {
    final s = fresh();
    s.llm = _FakeLlm([
      SoloLlmReply(
        '按页报价大致在 ¥100–¥3000 [1][2]，先按你的底线折算。',
        sources: [
          {'index': 1, 'title': '来源一', 'url': 'https://example.com/a'},
          {'index': 2, 'title': '来源二', 'url': 'https://example.com/b'},
          {'index': 3, 'title': '未被引用', 'url': 'https://example.com/c'},
        ],
        search: {'query': '小红书 详情页 报价 2026', 'category': 'market'},
      ),
    ]);
    await s.submitText('最近小红书详情页一般报价多少');
    final reply = s.chat.last;
    expect(reply.kind, 'assistant');
    final sources = (reply.data['sources'] as List)
        .cast<Map<String, dynamic>>();
    expect(sources.map((x) => x['index']).toList(), [1, 2]);
    expect(sources.map((x) => x['title']).toList(), ['来源一', '来源二']);
    expect((reply.data['search'] as Map)['category'], 'market');

    final restored = SoloStore(restore: true);
    expect((restored.chat.last.data['sources'] as List), hasLength(2));

    expect(s.removeLearnedMemory('mem-skill-1'), isTrue);
    expect(s.learnedMemory.any((m) => m.id == 'mem-skill-1'), isFalse);
    expect(
      s.forgottenMemories,
      isEmpty,
      reason: 'seed examples are not AI-learned',
    );
    expect(s.removeLearnedMemory('mem-skill-1'), isFalse);
  });

  test(
    '暂不安排 keeps chips in place; confirmation comes after reason or skip',
    () async {
      final s = fresh();
      await s.submitText(
        '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？',
      );
      final card = s.chat.last;
      final countBeforeDismiss = s.chat.length;
      expect(s.dismissOpportunity(card.id), isTrue);
      expect(card.data['state'], 'dismissed');
      expect(card.data['dismissPending'], isTrue);
      expect(s.chat.length, countBeforeDismiss, reason: 'no bubble yet');
      expect(s.chat.last.id, card.id, reason: 'card and chips stay put');
      expect(s.learnedMemory.length, 3);
      expect(s.addDismissReason(card.id, '改稿太多'), isTrue);
      expect(card.data['dismissPending'], isFalse);
      expect(s.chat.last.kind, 'assistant');
      expect(s.chat.last.text, contains('好，这单先不安排'));
      expect(s.learnedMemory.length, 4);
      expect(
        s.learnedMemory.any(
          (m) => m.category == 'avoid' && m.content == '改稿太多',
        ),
        isTrue,
      );
      expect(card.data['dismissReason'], '改稿太多');
      expect(s.addDismissReason(card.id, '改稿太多'), isFalse);
      final countAfterConfirm = s.chat.length;
      expect(s.addDismissReason(card.id, '时段不合适'), isTrue);
      expect(
        s.chat.length,
        countAfterConfirm,
        reason: 'changing reason adds no extra bubble',
      );
      expect(s.learnedMemory.length, 4);
      expect(
        s.learnedMemory.any(
          (m) => m.category == 'avoid' && m.content == '改稿太多',
        ),
        isFalse,
      );
      final avoidId = '${card.data['dismissMemoryId']}';
      expect(s.removeLearnedMemory(avoidId), isTrue);
      expect(card.data['dismissReason'], isNull);
      expect(s.learnedMemory.length, 3);
      expect(s.llm, isNull, reason: 'all of this stays local, no LLM needed');
    },
  );

  test('skip or next message confirms a pending dismissal once', () async {
    final s = fresh();
    await s.submitText(
      '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？',
    );
    final card = s.chat.last;
    expect(s.dismissOpportunity(card.id), isTrue);
    expect(s.skipDismissReason(card.id), isTrue);
    expect(card.data['dismissPending'], isFalse);
    expect(s.chat.last.text, contains('好，这单先不安排'));
    expect(s.learnedMemory.length, 3);
    expect(s.skipDismissReason(card.id), isFalse);

    await s.submitText(
      '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？',
    );
    final second = s.chat.last;
    expect(s.dismissOpportunity(second.id), isTrue);
    await s.submitText('看看本周排期');
    expect(second.data['dismissPending'], isFalse);
    expect(
      s.chat.where((m) => m.text == '好，这单先不安排，你的原排期保持不变。'),
      hasLength(2),
      reason: 'one confirmation for the first skip, one auto-confirm for the pending dismissal',
    );
    expect(s.chat.last.text, contains('每周可接'));
  });

  test(
    'free quote 1000 / 8h / 6 rounds is a detail-page guardrail at ¥125/h',
    () async {
      final s = fresh();
      await s.submitText('有个客户给 1000 块做详情页，要求改 6 轮，一共 8 小时，接吗？');
      final card = s.chat.last;
      expect(card.kind, 'guardrail');
      expect(card.data['price'], 1000);
      expect(card.data['totalHours'], 8);
      expect(card.data['hourlyRate'], 125);
      expect(card.data['minRate'], 200);
      expect(card.data['dynamic'], isTrue);
      expect('${card.data['quoteTitle']}', contains('详情页'));
      expect('${card.data['quoteTitle']}', isNot(contains('海报')));
      expect('${card.data['requestedLabel']}', contains('8h'));
      expect('${card.data['requestedLabel']}', contains('6 轮改稿'));
      expect('${card.data['requestedLabel']}', isNot(contains('周六')));
      final reasons = (card.data['reasons'] as List).cast<String>();
      expect(reasons.join(' '), contains('¥125/h'));
      expect(reasons.join(' '), contains('8h'));
      expect(reasons.join(' '), isNot(contains('海报')));
      expect(s.chat[s.chat.length - 2].text, contains('¥125/h'));
      expect(s.llm, isNull);
    },
  );

  test(
    'free quote above the live minimum renders a dynamic opportunity card',
    () async {
      final s = fresh();
      await s.submitText('客户给 1600 块做详情页，一共 4 小时，改 2 轮，接吗？');
      final card = s.chat.last;
      expect(card.kind, 'opportunity');
      expect(card.data['price'], 1600);
      expect(card.data['totalHours'], 4);
      expect(card.data['hourlyRate'], 400);
      expect(card.data['taskTitle'], '电商详情页改版');
      expect(card.data['dynamic'], isTrue);
      expect(card.data['revisions'], 2);
      expect(s.chat[s.chat.length - 2].text, contains('¥400/h'));
    },
  );

  test('only exact demo sentences use fixed demo cards; look-alike input goes to LLM', () async {
    final s = fresh();
    final llm = _FakeLlm([
      SoloLlmReply('先别急，告诉我这单的报价、预计工时和交期，我帮你算。'),
      SoloLlmReply('这单缺总工时，我先帮你按报价拆一下。'),
    ]);
    s.llm = llm;
    await s.submitText('周六下午 3 点一个 600 元加急海报单，帮我排进日程');
    expect(llm.calls, hasLength(1));
    expect(s.chat.any((m) => m.kind == 'guardrail'), isFalse);
    await s.submitText('客户找我做详情页改版，报价 1200 元');
    expect(llm.calls, hasLength(2));
    expect(s.chat.any((m) => m.kind == 'opportunity'), isFalse);
  });

  test('compound income + arrears question answers both and shows the arrears card', () async {
    final s = fresh();
    final llm = _FakeLlm([]);
    s.llm = llm;
    await s.submitText('本月赚了多少，还有哪笔尾款没收？');
    expect(llm.calls, isEmpty);
    final card = s.chat.last;
    expect(card.kind, 'arrears');
    final summary = s.chat[s.chat.length - 2].text;
    expect(summary, contains('¥4,150.00'));
    expect(summary, contains('69%'));
    expect(summary, contains('¥1,800.00'));
    expect(summary, contains('品牌 Logo 升级项目'));
    expect(card.data['taskId'], 'task-logo-tail');
  });

  test('deleting an AI memory feeds forgottenMemories; history echo is blocked and re-declaration clears it', () async {
    final s = fresh();
    final llm = _FakeLlm([
      SoloLlmReply(
        '记下了，你会用 AI 做商拍图。',
        memoryAdd: {'category': 'skill', 'content': '会用 AI 做商拍图'},
      ),
      SoloLlmReply(
        '我只按你现在说的来。',
        memoryAdd: {'category': 'skill', 'content': '会用 AI 做商拍图'},
      ),
      SoloLlmReply(
        '好，重新记下。',
        memoryAdd: {'category': 'skill', 'content': '会用 AI 做商拍图'},
      ),
    ]);
    s.llm = llm;
    await s.submitText('记住：我会用 AI 做商拍图');
    final memory = s.learnedMemory.last;
    expect(memory.content, '会用 AI 做商拍图');
    expect(memory.source, 'ai');
    expect(s.removeLearnedMemory(memory.id), isTrue);
    expect(s.forgottenMemories, ['会用 AI 做商拍图']);
    expect(s.llmContext['forgottenMemories'], ['会用 AI 做商拍图']);

    await s.submitText('你现在帮我盯哪些拓展方向？');
    expect(
      s.learnedMemory.any((m) => m.content == '会用 AI 做商拍图'),
      isFalse,
      reason: 'a model echo sourced from old history must not resurrect it',
    );
    expect(s.forgottenMemories, contains('会用 AI 做商拍图'));
    expect(llm.contexts.last['forgottenMemories'], contains('会用 AI 做商拍图'));

    await s.submitText('我其实会用 AI 做商拍图，帮我记一下');
    expect(s.learnedMemory.any((m) => m.content == '会用 AI 做商拍图'), isTrue);
    expect(s.forgottenMemories, isEmpty);
  });

  test(
    'forgottenMemories keeps only the latest 10 deleted AI memories',
    () async {
      final s = fresh();
      s.llm = _FakeLlm([
        for (var i = 0; i < 11; i++)
          SoloLlmReply(
            '记下了。',
            memoryAdd: {'category': 'habit', 'content': '习惯偏好$i'},
          ),
      ]);
      for (var i = 0; i < 11; i++) {
        await s.submitText('记一下，我的偏好是 $i');
        final memory = s.learnedMemory.lastWhere((m) => m.content == '习惯偏好$i');
        expect(s.removeLearnedMemory(memory.id), isTrue);
      }
      expect(s.forgottenMemories, hasLength(10));
      expect(s.forgottenMemories.first, '习惯偏好1');
      expect(s.forgottenMemories.last, '习惯偏好10');
    },
  );

  test('salvageReplyText recovers truncated JSON reply text', () {
    expect(salvageReplyText('{"reply":"第一行\\n第二行，还没说完'), '第一行\n第二行，还没说完');
    expect(salvageReplyText('没有 JSON 的普通文本'), isEmpty);
    expect(salvageReplyText('{"reply":"报价约 ¥125/h［1］，"'), '报价约 ¥125/h[1]，');
  });

  test('onboarding time phrases map to the common weekly slots', () {
    List<int> days(String text) =>
        onboardingSlotsForText(text).map((s) => s.weekday).toList();
    expect(days('周末下午和周二周四晚上'), [
      DateTime.tuesday,
      DateTime.thursday,
      DateTime.saturday,
    ]);
    expect(
      onboardingSlotsForText('周末下午和周二周四晚上')
          .map((s) => s.hours)
          .fold(0.0, (a, b) => a + b),
      9.5,
    );
    expect(days('周末'), [DateTime.saturday, DateTime.sunday]);
    expect(days('周六下午'), [DateTime.saturday]);
    expect(days('工作日晚上'), [DateTime.tuesday, DateTime.thursday]);
    expect(days('周二四晚上'), [DateTime.tuesday, DateTime.thursday]);
    expect(days('周日上午'), [DateTime.sunday]);
    expect(days('随便吧'), isEmpty);
  });

  test('chat onboardingPatch fills skills/rate/rules, focuses time step, then completes on timeText', () async {
    final s = fresh();
    final llm = _FakeLlm([
      SoloLlmReply(
        '已帮你填好技能和底线 250，无定金也记下了。再补一下可接时间就行，可以直接点卡片或继续跟我说。',
        onboardingPatch: {
          'skills': ['电商详情页设计', 'Figma 原型'],
          'minHourlyRate': 250,
          'rejectRules': ['无定金'],
          'complete': false,
        },
      ),
      SoloLlmReply(
        '好了，经营底盘齐了，以后每单都按这套底线和时段帮你把关。',
        onboardingPatch: {'timeText': '周末下午、周二周四晚上', 'complete': true},
      ),
    ]);
    s.llm = llm;
    await s.submitText('我擅长电商详情页和 Figma 原型，低于 250 不接，无定金也不接');
    expect(s.onboarded, isFalse);
    expect(s.skills, ['电商详情页设计', 'Figma 原型']);
    expect(s.minHourlyRate, 250);
    expect(s.redLines, ['无定金']);
    expect(s.onboardingFilled, containsAll(['skills', 'rate', 'reds']));
    expect(s.onboardingFilled.contains('time'), isFalse);
    expect(s.onboardingStep, 1);
    expect(s.onboardingPatchRevision, 1);
    final reply1 = s.chat.lastWhere((m) => m.kind == 'assistant');
    expect(reply1.data['onboardingPatch'], isA<Map<String, dynamic>>());
    expect(llm.contexts.first['onboardingCompleted'], isFalse);
    expect((llm.contexts.first['onboarding'] as Map)['filledFields'], isEmpty);
    expect(s.llmContext['onboardingCompleted'], isFalse);
    expect(
      (s.llmContext['onboarding'] as Map)['filledFields'],
      containsAll(['skills', 'minHourlyRate', 'rejectRules']),
    );
    final midRestore = SoloStore(restore: true);
    expect(midRestore.onboarded, isFalse);
    expect(midRestore.minHourlyRate, 250);
    expect(midRestore.onboardingStep, 1);
    expect(
      midRestore.onboardingFilled,
      containsAll(['skills', 'rate', 'reds']),
    );
    expect((s.llmContext['onboarding'] as Map)['currentValues']['skills'], [
      '电商详情页设计',
      'Figma 原型',
    ]);

    await s.submitText('我周末下午和周二周四晚上有空');
    expect(s.onboarded, isTrue);
    expect(s.weeklySlots.map((sl) => sl.weekday).toList(), [
      DateTime.tuesday,
      DateTime.thursday,
      DateTime.saturday,
    ]);
    expect(s.delegatedHours, 9.5);
    expect(s.onboardingStep, 2);
    expect(s.chat.last.text, '好了，经营底盘齐了，以后每单都按这套底线和时段帮你把关。');
    expect(
      s.chat.where((m) => m.text.contains('好，心里有数了')),
      isEmpty,
      reason: 'chat completion uses the model reply as the welcome, no duplicate handoff',
    );
    expect(llm.calls, hasLength(2));
    expect(llm.contexts.last['onboardingCompleted'], isFalse);
    expect(s.llmContext['onboardingCompleted'], isTrue);
    expect(
      (s.llmContext['onboarding'] as Map)['filledFields'],
      containsAll(['skills', 'minHourlyRate', 'rejectRules', 'timeText']),
    );

    final restored = SoloStore(restore: true);
    expect(restored.onboarded, isTrue);
    expect(restored.skills, ['电商详情页设计', 'Figma 原型']);
    expect(restored.delegatedHours, 9.5);
    expect(restored.onboardingFilled, contains('time'));
  });

  test('onboarding auto-completes when the three core fields are filled even if complete flag is false', () async {
    final s = fresh();
    s.llm = _FakeLlm([
      SoloLlmReply(
        '技能和底线已填好，再补一下时间。',
        onboardingPatch: {
          'skills': ['电商详情页设计'],
          'minHourlyRate': 220,
          'complete': false,
        },
      ),
      SoloLlmReply(
        '好了，经营底盘齐了。',
        onboardingPatch: {'timeText': '工作日晚上', 'complete': false},
      ),
    ]);
    await s.submitText('我擅长电商详情页，底线 220 元');
    expect(s.onboarded, isFalse);
    expect(s.onboardingStep, 1);
    await s.submitText('工作日晚上有空');
    expect(s.onboarded, isTrue);
    expect(s.minHourlyRate, 220);
    expect(s.weeklySlots.map((sl) => sl.weekday).toList(), [
      DateTime.tuesday,
      DateTime.thursday,
    ]);
    expect(s.delegatedHours, 5);
    expect(s.chat.last.text, '好了，经营底盘齐了。');
  });

  test('unmappable onboarding time does not complete; complete=false keeps the next missing step', () async {
    final s = fresh();
    s.llm = _FakeLlm([
      SoloLlmReply(
        '时间我还没对上，卡片里再选一下。',
        onboardingPatch: {'timeText': '下个月有空', 'complete': true},
      ),
    ]);
    await s.submitText('我下个月有空');
    expect(s.onboarded, isFalse);
    expect(s.onboardingFilled.contains('time'), isFalse);
    expect(s.onboardingStep, 0);
  });

  test('script ① 机会体检 -> 确认写入周六排期 -> 日程/任务/小时同步', () async {
    final s = fresh();
    await s.submitText(
      '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？',
    );
    final card = s.chat.last;
    expect(card.kind, 'opportunity');
    expect(card.data['hourlyRate'], 267);
    expect(card.data['totalHours'], 4.5);
    expect(card.data['deltaPct'], 33);
    expect(card.data['slotLabel'], '周六 14:00–18:30');
    expect(card.data['state'], 'pending');
    expect(s.tasks.length, 7);

    expect(s.confirmOpportunity(card.id), isTrue);
    expect(card.data['state'], 'confirmed');
    expect(card.data['taskId'], isNotEmpty);
    final t = s.taskById(card.data['taskId'] as String)!;
    expect(t.title, '电商详情页改版');
    expect(t.status, taskScheduled);
    expect(t.hours, 4.5);
    expect(t.start!.weekday, DateTime.saturday);
    expect(t.start!.hour, 14);
    expect(t.end!.hour, 18);
    expect(t.end!.minute, 30);
    expect(s.delegatedHours, 12);
    expect(s.assignedHours, 9.5);
    expect(s.unassignedHours, 2.5);
    expect(s.upcomingTasks.map((x) => x.title).toList(), [
      '独立站 UI 组件走查',
      '电商详情页改版',
      '电商详情页模板整理',
    ]);
    expect(
      s.upcomingTasks.map((x) => x.start!.millisecondsSinceEpoch).toList(),
      orderedEquals(
        [...s.upcomingTasks.map((x) => x.start!.millisecondsSinceEpoch)]
          ..sort(),
      ),
    );
    expect(s.activeTasks.any((x) => x.id == t.id), isTrue);
  });

  test('script ② 护栏 2 条原因 + 拒单话术 + 不写入排期', () async {
    final s = fresh();
    await s.submitText(
      '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？',
    );
    s.confirmOpportunity(s.chat.last.id);
    final before = s.tasks.length;
    await s.submitText('顺便把周六下午 3 点一个 600 元加急海报单也塞进我排期里吧');
    final card = s.chat.last;
    expect(card.kind, 'guardrail');
    expect(card.data['hourlyRate'], 120);
    expect(card.data['totalHours'], 5);
    final reasons = (card.data['reasons'] as List).cast<String>();
    expect(reasons.length, 2);
    expect(reasons[0], contains('¥120/h'));
    expect(reasons[0], contains('¥200/h'));
    expect(reasons[1], contains('电商详情页改版'));
    expect(reasons[1], contains('撞期'));
    expect(s.tasks.length, before);
    expect(s.showGuardrailScript(card.id), isTrue);
    expect(card.data['scriptShown'], true);
    expect('${card.data['script']}', contains('¥1,000'));
    expect(s.chat.last.kind, 'assistant');
    expect(s.chat.last.text, contains('拒单话术我帮你拟好了'));
    expect(s.chat.last.text, contains('¥1,000'));
    expect(card.data['scriptShown'], true);
    expect(s.keepGuardrail(card.id), isTrue);
    expect(s.chat.last.kind, 'assistant');
    expect(s.chat.last.text, contains('原排期保持不变'));
    expect(card.data['state'], 'kept');
    expect(s.tasks.length, before);
  });

  test('script ③ 尾款 1800 + 明日 10:00 提醒 + 已设提醒', () async {
    final s = fresh();
    await s.submitText('帮我把上周那个 1800 元的 Logo 项目尾款记个催收提醒，顺便起草一段礼貌催款话术');
    final card = s.chat.last;
    expect(card.kind, 'arrears');
    expect(card.data['amount'], 1800);
    expect(card.data['taskId'], 'task-logo-tail');
    expect('${card.data['script']}', contains('¥1,800.00'));
    expect(s.reminders, isEmpty);
    expect(s.addArrearsReminder(card.id), isTrue);
    expect(s.reminders.length, 1);
    final rem = s.reminders.first;
    expect(rem.at.day, 31);
    expect(rem.at.hour, 10);
    expect(rem.title, contains('品牌 Logo 升级尾款'));
    expect(card.data['state'], 'reminded');
    expect(s.taskById('task-logo-tail')!.reminderAt, rem.at);
    expect(s.addArrearsReminder(card.id), isTrue);
    expect(s.reminders.length, 1);
  });

  test('quick prompts use live Store figures', () async {
    final s = fresh();
    await s.submitText('看看本周排期');
    expect(s.chat.last.text, contains('12 小时'));
    expect(s.chat.last.text, contains('已安排 5 小时'));
    await s.submitText('本月赚了多少');
    expect(s.chat.last.text, contains('¥4,150.00'));
    expect(s.chat.last.text, contains('¥1,800.00'));
    expect(s.chat.last.text, contains('69%'));
    await s.submitText('有哪笔尾款待收');
    expect(s.chat.last.kind, 'arrears');
    await s.submitText('帮我体检一个报价');
    expect(s.chat.last.kind, 'assistant');
    expect(s.chat.last.text, contains('¥200/h'));
  });

  test(
    'task detail transitions keep ledger / bills / hours in lockstep',
    () async {
      final s = fresh();
      // pending -> confirm: 1.5h occupied, schedule includes it.
      expect(s.confirmTask('task-xhs-template')!.status, taskScheduled);
      expect(s.assignedHours, 6.5);
      expect(s.unassignedHours, 5.5);
      expect(s.upcomingTasks.any((t) => t.id == 'task-xhs-template'), isTrue);

      // scheduled -> delivered: pending bill appears, count becomes 5.
      expect(s.markDelivered('task-xhs-template'), isTrue);
      expect(s.taskById('task-xhs-template')!.status, taskAwaitingSettlement);
      expect(s.pendingBalance, 2250);
      expect(s.availableBalance, 4150);
      expect(s.billsCount, 5);
      expect(s.bills.any((b) => b.title == '小红书账号视觉模板'), isTrue);
      // -> received: cash moves to available.
      expect(s.markArrearsReceived('task-xhs-template'), isTrue);
      expect(s.availableBalance, 4600);
      expect(s.pendingBalance, 1800);
      expect(s.billsCount, 5);

      // Logo tail -> received: all cash from the seeded ledger is now settled.
      expect(s.markArrearsReceived('task-logo-tail'), isTrue);
      expect(s.availableBalance, 6400);
      expect(s.pendingBalance, 0);
      expect(s.billsCount, 5);
      expect(s.goalProgress, 107);

      // Fresh ledger: paying just the Logo tail lands exactly on 5950 / 99%.
      final t = fresh();
      expect(t.markArrearsReceived('task-logo-tail'), isTrue);
      expect(t.availableBalance, 5950);
      expect(t.pendingBalance, 0);
      expect(t.billsCount, 4);
      expect(t.bills.last.status, '已到账');
      expect(t.goalProgress, 99);
    },
  );

  test('declining a pending task never touches schedule or ledger', () {
    final s = fresh();
    final before = s.tasks.length;
    expect(s.declineTask('task-xhs-template')!.status, taskDeclined);
    expect(s.upcomingTasks.any((t) => t.id == 'task-xhs-template'), isFalse);
    expect(s.assignedHours, 5);
    expect(s.tasks.length, before);
    expect(s.availableBalance, 4150);
    expect(s.billsCount, 4);
  });

  test('weekly slots are the only source of delegation hours and onboarding writes Store', () {
    final s = fresh();
    final slots = [
      ...s.weeklySlots.where((x) => x.weekday != DateTime.saturday),
    ];
    expect(s.updateWeeklySlots(slots), isTrue);
    expect(s.delegatedHours, 7.5);
    expect(s.assignedHours, 5);
    expect(s.unassignedHours, 2.5);
    // Can't shrink below the hours already committed.
    expect(
      s.updateWeeklySlots([
        WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
      ]),
      isFalse,
    );

    s.completeOnboarding(
      selectedSkills: ['电商详情页设计', '品牌 Logo / VI', '独立站 UI'],
      slots: [
        WeeklySlot(weekday: DateTime.tuesday, start: '20:00', end: '22:30'),
        WeeklySlot(weekday: DateTime.thursday, start: '20:00', end: '22:30'),
        WeeklySlot(weekday: DateTime.saturday, start: '14:00', end: '18:30'),
        WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
      ],
      minRate: 200,
      reds: ['无定金', '无限改稿', '撞期急单'],
    );
    expect(s.onboarded, isTrue);
    expect(s.delegatedHours, 12);
    expect(s.chat.last.text, startsWith('好，心里有数了。接下来只帮你盯'));
    expect(s.chat.last.text.endsWith('」'), isFalse);
    expect(s.chat.last.text, contains('低于 ¥200/h'));
    expect(s.chat.last.text, contains('这 12 小时慢慢挑着来'));
    expect(s.chat.last.text, contains('电商详情页设计'));
    expect(s.llmContext['weeklyCapacity']['delegatedHours'], 12);
    expect(s.llmContext['ledger']['monthlyReceived'], 4150);
    expect(s.llmContext['pendingArrears'][0]['amount'], 1800);
  });

  test('free time grid round-trips into Store and live hours', () {
    final s = fresh();
    final grid = weeklyAvailabilityFromSlots(s.weeklySlots);
    expect(grid.weeklyHours, 12);
    expect(grid.weekdays, [1, 3, 5, 6]);

    // Add Monday 18:00–20:00 on the same free grid, then write it back.
    final edited = Availability({
      ...grid.halves,
      0: {36, 37, 38, 39},
    });
    expect(availabilityHasShortRuns(edited), isFalse);
    expect(edited.weeklyHours, 14);
    final slots = slotsFromAvailability(edited);
    expect(s.updateWeeklySlots(slots), isTrue);
    expect(s.delegatedHours, 14);
    expect(s.unassignedHours, 9);
    expect(weeklyAvailabilityFromSlots(s.weeklySlots).weeklyHours, 14);
    expect(weeklyAvailabilityFromSlots(s.weeklySlots).weekdays, [
      0,
      1,
      3,
      5,
      6,
    ]);

    // Same 2h minimum as the original selector.
    expect(
      availabilityHasShortRuns(
        Availability({
          0: {36, 37},
        }),
      ),
      isTrue,
    );
  });

  test(
    'custom skill, custom rate and natural handoff reach Store + context',
    () {
      final s = fresh();
      s.updateWeeklySlots([
        WeeklySlot(weekday: DateTime.monday, start: '18:00', end: '20:00'),
        WeeklySlot(weekday: DateTime.saturday, start: '14:00', end: '18:30'),
        WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
      ]);
      s.completeOnboarding(
        selectedSkills: ['小红书封面设计', '电商详情页设计'],
        slots: s.weeklySlots,
        minRate: 320,
        reds: ['无定金'],
      );
      expect(s.skills, ['小红书封面设计', '电商详情页设计']);
      expect(s.minHourlyRate, 320);
      expect(s.onboarded, isTrue);
      expect(s.chat.last.text, contains('小红书封面设计'));
      expect(s.chat.last.text, contains('低于 ¥320/h'));
      expect(s.chat.last.text, contains('这 9 小时慢慢挑着来'));
      expect(s.llmContext['baseline']['minHourlyRate'], 320);
    },
  );

  test(
    'opportunity card folds in a grounded Bocha market quote and persists it',
    () async {
      final s = fresh();
      final fake = _FakeMarket([
        SoloMarketReply(
          quote: {
            'status': 'ok',
            'provider': '博查搜索',
            'tool': 'bocha_web_search',
            'query': '电商详情页设计 改版 报价 多少钱一页 2026',
            'fetchedAt': '2026-12-30T07:00:00.000Z',
            'average': 650,
            'low': 180,
            'high': 5000,
            'unit': '页',
            'sampleCount': 4,
            'groups': [
              {
                'unit': '页',
                'average': 650,
                'low': 180,
                'high': 5000,
                'count': 4,
              },
              {
                'unit': '小时',
                'average': 125,
                'low': 50,
                'high': 300,
                'count': 2,
              },
            ],
            'summary': '近期 4 条公开报价样本显示，按页行情约 ¥180–¥5000/页，市场参考均价约 ¥650/页。',
            'note': '公开网页报价样本，仅供议价参考',
            'sources': [
              {
                'title': '专业制作详情页的费用预算',
                'url': 'https://gz.zx.zbj.com/baike/44978.html',
                'site': '猪八戒网',
                'date': '2026-06-18',
              },
            ],
          },
        ),
      ]);
      s.market = fake;
      await s.submitText(
        '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final card = s.chat.lastWhere((m) => m.kind == 'opportunity');
      expect(fake.requests, hasLength(1));
      expect(fake.requests.single['taskTitle'], '电商详情页改版');
      expect(fake.requests.single['hourlyRate'], 267);
      final market = Map<String, dynamic>.from(card.data['market'] as Map);
      expect(market['status'], 'ok');
      expect(market['average'], 650);
      expect(market['unit'], '页');
      expect(market['sampleCount'], 4);
      expect(
        (market['sources'] as List).first['url'],
        'https://gz.zx.zbj.com/baike/44978.html',
      );
      expect(card.data['state'], 'pending');

      final restored = SoloStore(restore: true);
      final restoredCard = restored.chat.lastWhere(
        (m) => m.kind == 'opportunity',
      );
      expect((restoredCard.data['market'] as Map)['average'], 650);
      expect((restoredCard.data['market'] as Map)['status'], 'ok');
    },
  );

  test(
    'Bocha quote failure stays visible on the card and retry can recover',
    () async {
      final s = fresh();
      final fake = _FakeMarket([
        SoloMarketReply.failure(
          'bocha_auth_failed',
          message: '博查搜索鉴权失败（401）',
          upstreamStatus: 401,
        ),
        SoloMarketReply(
          quote: {
            'status': 'ok',
            'average': 650,
            'low': 180,
            'high': 5000,
            'unit': '页',
            'sampleCount': 4,
            'fetchedAt': '2026-12-30T07:00:00.000Z',
            'sources': <Map<String, dynamic>>[],
          },
        ),
      ]);
      s.market = fake;
      await s.submitText(
        '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final card = s.chat.lastWhere((m) => m.kind == 'opportunity');
      var market = Map<String, dynamic>.from(card.data['market'] as Map);
      expect(market['status'], 'error');
      expect(market['error'], 'bocha_auth_failed');
      expect(market['message'], contains('401'));
      expect(fake.requests, hasLength(1));

      await s.refreshMarketQuote(card.id);
      market = Map<String, dynamic>.from(card.data['market'] as Map);
      expect(market['status'], 'ok');
      expect(market['average'], 650);
      expect(fake.requests, hasLength(2));
    },
  );

  test(
    'persistence round-trips tasks/cards/onboarding and reset restores seed',
    () async {
      clearSoloStore();
      final s = SoloStore(
        restore: false,
        clock: () => DateTime(2026, 12, 30, 9),
      );
      await s.submitText('看看本周排期');
      s.updateWeeklySlots([
        ...s.weeklySlots.where((x) => x.weekday != DateTime.tuesday),
      ]);
      final restored = SoloStore(restore: true);
      expect(restored.chat.last.text, contains('12 小时'));
      expect(restored.delegatedHours, 9.5);
      expect(restored.availableBalance, 4150);
      restored.reset();
      expect(restored.delegatedHours, 12);
      expect(restored.chat.length, 1);
      expect(restored.onboarded, isFalse);
      expect(restored.onboardingFilled, isEmpty);
      expect(restored.onboardingStep, 0);
      expect(restored.onboardingPatchRevision, 0);
      expect(restored.availableBalance, 4150);
    },
  );
  test(
    'chat UI can defer onboarding patch until the assistant bubble is revealed',
    () async {
      final s = fresh();
      final llm = _FakeLlm([
        SoloLlmReply(
          '好，我记下了你的技能和底线。',
          onboardingPatch: {
            'skills': ['电商详情页设计'],
            'minHourlyRate': 250,
            'rejectRules': ['无定金'],
          },
        ),
      ]);
      s.llm = llm;
      s.deferOnboardingVisuals = true;
      await s.submitText('我擅长电商详情页，底线 250，无定金不接');
      expect(s.chat.last.kind, 'assistant');
      expect(s.chat.last.text, contains('好，我记下了你的技能和底线'));
      expect(s.chat.last.data['_pendingOnboardingPatch'], isA<Map<String, dynamic>>());
      // Nothing on the onboarding card changes before the bubble is revealed.
      expect(s.skills, ['电商详情页设计', '品牌 Logo / VI', '独立站 UI']);
      expect(s.minHourlyRate, 200);
      expect(s.onboardingFilled.contains('skills'), isFalse);
      expect(s.onboardingPatchRevision, 0);

      expect(s.commitPendingOnboardingVisuals(), isTrue);
      expect(s.skills, ['电商详情页设计']);
      expect(s.minHourlyRate, 250);
      expect(s.redLines, ['无定金']);
      expect(s.onboardingFilled.contains('skills'), isTrue);
      expect(s.onboardingPatchRevision, 1);
      expect(s.chat.last.data.containsKey('_pendingOnboardingPatch'), isFalse);
      expect(s.commitPendingOnboardingVisuals(), isFalse);
    },
  );

  test(
    'chat UI can defer manual onboarding completion until its handoff bubble',
    () async {
      final s = fresh();
      s.deferOnboardingVisuals = true;
      final before = s.chat.length;
      s.completeOnboarding(
        selectedSkills: ['电商详情页设计'],
        slots: s.weeklySlots,
        minRate: 250,
        reds: ['无定金'],
        announce: true,
      );
      expect(s.chat.length, before + 1);
      expect(s.chat.last.kind, 'assistant');
      expect(s.chat.last.text, contains('好，心里有数了'));
      // Card stays editable/incomplete while the handoff bubble is revealing.
      expect(s.onboarded, isFalse);
      expect(s.minHourlyRate, 200);
      // A second finish while pending must not append a duplicate handoff.
      s.completeOnboarding(
        selectedSkills: ['电商详情页设计'],
        slots: s.weeklySlots,
        minRate: 250,
        reds: ['无定金'],
        announce: true,
      );
      expect(s.chat.length, before + 1);

      expect(s.commitPendingOnboardingVisuals(), isTrue);
      expect(s.onboarded, isTrue);
      expect(s.minHourlyRate, 250);
      expect(s.skills, ['电商详情页设计']);
      expect(s.redLines, ['无定金']);
      expect(s.onboardingFilled, {'skills', 'time', 'rate', 'reds'});
      expect(s.commitPendingOnboardingVisuals(), isFalse);
    },
  );
}

class _FakeLlm extends SoloLlmClient {
  _FakeLlm(this._replies) : super(http.Client());
  final List<SoloLlmReply> _replies;
  final calls = <List<Map<String, String>>>[];
  final contexts = <Map<String, dynamic>>[];

  @override
  Future<SoloLlmReply?> reply(
    List<Map<String, String>> history, {
    Map<String, dynamic>? context,
  }) async {
    calls.add([
      for (final m in history)
        {'role': '${m['role']}', 'content': '${m['content']}'},
    ]);
    contexts.add(Map<String, dynamic>.from(context ?? const {}));
    if (_replies.isEmpty) return null;
    return _replies.removeAt(0);
  }
}

class _FakeMarket extends SoloMarketClient {
  _FakeMarket(this._replies) : super(http.Client());
  final List<SoloMarketReply> _replies;
  final requests = <Map<String, dynamic>>[];

  @override
  Future<SoloMarketReply> quote(Map<String, dynamic> request) async {
    requests.add(Map<String, dynamic>.from(request));
    if (_replies.isEmpty) {
      return SoloMarketReply.failure('empty_fake');
    }
    return _replies.removeAt(0);
  }
}
