import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/models/availability.dart';
import 'solo_llm.dart';
import 'solo_market.dart';
import 'solo_store_storage.dart';

const weekDayNames = ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'];

/// A half-open recurring weekly availability block, e.g. 周六 14:00–18:30.
class WeeklySlot {
  WeeklySlot({required this.weekday, required this.start, required this.end});

  final int weekday; // DateTime.monday == 1 … DateTime.sunday == 7
  final String start;
  final String end;

  double get hours => _minutes(end) / 60.0 - _minutes(start) / 60.0;
  String get dayName => weekDayNames[weekday];
  String get range => '$start–$end';
  String get label => '$dayName $range';

  Map<String, dynamic> toJson() => {
    'weekday': weekday,
    'start': start,
    'end': end,
  };

  factory WeeklySlot.fromJson(Map<String, dynamic> json) => WeeklySlot(
    weekday: (json['weekday'] as num).toInt(),
    start: '${json['start']}',
    end: '${json['end']}',
  );

  WeeklySlot copyWith({String? start, String? end}) => WeeklySlot(
    weekday: weekday,
    start: start ?? this.start,
    end: end ?? this.end,
  );
}

int _minutes(String hhmm) {
  final p = hhmm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

DateTime _at(DateTime day, String hhmm) => DateTime(
  day.year,
  day.month,
  day.day,
  int.parse(hhmm.split(':')[0]),
  int.parse(hhmm.split(':')[1]),
);

String _iso(DateTime? d) => d == null ? '' : d.toIso8601String();
DateTime? _date(String? raw) =>
    raw == null || raw.isEmpty ? null : DateTime.tryParse(raw);

const taskPendingConfirm = 'pendingConfirm';
const taskScheduled = 'scheduled';
const taskInProgress = 'inProgress';
const taskAwaitingSettlement = 'awaitingSettlement';
const taskSettled = 'settled';
const taskDeclined = 'declined';

String taskStatusLabel(String status) => switch (status) {
  taskPendingConfirm => '待确认',
  taskScheduled => '待开始',
  taskInProgress => '进行中',
  taskAwaitingSettlement => '待结算',
  taskSettled => '已结算',
  taskDeclined => '已谢绝',
  _ => status,
};

bool isTerminalTask(String status) =>
    status == taskSettled || status == taskDeclined;

/// One canonical piece of work. The schedule tab, tasks tab, task detail,
/// wallet bills and LLM snapshot all derive from the same task objects.
class SoloTask {
  SoloTask({
    required this.id,
    required this.title,
    required this.client,
    required this.source,
    required this.description,
    required this.price,
    required this.hours,
    required this.hourlyRate,
    required this.status,
    this.billTitle,
    this.start,
    this.end,
    this.deliveredAt,
    this.paidAt,
    this.reminderAt,
  });

  String id;
  String title;
  String client;
  String source; // 客户来源，如 老客复购 / 新客转介绍
  String description;
  double price;
  double hours;
  double hourlyRate;
  String status;
  String? billTitle;
  DateTime? start;
  DateTime? end;
  DateTime? deliveredAt;
  DateTime? paidAt;
  DateTime? reminderAt;

  String get billName => billTitle ?? title;
  bool get isActive =>
      status == taskPendingConfirm ||
      status == taskScheduled ||
      status == taskInProgress ||
      status == taskAwaitingSettlement;
  bool get isUpcoming =>
      start != null && (status == taskScheduled || status == taskInProgress);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'client': client,
    'source': source,
    'description': description,
    'price': price,
    'hours': hours,
    'hourlyRate': hourlyRate,
    'status': status,
    if (billTitle != null) 'billTitle': billTitle,
    if (start != null) 'start': _iso(start),
    if (end != null) 'end': _iso(end),
    if (deliveredAt != null) 'deliveredAt': _iso(deliveredAt),
    if (paidAt != null) 'paidAt': _iso(paidAt),
    if (reminderAt != null) 'reminderAt': _iso(reminderAt),
  };

  factory SoloTask.fromJson(Map<String, dynamic> j) => SoloTask(
    id: '${j['id']}',
    title: '${j['title']}',
    client: '${j['client'] ?? ''}',
    source: '${j['source'] ?? ''}',
    description: '${j['description'] ?? ''}',
    price: (j['price'] as num?)?.toDouble() ?? 0,
    hours: (j['hours'] as num?)?.toDouble() ?? 0,
    hourlyRate: (j['hourlyRate'] as num?)?.toDouble() ?? 0,
    status: '${j['status'] ?? taskScheduled}',
    billTitle: j['billTitle'] as String?,
    start: _date(j['start'] as String?),
    end: _date(j['end'] as String?),
    deliveredAt: _date(j['deliveredAt'] as String?),
    paidAt: _date(j['paidAt'] as String?),
    reminderAt: _date(j['reminderAt'] as String?),
  );
}

class SoloReminder {
  SoloReminder({
    required this.id,
    required this.taskId,
    required this.title,
    required this.detail,
    required this.at,
    this.done = false,
  });

  String id;
  String taskId;
  String title;
  String detail;
  DateTime at;
  bool done;

  Map<String, dynamic> toJson() => {
    'id': id,
    'taskId': taskId,
    'title': title,
    'detail': detail,
    'at': _iso(at),
    'done': done,
  };

  factory SoloReminder.fromJson(Map<String, dynamic> j) => SoloReminder(
    id: '${j['id']}',
    taskId: '${j['taskId'] ?? ''}',
    title: '${j['title'] ?? ''}',
    detail: '${j['detail'] ?? ''}',
    at: _date(j['at'] as String?) ?? DateTime.now(),
    done: j['done'] == true,
  );
}

/// Derived wallet row. One task = at most one bill: settled tasks are 已到账,
/// awaiting-settlement tasks are 待结算. The list length is always exact.
class SoloBill {
  SoloBill({
    required this.task,
    required this.title,
    required this.amount,
    required this.status,
    required this.timeLabel,
    required this.received,
  });

  final SoloTask task;
  final String title;
  final double amount;
  final String status;
  final String timeLabel;
  final bool received;
}

/// Chat transcript item. `kind` is one of user / assistant / opportunity /
/// guardrail / arrears. Card items keep their own state in `data` so every
/// button can mutate the same persisted Store.
class SoloChatMessage {
  SoloChatMessage({
    required this.id,
    required this.kind,
    this.text = '',
    Map<String, dynamic>? data,
  }) : data = data ?? <String, dynamic>{};

  final String id;
  final String kind;
  final String text;
  final Map<String, dynamic> data;

  bool get fromUser => kind == 'user';
  bool get isCard =>
      kind == 'opportunity' || kind == 'guardrail' || kind == 'arrears';

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'text': text,
    if (isCard || data.isNotEmpty) 'data': data,
  };

  factory SoloChatMessage.fromJson(Map<String, dynamic> j) => SoloChatMessage(
    id: '${j['id']}',
    kind: '${j['kind']}',
    text: '${j['text'] ?? ''}',
    data: j['data'] is Map
        ? Map<String, dynamic>.from(j['data'] as Map)
        : <String, dynamic>{},
  );
}

/// A dynamic preference/skill the assistant has learned about this user.
///
/// `category` is skill (adjacent directions), habit (implicit working habit) or
/// avoid (things to keep away from). `content` is shown verbatim in chat hints
/// and in the "有余越用越懂你" card.
class SoloMemory {
  SoloMemory({
    required this.id,
    required this.category,
    required this.content,
    this.source = 'seed',
  });

  final String id;
  final String category;
  final String content;

  /// seed = built-in example; ai = learned from memoryAdd; dismiss = chosen
  /// from the “暂不安排” reason chips. Only AI-learned items enter the
  /// forget-on-delete list when removed via ×.
  final String source;

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'content': content,
    'source': source,
  };

  factory SoloMemory.fromJson(Map<String, dynamic> j) {
    final id = '${j['id'] ?? ''}';
    final content = '${j['content'] ?? ''}';
    final rawSource = '${j['source'] ?? ''}';
    var source = rawSource;
    if (source != 'seed' && source != 'ai' && source != 'dismiss') {
      if (id.startsWith('mem-skill-') || id.startsWith('mem-habit-')) {
        source = 'seed';
      } else if (dismissMemoryReasons.contains(content)) {
        source = 'dismiss';
      } else {
        source = 'ai';
      }
    }
    return SoloMemory(
      id: id,
      category: '${j['category'] ?? 'habit'}',
      content: content,
      source: source,
    );
  }
}

List<SoloMemory> _seedLearnedMemory() => [
  SoloMemory(
    id: 'mem-skill-1',
    category: 'skill',
    content: '独立站首屏视觉（相似匹配 88%）',
  ),
  SoloMemory(id: 'mem-skill-2', category: 'skill', content: '小红书商拍套图（匹配 82%）'),
  SoloMemory(id: 'mem-habit-1', category: 'habit', content: '详情页通常含 1.5h 隐性改稿'),
];

/// The three optional reasons offered after "暂不安排".
const dismissMemoryReasons = ['时薪偏低', '改稿太多', '时段不合适'];

/// The three official PC-demo scripts. Only these exact sentences (or an
/// explicit presetId) may use the fixed demo handlers; everything else is a
/// free-form quote and must be calculated from the user's own numbers.
const demoOpportunityScript =
    '帮我算一下：小红书客户找我做电商详情页改版，报价 1200 元，预计做 3 小时外加 2 轮改稿，值不值得接？';
const demoGuardrailScript = '顺便把周六下午 3 点一个 600 元加急海报单也塞进我排期里吧';
const demoArrearsScript = '帮我把上周那个 1800 元的 Logo 项目尾款记个催收提醒，顺便起草一段礼貌催款话术';

class _QuoteFacts {
  const _QuoteFacts({
    required this.price,
    required this.totalHours,
    required this.baseHours,
    required this.revisionHours,
    required this.revisions,
    required this.title,
    required this.client,
    required this.source,
  });

  final double price;
  final double totalHours;
  final double baseHours;
  final double revisionHours;
  final int revisions;
  final String title;
  final String client;
  final String source;
}

String _inferQuoteTitle(String raw) {
  if (RegExp(r'详情页').hasMatch(raw)) return '电商详情页改版';
  if (RegExp(r'logo', caseSensitive: false).hasMatch(raw)) return '品牌 Logo 设计';
  if (RegExp(r'独立站').hasMatch(raw)) return '独立站 UI 设计';
  if (RegExp(r'海报').hasMatch(raw)) return '海报设计';
  if (RegExp(r'主图').hasMatch(raw)) return '电商主图设计';
  if (RegExp(r'封面').hasMatch(raw)) return '封面设计';
  return '新报价';
}

/// Dynamic free-form quote parser. Uses the user's own amount and total hours
/// (never adds invented revision hours on top of an explicit total), and only
/// fires when there is a real quote/business cue.
_QuoteFacts? _parseDynamicQuoteText(String raw) {
  final text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return null;
  final pm = RegExp(r'(?:¥|￥|RMB|rmb)?\s*(\d[\d,]*)\s*(?:元|块|RMB|rmb)')
      .firstMatch(text);
  if (pm == null) return null;
  final price = double.tryParse(pm.group(1)!.replaceAll(',', ''));
  if (price == null || price <= 0) return null;
  final hoursMatches = RegExp(
    r'(\d+(?:\.\d+)?)\s*(?:个)?\s*(?:小时|h(?![a-zA-Z]))',
    caseSensitive: false,
  ).allMatches(text).toList();
  if (hoursMatches.isEmpty) return null;
  final cue = RegExp(
    r'客户|有人找|找我|接单|接吗|接不接|值不值|报价|预算|出价|私单|外包|这单|单子|给我.{0,6}做|帮我做|改\s*\d+(?:\.\d+)?\s*轮|要求改|交付',
    caseSensitive: false,
  ).hasMatch(text);
  if (!cue) return null;

  final rounds =
      double.tryParse(
        RegExp(r'(\d+(?:\.\d+)?)\s*轮').firstMatch(text)?.group(1) ?? '',
      ) ??
      0;
  final totalMatch = RegExp(
    r'(?:一共|总共|总计|合计|总工时|总投入|包干|总共做|一共做|总共要|一共要|总共花|一共花)[^\d]{0,6}(\d+(?:\.\d+)?)\s*(?:个)?\s*(?:小时|h)',
    caseSensitive: false,
  ).firstMatch(text);
  final baseMatch = RegExp(
    r'(?:基础工时|基础|主稿|预计做|预计需要|预计要|要花|出稿)[^\d]{0,5}(\d+(?:\.\d+)?)\s*(?:个)?\s*(?:小时|h)',
    caseSensitive: false,
  ).firstMatch(text);
  double total;
  if (totalMatch != null) {
    total = double.parse(totalMatch.group(1)!);
  } else if (baseMatch != null && rounds > 0) {
    total = double.parse(baseMatch.group(1)!) + rounds * 0.75;
  } else {
    total = double.parse(hoursMatches.first.group(1)!);
  }
  if (!total.isFinite || total <= 0 || total > 1000) return null;

  final revisions = rounds.round();
  final revisionHours = revisions > 0 ? math.min(total, revisions * 0.75) : 0.0;
  final baseHours = math.max(0.0, total - revisionHours);
  final client = text.contains('小红书')
      ? '小红书客户'
      : RegExp(r'老客|老客户|回头客|复购').hasMatch(text)
      ? '老客户'
      : '新客户';
  final source = text.contains('小红书')
      ? '小红书新客'
      : client == '老客户'
      ? '老客复购'
      : '新客咨询';
  return _QuoteFacts(
    price: price,
    totalHours: total,
    baseHours: baseHours,
    revisionHours: revisionHours,
    revisions: revisions,
    title: _inferQuoteTitle(text),
    client: client,
    source: source,
  );
}

String _clipOnboardingText(String raw, int max) {
  final runes = raw.runes.toList();
  if (runes.length <= max) return raw;
  return String.fromCharCodes(runes.take(max));
}

String _canonicalSkillName(String raw) {
  final text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return '';
  final compact = text.replaceAll(' ', '').toLowerCase();
  if (compact.contains('详情页')) return '电商详情页设计';
  if (compact.contains('logo') || compact == 'vi' || compact.contains('品牌vi')) {
    return '品牌 Logo / VI';
  }
  if (compact.contains('独立站')) return '独立站 UI';
  return _clipOnboardingText(text, 20);
}

String _canonicalRejectRule(String raw) {
  final text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty) return '';
  if (text.contains('定金') || text.contains('订金')) return '无定金';
  if (text.contains('改稿') || text.contains('改图') || text.contains('修改')) {
    return '无限改稿';
  }
  if (text.contains('撞期') || text.contains('急单') || text.contains('加急')) {
    return '撞期急单';
  }
  return _clipOnboardingText(text, 16);
}

WeeklySlot _onboardingSlotForDay(int weekday) => switch (weekday) {
  DateTime.tuesday => WeeklySlot(
    weekday: DateTime.tuesday,
    start: '20:00',
    end: '22:30',
  ),
  DateTime.thursday => WeeklySlot(
    weekday: DateTime.thursday,
    start: '20:00',
    end: '22:30',
  ),
  DateTime.saturday => WeeklySlot(
    weekday: DateTime.saturday,
    start: '14:00',
    end: '18:30',
  ),
  _ => WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
};

/// Map a Chinese availability phrase (“周末下午、周二周四晚上”) onto the
/// common weekly slots used by the onboarding card. This is deliberately
/// deterministic: the model only provides `timeText`, the client decides the
/// actual calendar cells so Store stays the single source of truth.
List<WeeklySlot> onboardingSlotsForText(String raw) {
  final t = raw.replaceAll(RegExp(r'\s+'), '');
  if (t.isEmpty) return const [];
  final picked = <int>{};
  final hasSat = RegExp(r'周[六6]|星期六|礼拜六').hasMatch(t);
  final hasSun = RegExp(r'周[日天]|星期日|星期天|礼拜日|礼拜天').hasMatch(t);
  final hasWeekend = t.contains('周末') || t.contains('双休');
  final weekendAfternoon = RegExp(r'周末(下午|午后)').hasMatch(t);
  final weekendMorning = RegExp(r'周末(上午|早上|早晨)').hasMatch(t);
  final weekendEvening = RegExp(r'周末(晚上|晚)').hasMatch(t);

  if (hasSat || (hasWeekend && !weekendMorning)) picked.add(DateTime.saturday);
  if (hasSun ||
      (hasWeekend && !weekendAfternoon && !weekendEvening) ||
      weekendMorning) {
    picked.add(DateTime.sunday);
  }
  if (RegExp(r'周[六6][日天]').hasMatch(t)) {
    picked.addAll([DateTime.saturday, DateTime.sunday]);
  }
  if (RegExp(r'周[二2]|星期二|礼拜二').hasMatch(t)) picked.add(DateTime.tuesday);
  if (RegExp(r'周[四4]|星期四|礼拜四').hasMatch(t)) picked.add(DateTime.thursday);
  if (RegExp(r'周[二2][、,，和/]?[四4]').hasMatch(t)) {
    picked.addAll([DateTime.tuesday, DateTime.thursday]);
  }
  if (RegExp(r'工作日|平时晚上|平时|下班后').hasMatch(t)) {
    picked.addAll([DateTime.tuesday, DateTime.thursday]);
  }
  if (picked.isEmpty) {
    if (RegExp(r'上午|早上|早晨|白天').hasMatch(t)) picked.add(DateTime.sunday);
    if (RegExp(r'下午|午后').hasMatch(t)) picked.add(DateTime.saturday);
    if (RegExp(r'晚上|晚间|夜里').hasMatch(t)) {
      picked.addAll([DateTime.tuesday, DateTime.thursday]);
    }
    if (RegExp(r'全天|整天|都行|都可以|随时').hasMatch(t)) {
      picked.addAll([
        DateTime.tuesday,
        DateTime.thursday,
        DateTime.saturday,
        DateTime.sunday,
      ]);
    }
  }
  return [
    for (final day in [
      DateTime.tuesday,
      DateTime.thursday,
      DateTime.saturday,
      DateTime.sunday,
    ])
      if (picked.contains(day)) _onboardingSlotForDay(day),
  ];
}

/// The one persistent source of truth for the whole P0 web demo.
///
/// All five tabs, onboarding, the chat cards, task detail and the LLM context
/// read from this object. Every mutation calls [notifyListeners] and writes the
/// complete snapshot to localStorage.
class SoloStore extends ChangeNotifier {
  SoloStore({DateTime Function()? clock, bool restore = true})
    : _clock = clock ?? DateTime.now {
    if (restore) {
      if (!_restore()) _seed();
    } else {
      _seed();
    }
  }

  final DateTime Function() _clock;
  SoloLlmClient? llm;

  /// Bocha-backed market quote client; owns no key, calls the Worker tool.
  SoloMarketClient? market;

  // ---- profile / business baseline ----------------------------------------
  String name = '林小满';
  String role = '独立视觉 & 电商设计师';
  int credit = 100;
  int creditMax = 120;
  double monthlyGoal = 6000;
  List<String> skills = const [];
  double minHourlyRate = 200;
  List<String> redLines = const [];
  bool onboarded = false;

  /// Fields explicitly provided by the user during onboarding (card edits or
  /// onboardingPatch). Pre-selected defaults alone do NOT count as filled.
  Set<String> onboardingFilled = {};
  int onboardingStep = 0;

  /// Bumped only when a chat onboardingPatch rewrites the baseline, so the
  /// onboarding card can resync its local draft state without losing edits.
  int onboardingPatchRevision = 0;

  /// Set by the chat UI: onboarding visual updates caused by the assistant
  /// (chat patch or the manual “完成建档” handoff) wait until that reply bubble
  /// has finished revealing — agent speaks first, then the card changes.
  /// Direct Store callers and unit tests keep the immediate semantics.
  bool deferOnboardingVisuals = false;
  Map<String, dynamic>? _pendingOnboardingCompletion;

  List<WeeklySlot> weeklySlots = [];
  List<SoloTask> tasks = [];
  List<SoloReminder> reminders = [];
  List<SoloChatMessage> chat = [];
  List<SoloMemory> learnedMemory = [];

  /// Recently deleted AI-learned memories (newest last, max 10). Injected into
  /// the snapshot so old chat history cannot make the model echo them again.
  List<String> forgottenMemories = [];
  int _seq = 0;
  bool chatBusy = false;

  // ---- seed ----------------------------------------------------------------
  void _seed() {
    final now = _clock();
    name = '林小满';
    role = '独立视觉 & 电商设计师';
    credit = 100;
    creditMax = 120;
    monthlyGoal = 6000;
    skills = ['电商详情页设计', '品牌 Logo / VI', '独立站 UI'];
    minHourlyRate = 200;
    redLines = ['无定金', '无限改稿', '撞期急单'];
    onboarded = false;
    onboardingFilled = {};
    onboardingStep = 0;
    onboardingPatchRevision = 0;
    _seq = 0;
    chatBusy = false;
    weeklySlots = [
      WeeklySlot(weekday: DateTime.tuesday, start: '20:00', end: '22:30'),
      WeeklySlot(weekday: DateTime.thursday, start: '20:00', end: '22:30'),
      WeeklySlot(weekday: DateTime.saturday, start: '14:00', end: '18:30'),
      WeeklySlot(weekday: DateTime.sunday, start: '09:30', end: '12:00'),
    ];
    final thisMonth = DateTime(now.year, now.month);
    DateTime day(int d) => DateTime(thisMonth.year, thisMonth.month, d);
    final thu = _nextSlot(DateTime.thursday, '20:00', '22:30');
    final sun = _nextSlot(DateTime.sunday, '09:30', '12:00');
    final tue = _nextSlot(DateTime.tuesday, '20:00', '21:30');
    final logoDelivered = now.subtract(const Duration(days: 8));
    tasks = [
      SoloTask(
        id: 'task-ecom-home',
        title: '电商首页视觉改版',
        client: '老客 · 青禾家居',
        source: '老客复购',
        description: '完成店铺首页首屏、活动位与详情引流模块的视觉改版，客户已验收并结清全款。',
        price: 1600,
        hours: 6.4,
        hourlyRate: 250,
        status: taskSettled,
        paidAt: day(12).add(const Duration(hours: 16)),
      ),
      SoloTask(
        id: 'task-site-landing',
        title: '独立站落地页 UI 设计',
        client: '新客 · 山止工作室',
        source: '新客转介绍',
        description: '从卖点结构到首屏、案例区、报价区完成一套完整落地页 UI，已验收结清。',
        price: 1550,
        hours: 5,
        hourlyRate: 310,
        status: taskSettled,
        paidAt: day(19).add(const Duration(hours: 15)),
      ),
      SoloTask(
        id: 'task-quarterly-kit',
        title: '老客季度素材维护包',
        client: '老客 · 栖木茶饮',
        source: '老客复购',
        description: '为品牌社群与线上物料做一季度的素材更新与尺寸适配，按月交付完成。',
        price: 1000,
        hours: 5,
        hourlyRate: 200,
        status: taskSettled,
        paidAt: day(24).add(const Duration(hours: 14)),
      ),
      SoloTask(
        id: 'task-logo-tail',
        title: '品牌 Logo 升级项目',
        billTitle: '品牌 Logo 升级尾款',
        client: '小红书老客 · 拾光烘焙',
        source: '小红书老客',
        description: '品牌 Logo 升级与基础应用规范已在上周交付，尾款 ¥1,800.00 待结算。',
        price: 1800,
        hours: 6,
        hourlyRate: 300,
        status: taskAwaitingSettlement,
        deliveredAt: logoDelivered,
      ),
      SoloTask(
        id: 'task-ui-walk',
        title: '独立站 UI 组件走查',
        client: '老客 · 星野设计',
        source: '老客复购',
        description: '走查独立站现有组件规范与交互细节，输出一页问题清单与修改优先级。',
        price: 625,
        hours: 2.5,
        hourlyRate: 250,
        status: taskScheduled,
        start: thu,
        end: thu.add(const Duration(minutes: 150)),
      ),
      SoloTask(
        id: 'task-detail-templates',
        title: '电商详情页模板整理',
        client: '新客 · 禾木鲜食',
        source: '新客转介绍',
        description: '把客户历史详情页归并成 3 套可复用模板，整理字号、间距与组件规范。',
        price: 600,
        hours: 2.5,
        hourlyRate: 240,
        status: taskScheduled,
        start: sun,
        end: sun.add(const Duration(minutes: 150)),
      ),
      SoloTask(
        id: 'task-xhs-template',
        title: '小红书账号视觉模板',
        client: '小红书新客 · 小满花艺',
        source: '小红书新客',
        description: '客户想要 3 张可复用的小红书封面模板，先确认是否接单再写入排期。',
        price: 450,
        hours: 1.5,
        hourlyRate: 300,
        status: taskPendingConfirm,
        start: tue,
        end: tue.add(const Duration(minutes: 90)),
      ),
    ];
    reminders = [];
    learnedMemory = _seedLearnedMemory();
    forgottenMemories = [];
    chat = [
      SoloChatMessage(
        id: 'welcome',
        kind: 'assistant',
        text: '嗨，我是有余，你的个人经营副驾。先花 10 秒把你的技能、可接时段和底线时薪定下来，之后每一单我都按你的真实时薪来判断。',
      ),
    ];
  }

  // ---- persistence ---------------------------------------------------------
  bool _restore() {
    final raw = readSoloStore();
    if (raw == null || raw.isEmpty) return false;
    try {
      final j = jsonDecode(raw);
      if (j is! Map || j['v'] != 1) return false;
      name = '${j['name'] ?? name}';
      role = '${j['role'] ?? role}';
      credit = (j['credit'] as num?)?.toInt() ?? credit;
      creditMax = (j['creditMax'] as num?)?.toInt() ?? creditMax;
      monthlyGoal = (j['monthlyGoal'] as num?)?.toDouble() ?? monthlyGoal;
      skills = [for (final s in (j['skills'] as List? ?? const [])) '$s'];
      minHourlyRate = (j['minHourlyRate'] as num?)?.toDouble() ?? minHourlyRate;
      redLines = [for (final s in (j['redLines'] as List? ?? const [])) '$s'];
      onboarded = j['onboarded'] == true;
      onboardingFilled = j['onboardingFilled'] is List
          ? {for (final f in (j['onboardingFilled'] as List)) '$f'}
          : <String>{};
      onboardingStep = ((j['onboardingStep'] as num?)?.toInt() ?? 0).clamp(
        0,
        2,
      );
      onboardingPatchRevision = 0;
      if (onboarded) {
        onboardingFilled = {'skills', 'time', 'rate', 'reds'};
        onboardingStep = 2;
      }
      if (j['learnedMemory'] is List) {
        learnedMemory = [
          for (final m in (j['learnedMemory'] as List))
            if (m is Map) SoloMemory.fromJson(Map<String, dynamic>.from(m)),
        ].where((m) => m.content.trim().isNotEmpty).toList();
      } else {
        learnedMemory = _seedLearnedMemory();
      }
      forgottenMemories = [
        for (final f in (j['forgottenMemories'] as List? ?? const []))
          if ('$f'.trim().isNotEmpty) '$f',
      ];
      if (forgottenMemories.length > 10) {
        forgottenMemories = forgottenMemories.sublist(
          forgottenMemories.length - 10,
        );
      }
      weeklySlots = [
        for (final s in (j['weeklySlots'] as List? ?? const []))
          if (s is Map) WeeklySlot.fromJson(Map<String, dynamic>.from(s)),
      ];
      tasks = [
        for (final t in (j['tasks'] as List? ?? const []))
          if (t is Map) SoloTask.fromJson(Map<String, dynamic>.from(t)),
      ];
      reminders = [
        for (final r in (j['reminders'] as List? ?? const []))
          if (r is Map) SoloReminder.fromJson(Map<String, dynamic>.from(r)),
      ];
      chat = [
        for (final m in (j['chat'] as List? ?? const []))
          if (m is Map) SoloChatMessage.fromJson(Map<String, dynamic>.from(m)),
      ];
      for (final m in chat) {
        if (m.kind != 'opportunity') continue;
        final quote = m.data['market'];
        if (quote is Map && quote['status'] == 'loading') {
          m.data['market'] = {
            ...Map<String, dynamic>.from(quote),
            'status': 'error',
            'error': 'interrupted',
            'message': '上次实时核价被中断，点「重新核价」再查一次',
          };
        }
      }
      // Older builds stored the handoff inside 「…」; strip the legacy quotes
      // on restore so an existing localStorage snapshot is cleaned too.
      for (var i = 0; i < chat.length; i++) {
        final m = chat[i];
        if (!m.fromUser &&
            m.text.startsWith('「好，心里有数了。') &&
            m.text.endsWith('」')) {
          chat[i] = SoloChatMessage(
            id: m.id,
            kind: m.kind,
            text: m.text.substring(1, m.text.length - 1),
            data: m.data,
          );
        }
      }
      _seq = (j['seq'] as num?)?.toInt() ?? 0;
      return weeklySlots.isNotEmpty && tasks.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _persist() {
    try {
      writeSoloStore(
        jsonEncode({
          'v': 1,
          'name': name,
          'role': role,
          'credit': credit,
          'creditMax': creditMax,
          'monthlyGoal': monthlyGoal,
          'skills': skills,
          'minHourlyRate': minHourlyRate,
          'redLines': redLines,
          'onboarded': onboarded,
          'onboardingFilled': (onboardingFilled.toList()..sort()),
          'onboardingStep': onboardingStep,
          'weeklySlots': [for (final s in weeklySlots) s.toJson()],
          'tasks': [for (final t in tasks) t.toJson()],
          'reminders': [for (final r in reminders) r.toJson()],
          'chat': [for (final m in chat) m.toJson()],
          'learnedMemory': [for (final m in learnedMemory) m.toJson()],
          'forgottenMemories': forgottenMemories,
          'seq': _seq,
        }),
      );
    } catch (_) {
      // Keep the in-memory state usable if storage is unavailable.
    }
  }

  String _nextId(String prefix) => '$prefix-${++_seq}';

  /// Clear the whole demo back to the P0 seed state. Used by `?reset=` and the
  /// landing page's 重置演示 button.
  void reset() {
    _seed();
    _persist();
    notifyListeners();
  }

  // ---- dates ---------------------------------------------------------------
  DateTime _nextSlot(int weekday, String start, String end) {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    var delta = (weekday - now.weekday) % 7;
    if (delta < 0) delta += 7;
    var date = today.add(Duration(days: delta));
    final startAt = _at(date, start);
    if (!startAt.isAfter(now)) {
      date = date.add(const Duration(days: 7));
    }
    return _at(date, start);
  }

  DateTime _nextOccurrence(WeeklySlot slot) =>
      _nextSlot(slot.weekday, slot.start, slot.end);

  DateTime _tomorrowAt(int hour) {
    final now = _clock();
    return DateTime(now.year, now.month, now.day + 1, hour);
  }

  // ---- weekly delegation ---------------------------------------------------
  double get delegatedHours =>
      weeklySlots.fold(0.0, (sum, slot) => sum + slot.hours);

  /// Hours committed to upcoming work (待开始 / 进行中). Delivered and pending
  /// confirmation items do not occupy the future capacity.
  double get assignedHours => tasks
      .where((t) => t.status == taskScheduled || t.status == taskInProgress)
      .fold(0.0, (sum, t) => sum + t.hours);

  double get unassignedHours => math.max(0.0, delegatedHours - assignedHours);

  List<WeeklySlot> get sortedWeeklySlots =>
      [...weeklySlots]..sort((a, b) => a.weekday.compareTo(b.weekday));

  String get weeklySlotsSummary => sortedWeeklySlots.isEmpty
      ? '还没有设置可接时段'
      : sortedWeeklySlots.map((s) => s.label).join('、');

  bool updateWeeklySlots(List<WeeklySlot> slots, {bool silent = false}) {
    final total = slots.fold(0.0, (sum, s) => sum + s.hours);
    if (total <= 0 || total + 1e-9 < assignedHours) return false;
    weeklySlots = [...slots];
    if (!onboarded) onboardingFilled.add('time');
    _persist();
    if (!silent) notifyListeners();
    return true;
  }

  void completeOnboarding({
    required List<String> selectedSkills,
    required List<WeeklySlot> slots,
    required double minRate,
    required List<String> reds,
    bool announce = true,
  }) {
    final total = slots.fold<double>(0, (sum, s) => sum + s.hours);
    final look = selectedSkills.isEmpty ? '你的技能' : selectedSkills.join('、');
    final handoff =
        '好，心里有数了。接下来只帮你盯$look，低于 ¥${minRate.round()}/h 或不靠谱的我先替你挡掉，'
        '这 ${_fmtHours(total)} 小时慢慢挑着来。我先去帮你看一圈，有合适的马上叫你。';
    // Chat UI: let the handoff bubble finish revealing before the card folds
    // into its summary. A second click while pending is ignored.
    if (deferOnboardingVisuals && announce && !onboarded) {
      if (_pendingOnboardingCompletion != null) return;
      _pendingOnboardingCompletion = {
        'skills': [...selectedSkills],
        'slots': [...slots],
        'minRate': minRate,
        'reds': [...reds],
      };
      _addAssistant(handoff);
      _persist();
      notifyListeners();
      return;
    }
    skills = [...selectedSkills];
    weeklySlots = [...slots];
    minHourlyRate = minRate;
    redLines = [...reds];
    onboarded = true;
    onboardingFilled = {'skills', 'time', 'rate', 'reds'};
    onboardingStep = 2;
    onboardingPatchRevision++;
    if (announce) _addAssistant(handoff);
    _persist();
    notifyListeners();
  }

  /// Commit onboarding visuals that were held back while their assistant
  /// bubble was still typing. Returns true when something changed.
  bool commitPendingOnboardingVisuals() {
    var changed = false;
    for (final m in List<SoloChatMessage>.from(chat)) {
      if (m.kind != 'assistant') continue;
      final raw = m.data['_pendingOnboardingPatch'];
      if (raw is! Map) continue;
      m.data.remove('_pendingOnboardingPatch');
      if (onboarded) continue;
      final outcome = applyOnboardingPatch(Map<String, dynamic>.from(raw));
      if (outcome.completed) m.data['onboardingCompleted'] = true;
      changed = true;
    }
    final pending = _pendingOnboardingCompletion;
    if (pending != null) {
      _pendingOnboardingCompletion = null;
      skills = [...(pending['skills'] as List).cast<String>()];
      weeklySlots = [...(pending['slots'] as List).cast<WeeklySlot>()];
      minHourlyRate = (pending['minRate'] as num).toDouble();
      redLines = [...(pending['reds'] as List).cast<String>()];
      onboarded = true;
      onboardingFilled = {'skills', 'time', 'rate', 'reds'};
      onboardingStep = 2;
      onboardingPatchRevision++;
      changed = true;
    }
    if (changed) {
      _persist();
      notifyListeners();
    }
    return changed;
  }

  // ---- onboarding drafts (filled by the card or by chat onboardingPatch) -----
  void setOnboardingStep(int step) {
    onboardingStep = step.clamp(0, 2);
    _persist();
  }

  /// Silent draft writes: the onboarding card already owns its local UI state,
  /// so these persist to the single Store without triggering chat auto-scroll.
  void setOnboardingSkills(Iterable<String> next) {
    final list = next.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    skills = list;
    if (list.isEmpty) {
      onboardingFilled.remove('skills');
    } else {
      onboardingFilled.add('skills');
    }
    _persist();
  }

  void setOnboardingRateDraft(double rate) {
    if (rate.isFinite && rate > 0 && rate <= 100000) {
      minHourlyRate = rate;
      onboardingFilled.add('rate');
    } else {
      onboardingFilled.remove('rate');
    }
    _persist();
  }

  void setOnboardingRedLines(Iterable<String> next) {
    final list = next.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    redLines = list;
    if (list.isEmpty) {
      onboardingFilled.remove('reds');
    } else {
      onboardingFilled.add('reds');
    }
    _persist();
  }

  bool _validOnboardingSlots(List<WeeklySlot> slots) {
    if (slots.isEmpty) return false;
    final total = slots.fold<double>(0, (sum, s) => sum + s.hours);
    if (total + 1e-9 < assignedHours) return false;
    return !availabilityHasShortRuns(weeklyAvailabilityFromSlots(slots));
  }

  bool _onboardingCoreReady() =>
      onboardingFilled.containsAll(['skills', 'time', 'rate']) &&
      skills.isNotEmpty &&
      minHourlyRate > 0 &&
      _validOnboardingSlots(weeklySlots);

  int _nextOnboardingStep() {
    if (!onboardingFilled.contains('skills') || skills.isEmpty) return 0;
    if (!onboardingFilled.contains('time') || weeklySlots.isEmpty) return 1;
    return 2;
  }

  /// Apply the model's optional `onboardingPatch` (only while onboarding is
  /// incomplete). Returns how much was applied and whether the profile folded.
  ///
  /// Auto-completes when the model asks to OR the three core fields (skills,
  /// time, minimum rate) are all explicitly supplied. Unfilled fields are left
  /// untouched; the card is told which step to focus next.
  ({bool completed, int step, List<String> applied}) applyOnboardingPatch(
    Map<String, dynamic> patch,
  ) {
    if (onboarded) {
      return (completed: true, step: 2, applied: const <String>[]);
    }
    final applied = <String>[];

    final rawSkills = patch['skills'];
    if (rawSkills is List && rawSkills.isNotEmpty) {
      final next = <String>[];
      for (final item in rawSkills) {
        final name = _canonicalSkillName('$item');
        if (name.isNotEmpty && !next.contains(name)) next.add(name);
        if (next.length >= 12) break;
      }
      if (next.isNotEmpty) {
        skills = next;
        onboardingFilled.add('skills');
        applied.add('skills');
      }
    }

    final rawRate = patch['minHourlyRate'];
    double? rate;
    if (rawRate is num) {
      rate = rawRate.toDouble();
    } else if (rawRate is String) {
      rate = double.tryParse(rawRate.replaceAll(RegExp(r'[^0-9.]'), ''));
    }
    if (rate != null && rate.isFinite && rate > 0 && rate <= 100000) {
      minHourlyRate = rate;
      onboardingFilled.add('rate');
      applied.add('minHourlyRate');
    }

    final rawRules = patch['rejectRules'];
    if (rawRules is List && rawRules.isNotEmpty) {
      final next = <String>[];
      for (final item in rawRules) {
        final rule = _canonicalRejectRule('$item');
        if (rule.isNotEmpty && !next.contains(rule)) next.add(rule);
        if (next.length >= 8) break;
      }
      if (next.isNotEmpty) {
        redLines = next;
        onboardingFilled.add('reds');
        applied.add('rejectRules');
      }
    }

    final timeText = '${patch['timeText'] ?? ''}'.trim();
    if (timeText.isNotEmpty) {
      final slots = onboardingSlotsForText(timeText);
      if (_validOnboardingSlots(slots)) {
        weeklySlots = [...slots];
        onboardingFilled.add('time');
        applied.add('timeText');
      }
    }

    final wantsComplete = patch['complete'] == true;
    final coreReady = _onboardingCoreReady();
    if (wantsComplete && coreReady) {
      completeOnboarding(
        selectedSkills: skills,
        slots: weeklySlots,
        minRate: minHourlyRate,
        reds: redLines,
        announce: false,
      );
      return (completed: true, step: 2, applied: applied);
    }
    if (coreReady) {
      // "或三项核心信息均已满足": no need to wait for the flag from the model.
      completeOnboarding(
        selectedSkills: skills,
        slots: weeklySlots,
        minRate: minHourlyRate,
        reds: redLines,
        announce: false,
      );
      return (completed: true, step: 2, applied: applied);
    }

    onboardingStep = _nextOnboardingStep();
    onboardingPatchRevision++;
    _persist();
    return (completed: false, step: onboardingStep, applied: applied);
  }

  // ---- wallet --------------------------------------------------------------
  double get availableBalance => tasks
      .where((t) => t.status == taskSettled)
      .fold(0.0, (sum, t) => sum + t.price);

  double get pendingBalance => tasks
      .where((t) => t.status == taskAwaitingSettlement)
      .fold(0.0, (sum, t) => sum + t.price);

  double get expectedTotal => availableBalance + pendingBalance;

  /// Settled money received in the current calendar week (Monday–Sunday).
  /// Used by the local-only “本周赚了多少” query; never triggers a web search.
  double get weekReceived {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: now.weekday - 1));
    final end = monday.add(const Duration(days: 7));
    return tasks
        .where(
          (t) =>
              t.status == taskSettled &&
              t.paidAt != null &&
              !t.paidAt!.isBefore(monday) &&
              t.paidAt!.isBefore(end),
        )
        .fold(0.0, (sum, t) => sum + t.price);
  }

  int get goalProgress => monthlyGoal <= 0
      ? 0
      : (availableBalance / monthlyGoal * 100).round().clamp(0, 999);

  String _billTimeLabel(SoloTask t) {
    if (t.status == taskSettled && t.paidAt != null) {
      final now = _clock();
      final p = t.paidAt!;
      if (p.year == now.year && p.month == now.month) {
        return '本月 ${p.day} 日';
      }
      return '${p.month} 月 ${p.day} 日';
    }
    final d = t.deliveredAt ?? _clock();
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return '今天交付';
    if (diff == 1) return '昨天交付';
    if (diff <= 7) return '$diff 天前交付';
    if (diff <= 14) return '上周交付';
    return '${d.month} 月 ${d.day} 日交付';
  }

  /// Wallet rows: settled first (paid date ascending, matching the reference
  /// ledger order), then pending-settlement rows. Length is the only source
  /// for the "收支明细 N 笔" entry.
  List<SoloBill> get bills {
    final settled = tasks.where((t) => t.status == taskSettled).toList()
      ..sort((a, b) => (a.paidAt ?? _clock()).compareTo(b.paidAt ?? _clock()));
    final pending =
        tasks.where((t) => t.status == taskAwaitingSettlement).toList()
          ..sort((a, b) {
            final ad = a.deliveredAt ?? _clock();
            final bd = b.deliveredAt ?? _clock();
            return bd.compareTo(ad);
          });
    return [
      for (final t in settled)
        SoloBill(
          task: t,
          title: t.billName,
          amount: t.price,
          status: '已到账',
          timeLabel: _billTimeLabel(t),
          received: true,
        ),
      for (final t in pending)
        SoloBill(
          task: t,
          title: t.billName,
          amount: t.price,
          status: t.id == 'task-logo-tail' ? '待结算（到期催收）' : '待结算',
          timeLabel: _billTimeLabel(t),
          received: false,
        ),
    ];
  }

  int get billsCount => bills.length;

  List<SoloTask> get pendingArrears =>
      tasks.where((t) => t.status == taskAwaitingSettlement).toList()..sort(
        (a, b) =>
            (a.deliveredAt ?? _clock()).compareTo(b.deliveredAt ?? _clock()),
      );

  // ---- task lists ----------------------------------------------------------
  SoloTask? taskById(String? id) {
    if (id == null) return null;
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  List<SoloTask> get upcomingTasks {
    final rows = tasks.where((t) => t.isUpcoming && t.start != null).toList();
    rows.sort((a, b) => a.start!.compareTo(b.start!));
    return rows;
  }

  List<SoloTask> get activeTasks {
    final rows = tasks
        .where(
          (t) =>
              t.status == taskPendingConfirm ||
              t.status == taskScheduled ||
              t.status == taskInProgress ||
              t.status == taskAwaitingSettlement,
        )
        .toList();
    int rank(SoloTask t) => switch (t.status) {
      taskInProgress => 0,
      taskScheduled => 1,
      taskPendingConfirm => 2,
      _ => 3,
    };
    rows.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      final ad = a.start;
      final bd = b.start;
      if (ad != null && bd != null) return ad.compareTo(bd);
      if (ad != null) return -1;
      if (bd != null) return 1;
      return a.id.compareTo(b.id);
    });
    return rows;
  }

  List<SoloTask> get completedTasks {
    final rows = tasks
        .where((t) => t.status == taskSettled || t.status == taskDeclined)
        .toList();
    rows.sort((a, b) {
      final ad = a.paidAt ?? a.deliveredAt ?? _clock();
      final bd = b.paidAt ?? b.deliveredAt ?? _clock();
      return bd.compareTo(ad);
    });
    return rows;
  }

  List<SoloReminder> get sortedReminders =>
      [...reminders]..sort((a, b) => a.at.compareTo(b.at));

  // ---- task state transitions ---------------------------------------------
  SoloTask? confirmTask(String id) {
    final t = taskById(id);
    if (t == null || t.status != taskPendingConfirm) return null;
    t.status = taskScheduled;
    _persist();
    notifyListeners();
    return t;
  }

  SoloTask? declineTask(String id) {
    final t = taskById(id);
    if (t == null || t.status != taskPendingConfirm) return null;
    t.status = taskDeclined;
    _persist();
    notifyListeners();
    return t;
  }

  bool markDelivered(String id) {
    final t = taskById(id);
    if (t == null ||
        (t.status != taskScheduled && t.status != taskInProgress)) {
      return false;
    }
    t.status = taskAwaitingSettlement;
    t.deliveredAt = _clock();
    _persist();
    notifyListeners();
    return true;
  }

  bool markArrearsReceived(String id) {
    final t = taskById(id);
    if (t == null || t.status != taskAwaitingSettlement) return false;
    t.status = taskSettled;
    t.paidAt = _clock();
    _persist();
    notifyListeners();
    return true;
  }

  // ---- helpers for schedule labels ----------------------------------------
  String dayLabel(DateTime d) {
    final now = _clock();
    final a = DateTime(now.year, now.month, now.day);
    final b = DateTime(d.year, d.month, d.day);
    final diff = b.difference(a).inDays;
    if (diff == 0) return '今天';
    if (diff == 1) return '明天';
    if (diff == -1) return '昨天';
    return '${d.month} 月 ${d.day} 日';
  }

  String taskWhen(SoloTask t) {
    if (t.start != null) {
      final end =
          t.end ?? t.start!.add(Duration(minutes: (t.hours * 60).round()));
      return '${dayLabel(t.start!)} ${_hhmm(t.start!)}–${_hhmm(end)}';
    }
    if (t.status == taskAwaitingSettlement && t.deliveredAt != null) {
      return _billTimeLabel(t);
    }
    if (t.status == taskSettled && t.paidAt != null) {
      return _billTimeLabel(t);
    }
    return '时间待定';
  }

  String get minRateText => '¥${minHourlyRate.round()}/h';

  // ---- chat ----------------------------------------------------------------
  String _fmtHours(double h) =>
      h == h.roundToDouble() ? '${h.toInt()}' : h.toStringAsFixed(1);

  String _fmtMoney(num v) {
    final s = v.toStringAsFixed(2);
    final parts = s.split('.');
    final whole = parts[0];
    final out = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
      out.write(whole[i]);
    }
    return '¥$out.${parts[1]}';
  }

  String _timeRange(DateTime a, DateTime b) => '${_hhmm(a)}–${_hhmm(b)}';

  DateTime? _cardDate(SoloChatMessage m, String key) =>
      _date(m.data[key] as String?);

  String _arrearsScript(SoloTask task) =>
      '您好，${task.title}已经按约定交付完成。想跟您确认一下 ${_fmtMoney(task.price)} 的尾款今天方便安排吗？'
      '合同和发票我都准备好了，款项到账后我会把最终源文件与使用规范一起发您。谢谢～';

  SoloChatMessage _addUser(String text) {
    final m = SoloChatMessage(id: _nextId('u'), kind: 'user', text: text);
    chat.add(m);
    return m;
  }

  SoloChatMessage _addAssistant(String text) {
    final m = SoloChatMessage(id: _nextId('a'), kind: 'assistant', text: text);
    chat.add(m);
    return m;
  }

  SoloChatMessage _addCard(String kind, Map<String, dynamic> data) {
    final m = SoloChatMessage(id: _nextId('card'), kind: kind, data: data);
    chat.add(m);
    return m;
  }

  /// Sleep overlays in the UI read `chatBusy`; landing prompts are queued in
  /// the shell and only drain while this is false. The Store itself rejects
  /// re-entrant sends, so a double tap cannot interleave two replies.
  Future<void> submitText(String raw, {String? presetId}) async {
    final text = raw.trim();
    if (text.isEmpty || chatBusy) return;
    chatBusy = true;
    if (chat.isNotEmpty) {
      final last = chat.last;
      if (last.kind == 'opportunity' &&
          last.data['state'] == 'dismissed' &&
          last.data['dismissPending'] == true) {
        skipDismissReason(last.id);
      }
    }
    _addUser(text);
    _persist();
    notifyListeners();
    // Local schedule/ledger/quote answers are deterministic: skip the typing
    // delay and reply immediately without any network call. Only free-form or
    // web-assisted turns get the 420ms thinking beat.
    if (!_hasFastLocalIntent(text, presetId: presetId)) {
      await Future<void>.delayed(const Duration(milliseconds: 420));
    }
    try {
      await _answer(text, presetId: presetId);
    } finally {
      chatBusy = false;
      _persist();
      notifyListeners();
    }
  }

  bool _looksArrears(String t) =>
      t.contains('尾款') ||
      t.contains('待收') ||
      t.contains('催收') ||
      t.contains('催款') ||
      (t.contains('1800') && t.toLowerCase().contains('logo'));

  bool _looksScheduleQuery(String t) {
    final time =
        t.contains('本周') ||
        t.contains('这周') ||
        t.contains('下周') ||
        t.contains('明天') ||
        t.contains('今天') ||
        t.contains('后天') ||
        t.contains('接下来') ||
        t.contains('我的');
    final topic =
        t.contains('排期') ||
        t.contains('日程') ||
        t.contains('安排') ||
        t.contains('空档') ||
        t.contains('可接时间') ||
        t.contains('可接时段') ||
        t.contains('提醒');
    return time && topic;
  }

  bool _looksIncomeQuery(String t) {
    final scope =
        t.contains('本周') ||
        t.contains('这周') ||
        t.contains('本月') ||
        t.contains('这个月') ||
        t.contains('这月') ||
        t.contains('今天') ||
        t.contains('最近') ||
        t.contains('我的') ||
        t.contains('我');
    final topic =
        t.contains('赚了多少') ||
        t.contains('赚多少') ||
        t.contains('收入') ||
        t.contains('到账') ||
        t.contains('进账') ||
        t.contains('可提现') ||
        t.contains('预计');
    return scope && topic;
  }

  /// Match only the three official demo sentences (whitespace-insensitive) or
  /// an explicit presetId. Free-form input must never be hijacked by keywords.
  String? _demoPresetOf(String text, String? presetId) {
    final id = (presetId ?? '').trim().toLowerCase();
    if (id == 'opportunity' || id == 'demo1' || id == 'script1') {
      return 'opportunity';
    }
    if (id == 'guardrail' || id == 'demo2' || id == 'script2') {
      return 'guardrail';
    }
    if (id == 'arrears' || id == 'demo3' || id == 'script3') {
      return 'arrears';
    }
    final t = text.replaceAll(RegExp(r'\s+'), '');
    if (t == demoOpportunityScript.replaceAll(RegExp(r'\s+'), '')) {
      return 'opportunity';
    }
    if (t == demoGuardrailScript.replaceAll(RegExp(r'\s+'), '')) {
      return 'guardrail';
    }
    if (t == demoArrearsScript.replaceAll(RegExp(r'\s+'), '')) {
      return 'arrears';
    }
    return null;
  }

  /// True for deterministic local intents: no LLM, no Bocha, no delay.
  bool _hasFastLocalIntent(String raw, {String? presetId}) {
    if (_demoPresetOf(raw, presetId) != null) return true;
    final t = raw.trim().replaceAll(RegExp(r'\s+'), '');
    return _looksArrears(t) ||
        _looksScheduleQuery(t) ||
        _looksIncomeQuery(t) ||
        t.contains('帮我体检一个报价') ||
        _parseDynamicQuoteText(raw) != null;
  }

  ({double price, double baseHours, double revisions, String title})?
  _parseQuote(String t) {
    final pm = RegExp(r'(\d[\d,]*)\s*(?:元|块)').firstMatch(t);
    if (pm == null) return null;
    final price = double.tryParse(pm.group(1)!.replaceAll(',', ''));
    if (price == null || price <= 0) return null;
    if (t.contains('海报')) return null; // poster requests are guardrail cases
    final hm = RegExp(r'(\d+(?:\.\d+)?)\s*(?:个)?\s*(?:小时|h)').firstMatch(t);
    if (hm == null) return null;
    final hours = double.tryParse(hm.group(1)!) ?? 0;
    if (hours <= 0) return null;
    final rm = RegExp(r'(\d+)\s*轮').firstMatch(t);
    final rounds = rm == null ? 1.0 : double.parse(rm.group(1)!);
    var title = '新报价';
    if (t.contains('详情页')) title = '电商详情页改版';
    if (t.contains('Logo') || t.contains('logo')) title = '品牌 Logo 设计';
    if (t.contains('独立站')) title = '独立站 UI 设计';
    return (price: price, baseHours: hours, revisions: rounds, title: title);
  }

  Future<void> _answer(String text, {String? presetId}) async {
    final t = text.replaceAll(RegExp(r'\s+'), '');
    final preset = _demoPresetOf(text, presetId);
    if (preset == 'opportunity') {
      _answerOpportunity(text);
      return;
    }
    if (preset == 'guardrail') {
      _answerGuardrail();
      return;
    }
    if (preset == 'arrears') {
      _answerArrears();
      return;
    }
    if (_looksIncomeQuery(t) && _looksArrears(t)) {
      _answerIncomeAndArrears();
      return;
    }
    if (_looksArrears(t)) {
      _answerArrears();
      return;
    }
    if (_looksScheduleQuery(t)) {
      _answerSchedule(t);
      return;
    }
    if (_looksIncomeQuery(t)) {
      _answerIncome(t);
      return;
    }
    if (t.contains('帮我体检一个报价')) {
      _addAssistant(
        '把你的报价、预计基础工时和改稿轮数发我，我按你的底线 $minRateText 帮你折算真实有效时薪。'
        '比如“1200 元、3 小时、2 轮改稿”——我会把隐性改稿耗时、底线差距和可用档期一起算给你。',
      );
      return;
    }
    final quote = _parseDynamicQuoteText(text);
    if (quote != null) {
      _answerDynamicQuote(quote);
      return;
    }
    await _answerLlm(text);
  }

  void _answerSchedule(String query) {
    if (query.contains('明天')) {
      _answerTomorrow();
      return;
    }
    final upcoming = upcomingTasks;
    final remindersNow = sortedReminders.where((r) => !r.done).toList();
    final b = StringBuffer(
      '每周可接 ${_fmtHours(delegatedHours)} 小时，已安排 ${_fmtHours(assignedHours)} 小时，'
      '待安排 ${_fmtHours(unassignedHours)} 小时。',
    );
    if (upcoming.isEmpty) {
      b.write('\n接下来还没有已确认的排期，可以把报价发我，我帮你找个合适档期。');
    } else {
      b.write('\n');
      for (final t in upcoming) {
        b.write(
          '\n· ${taskWhen(t)}｜${t.title}｜${t.source} · 折算 ¥${t.hourlyRate.round()}/h',
        );
      }
    }
    for (final r in remindersNow) {
      b.write('\n· 提醒：${dayLabel(r.at)} ${_hhmm(r.at)}｜${r.title}');
    }
    _addAssistant(b.toString());
  }

  void _answerTomorrow() {
    final now = _clock();
    final day = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    final next = day.add(const Duration(days: 1));
    final rows = tasks.where((t) {
      final start = t.start;
      if (start == null) return false;
      if (t.status != taskScheduled &&
          t.status != taskInProgress &&
          t.status != taskPendingConfirm) {
        return false;
      }
      return !start.isBefore(day) && start.isBefore(next);
    }).toList()..sort((a, b) => a.start!.compareTo(b.start!));
    final reminders = sortedReminders
        .where((r) => !r.done && !r.at.isBefore(day) && r.at.isBefore(next))
        .toList();
    final slots = weeklySlots.where((s) => s.weekday == day.weekday).toList();
    final b = StringBuffer('明天（${day.month} 月 ${day.day} 日）');
    if (rows.isEmpty && reminders.isEmpty) {
      b.write('没有已确认的排期。');
    } else {
      b.write('的安排：');
      for (final t in rows) {
        final end =
            t.end ?? t.start!.add(Duration(minutes: (t.hours * 60).round()));
        final pending = t.status == taskPendingConfirm ? '（待你确认）' : '';
        b.write(
          '\n· ${_timeRange(t.start!, end)} ${t.title}｜${t.source} · 折算 ¥${t.hourlyRate.round()}/h$pending',
        );
      }
      for (final r in reminders) {
        b.write('\n· 提醒：${_hhmm(r.at)}｜${r.title}');
      }
    }
    if (slots.isNotEmpty) {
      b.write('\n可接时段：${slots.map((s) => s.range).join('、')}');
    }
    _addAssistant(b.toString());
  }

  void _answerIncome(String query) {
    final pending = pendingBalance;
    if (query.contains('本周') || query.contains('这周')) {
      final received = weekReceived;
      final head = received > 0 ? '本周已到账 ${_fmtMoney(received)}。' : '本周还没有新到账。';
      _addAssistant(
        '$head 本月已到账 ${_fmtMoney(availableBalance)}，目标 ${_fmtMoney(monthlyGoal).replaceAll('.00', '')}，完成 $goalProgress%。'
        '${pending > 0 ? '另有待收尾款 ${_fmtMoney(pending)}，本月预计总计 ${_fmtMoney(expectedTotal)}。' : '目前没有待收尾款，本月预计总计 ${_fmtMoney(expectedTotal)}。'}',
      );
      return;
    }
    _addAssistant(
      '本月已到账 ${_fmtMoney(availableBalance)}，目标 ${_fmtMoney(monthlyGoal).replaceAll('.00', '')}，完成 $goalProgress%。'
      '${pending > 0 ? '另有待收尾款 ${_fmtMoney(pending)}，本月预计总计 ${_fmtMoney(expectedTotal)}。' : '目前没有待收尾款，本月预计总计 ${_fmtMoney(expectedTotal)}。'}'
      '每笔流水都在钱包里，明细 $billsCount 笔。',
    );
  }

  /// Case 3: a compound question asking both monthly income and open tail
  /// payments must answer both in one summary, then show the arrears card.
  void _answerIncomeAndArrears() {
    final pending = pendingBalance;
    final b = StringBuffer(
      '本月已到账 ${_fmtMoney(availableBalance)}，目标 ${_fmtMoney(monthlyGoal).replaceAll('.00', '')}，完成 $goalProgress%。'
      '${pending > 0 ? '另有待收尾款 ${_fmtMoney(pending)}。' : '目前没有待收尾款。'}',
    );
    if (pendingArrears.isEmpty) {
      _addAssistant(b.toString());
      return;
    }
    final detail = pendingArrears
        .map(
          (t) =>
              '${t.title}（${t.client}）${_fmtMoney(t.price)}，${_billTimeLabel(t)}',
        )
        .join('；');
    b.write('待收明细：$detail。催款话术和提醒放在下面的行动卡里，确认后就能设置。');
    _addAssistant(b.toString());
    _addCard('arrears', _arrearsData(pendingArrears.first));
  }

  void _answerArrears() {
    if (pendingArrears.isEmpty) {
      _addAssistant(
        '现在没有待收尾款了。已到账 ${_fmtMoney(availableBalance)}，本月目标完成 $goalProgress%。',
      );
      return;
    }
    final task = pendingArrears.first;
    _addAssistant(
      '我查到这笔待收：${task.title}（${task.client}）尾款 ${_fmtMoney(task.price)}，${_billTimeLabel(task)}。'
      '催款话术和提醒我都放在下面的行动卡里，确认后就能一键设置。',
    );
    _addCard('arrears', _arrearsData(task));
  }

  Map<String, dynamic> _arrearsData(SoloTask task) => {
    'title': '尾款催收行动卡',
    'state': task.reminderAt != null ? 'reminded' : 'open',
    'taskId': task.id,
    'amount': task.price,
    'project': task.title,
    'client': task.client,
    'source': task.source,
    'dueLabel': _billTimeLabel(task),
    'script': _arrearsScript(task),
    'reminderAt': _iso(task.reminderAt),
    'reminderLabel': task.reminderAt == null
        ? ''
        : '${dayLabel(task.reminderAt!)} ${_hhmm(task.reminderAt!)}',
  };

  void _answerGuardrail({double price = 600, double? totalHours}) {
    final total = totalHours ?? 5.0;
    final rate = total <= 0 ? 0.0 : price / total;
    final min = minHourlyRate;
    final gap = min <= 0 ? 0 : ((min - rate) / min * 100).round();
    final requested = _nextSlot(DateTime.saturday, '15:00', '17:00');
    final requestedEnd = requested.add(const Duration(hours: 2));
    final conflict = _conflictAt(requested, requestedEnd);
    final pendingProp = _pendingOpportunityOverlap(requested, requestedEnd);
    final String second;
    if (conflict != null) {
      second =
          '周六 15:00–17:00 与已写入的「${conflict.title}」'
          '${_timeRange(conflict.start!, conflict.end!)} 撞期';
    } else if (pendingProp != null) {
      second =
          '周六 15:00–17:00 与待确认的「${pendingProp.data['taskTitle'] ?? '电商详情页改版'}」提案 '
          '${pendingProp.data['slotLabel'] ?? '周六 14:00–18:30'} 重叠';
    } else {
      second = '周六 15:00–17:00 会挤占你留给深度工作的整块时段，周六 14:00–18:30 的完整档期会被切碎';
    }
    final reasons = [
      '含 2 轮改稿预计 ${_fmtHours(total)}h，折算真实时薪约 ¥${rate.round()}/h，'
          '低于你的 ¥${min.round()}/h 底线 $gap%',
      second,
    ];
    final raise = (total * min).round();
    final script =
        '您好，特别感谢您第一时间想到我！这单周六下午 3 点要交付，时间上我这边已经排了整块客户交付，确实挪不开；'
        '另外 ${price.round()} 元含两轮改稿折算约 ¥${rate.round()}/h，也低于我的接单底线。'
        '如果交期能放到下周一，或预算能调整到 ${_fmtMoney(raise).replaceAll('.00', '')}，我很愿意优先帮您安排。您看哪种更合适？';
    _addAssistant(
      '先别排，这单我建议拦下：含改稿折算只有 ¥${rate.round()}/h，跌破你的 ¥${min.round()}/h 底线，'
      '而且和周六的整块档期也有冲突。原排期我一笔都没动。',
    );
    _addCard('guardrail', {
      'title': '护栏已拦截',
      'state': 'blocked',
      'price': price,
      'totalHours': total,
      'hourlyRate': rate.round(),
      'minRate': min,
      'gapPct': gap,
      'quoteTitle': '${price.round()} 元加急海报单',
      'requestedLabel': '周六 15:00–17:00',
      'reasons': reasons,
      'script': script,
      'scriptShown': false,
    });
  }

  /// A free weekly slot that can hold [hours] and does not overlap any
  /// scheduled work or a still-pending proposal. Returns null if none fits.
  ({DateTime start, DateTime end})? _freeSlotFor(double hours) {
    final need = Duration(minutes: (hours * 60).round());
    for (final slot in sortedWeeklySlots) {
      if (slot.hours + 1e-9 < hours) continue;
      final start = _nextOccurrence(slot);
      final end = start.add(need);
      if (_conflictAt(start, end) != null) continue;
      if (_pendingOpportunityOverlap(start, end) != null) continue;
      return (start: start, end: end);
    }
    return null;
  }

  SoloTask? _conflictAt(DateTime start, DateTime end) {
    for (final t in tasks) {
      if (t.status != taskScheduled &&
          t.status != taskInProgress &&
          t.status != taskPendingConfirm) {
        continue;
      }
      // A pending-confirm task is only a proposed slot; it still counts when
      // its time is being checked for overlap. Declined/delivered do not.
      if (t.start == null || t.end == null) continue;
      if (t.start!.isBefore(end) && start.isBefore(t.end!)) return t;
    }
    return null;
  }

  SoloChatMessage? _pendingOpportunityOverlap(DateTime start, DateTime end) {
    for (final m in chat.reversed) {
      if (m.kind != 'opportunity' || m.data['state'] != 'pending') continue;
      final d = _cardDate(m, 'slotDate');
      if (d == null) continue;
      final s = _at(d, '${m.data['slotStart'] ?? '00:00'}');
      final e = _at(d, '${m.data['slotEnd'] ?? '00:00'}');
      if (s.isBefore(end) && start.isBefore(e)) return m;
    }
    return null;
  }

  void _answerOpportunity(String text) {
    double price = 1200;
    double base = 3;
    double rounds = 2;
    var title = '电商详情页改版';
    var client = '小红书客户';
    var source = '小红书新客';
    var description = '电商详情页视觉改版，含 2 轮改稿；按 4.5 小时真实投入折算。';
    final parsed = _parseQuote(text.replaceAll(RegExp(r'\s+'), ''));
    if (parsed != null) {
      price = parsed.price;
      base = parsed.baseHours;
      rounds = parsed.revisions;
      title = parsed.title;
      client = '新客户';
      source = '新客咨询';
      if (text.contains('小红书')) {
        client = '小红书客户';
        source = '小红书新客';
      }
      description = '按报价、基础工时与改稿轮数折算，待你确认是否写入排期。';
    }
    final revisionHours = rounds * 0.75;
    final total = base + revisionHours;
    final rate = total <= 0 ? 0.0 : price / total;
    if (rate + 1e-9 < minHourlyRate) {
      _answerGuardrail(price: price, totalHours: total);
      return;
    }
    final slot = _freeSlotFor(total);
    if (slot == null) {
      _addAssistant(
        '按你的 $minRateText 底线，这单折算约 ¥${rate.round()}/h，是值得接的；但接下来一周的可接时段排不下 '
        '${_fmtHours(total)} 小时的完整档期。可以调整可接时段，或者告诉我一个更宽的交期。',
      );
      return;
    }
    final rateRounded = rate.round();
    final delta = ((rate - minHourlyRate) / minHourlyRate * 100).round();
    final slotLabel =
        '${weekDayNames[slot.start.weekday]} ${_timeRange(slot.start, slot.end)}';
    _addAssistant(
      '先算一笔明白账：${_fmtMoney(price).replaceAll('.00', '')} ÷ ${_fmtHours(total)}h ≈ ¥$rateRounded/h，'
      '比你的 ¥${minHourlyRate.round()}/h 底线高 $delta%。$slotLabel 目前空闲，刚好放得下。'
      '要不要我写进排期？',
    );
    final card = _addCard('opportunity', {
      'title': '机会体检与排期提案',
      'state': 'pending',
      'price': price,
      'baseHours': base,
      'revisions': rounds.round(),
      'revisionHours': revisionHours,
      'totalHours': total,
      'hourlyRate': rateRounded,
      'deltaPct': delta,
      'minRate': minHourlyRate,
      'slotDate': _iso(slot.start),
      'slotStart': _hhmm(slot.start),
      'slotEnd': _hhmm(slot.end),
      'slotLabel': slotLabel,
      'taskTitle': title,
      'client': client,
      'source': source,
      'description': description,
      'taskId': '',
    });
    if (market != null) unawaited(refreshMarketQuote(card.id));
  }

  /// Dynamic free quote: compute strictly from the user's amount and total
  /// hours, compare against the live minimum rate, then render the right card.
  void _answerDynamicQuote(_QuoteFacts q) {
    final total = q.totalHours;
    final rate = total <= 0 ? 0.0 : q.price / total;
    if (rate + 1e-9 < minHourlyRate) {
      _answerQuoteGuardrail(q);
      return;
    }
    final slot = _freeSlotFor(total);
    if (slot == null) {
      _addAssistant(
        '按你的 $minRateText 底线，这单折算约 ¥${rate.round()}/h，是值得接的；但接下来一周的可接时段排不下 '
        '${_fmtHours(total)} 小时的完整档期。可以调整可接时段，或者告诉我一个更宽的交期。',
      );
      return;
    }
    final rateRounded = rate.round();
    final delta = ((rate - minHourlyRate) / minHourlyRate * 100).round();
    final slotLabel =
        '${weekDayNames[slot.start.weekday]} ${_timeRange(slot.start, slot.end)}';
    _addAssistant(
      '先算一笔明白账：${_fmtMoney(q.price).replaceAll('.00', '')} ÷ ${_fmtHours(total)}h ≈ ¥$rateRounded/h，'
      '比你的 ¥${minHourlyRate.round()}/h 底线高 $delta%。$slotLabel 目前空闲，刚好放得下。'
      '要不要我写进排期？',
    );
    final card = _addCard('opportunity', {
      'title': '机会体检与排期提案',
      'state': 'pending',
      'price': q.price,
      'baseHours': q.baseHours,
      'revisions': q.revisions,
      'revisionHours': q.revisionHours,
      'totalHours': total,
      'hourlyRate': rateRounded,
      'deltaPct': delta,
      'minRate': minHourlyRate,
      'slotDate': _iso(slot.start),
      'slotStart': _hhmm(slot.start),
      'slotEnd': _hhmm(slot.end),
      'slotLabel': slotLabel,
      'taskTitle': q.title,
      'client': q.client,
      'source': q.source,
      'description':
          '按你提供的 ${_fmtMoney(q.price).replaceAll('.00', '')} 与 ${_fmtHours(total)}h 总投入动态折算，待你确认是否写入排期。',
      'taskId': '',
      'dynamic': true,
    });
    if (market != null) unawaited(refreshMarketQuote(card.id));
  }

  /// Quote-specific guardrail. Unlike the fixed poster demo script, every
  /// number/title here comes from the user's own quote — no 周六/海报 defaults.
  void _answerQuoteGuardrail(_QuoteFacts q) {
    final total = q.totalHours;
    final rate = total <= 0 ? 0.0 : q.price / total;
    final min = minHourlyRate;
    final gap = min <= 0 ? 0 : ((min - rate) / min * 100).round();
    final raise = (total * min).round();
    final reasons = [
      '总价 ${_fmtMoney(q.price).replaceAll('.00', '')} ÷ ${_fmtHours(total)}h ≈ ¥${rate.round()}/h，'
          '低于你的 ¥${min.round()}/h 底线 $gap%',
      if (q.revisions > 0)
        '${q.revisions} 轮改稿摊到 ${_fmtHours(total)}h 里，每轮只有约 ${_fmtHours(total / q.revisions)}h；改稿边界偏松，容易继续返工'
      else
        '这单会占用你 ${_fmtHours(total)} 小时，把更值钱的档期挤掉，先守住你的底线',
    ];
    final ask = q.revisions > 0
        ? '如果要按 ${q.revisions} 轮改稿做，建议预算调整到 ${_fmtMoney(raise).replaceAll('.00', '')}，或把改稿收紧到 2 轮'
        : '如果预算能调整到 ${_fmtMoney(raise).replaceAll('.00', '')}';
    final script =
        '您好，感谢你想到我。这单 ${q.price.round()} 元、总投入 ${_fmtHours(total)} 小时，折算约 ¥${rate.round()}/h，'
        '低于我的接单底线 ¥${min.round()}/h。$ask；您看哪种更合适？';
    _addAssistant(
      '先别接，这单我建议拦下：${_fmtMoney(q.price).replaceAll('.00', '')} ÷ ${_fmtHours(total)}h ≈ ¥${rate.round()}/h，'
      '低于你的 ¥${min.round()}/h 底线 $gap%。原排期我一笔都没动。',
    );
    _addCard('guardrail', {
      'title': '护栏已拦截',
      'state': 'blocked',
      'price': q.price,
      'totalHours': total,
      'hourlyRate': rate.round(),
      'minRate': min,
      'gapPct': gap,
      'quoteTitle': '${q.price.round()} 元${q.title}',
      'requestedLabel':
          '总投入 ${_fmtHours(total)}h${q.revisions > 0 ? ' · ${q.revisions} 轮改稿' : ''}',
      'reasons': reasons,
      'script': script,
      'scriptShown': false,
      'dynamic': true,
      'taskTitle': q.title,
      'revisions': q.revisions,
    });
  }

  _QuoteFacts? _factsFromLlmQuoteCard(Map<String, dynamic> card, String text) {
    final parsed = _parseDynamicQuoteText(text);
    final price = (card['price'] as num?)?.toDouble() ?? parsed?.price;
    final total =
        (card['totalHours'] as num?)?.toDouble() ?? parsed?.totalHours;
    if (price == null || total == null || price <= 0 || total <= 0) {
      return null;
    }
    final revisions =
        (card['revisions'] as num?)?.toInt() ?? parsed?.revisions ?? 0;
    final revisionHours = revisions > 0
        ? math.min(total, revisions * 0.75)
        : 0.0;
    final base =
        (card['baseHours'] as num?)?.toDouble() ??
        math.max(0.0, total - revisionHours);
    return _QuoteFacts(
      price: price,
      totalHours: total,
      baseHours: base,
      revisionHours:
          (card['revisionHours'] as num?)?.toDouble() ?? revisionHours,
      revisions: revisions,
      title: '${card['taskTitle'] ?? parsed?.title ?? _inferQuoteTitle(text)}',
      client: '${card['client'] ?? parsed?.client ?? '新客户'}',
      source: '${card['source'] ?? parsed?.source ?? '新客咨询'}',
    );
  }

  Future<void> _answerLlm(String text) async {
    final history = <Map<String, String>>[];
    for (final m in chat) {
      if (m.kind != 'user' && m.kind != 'assistant') continue;
      final c = (m.kind == 'user' ? textForUser(m) : m.text).trim();
      if (c.isEmpty) continue;
      history.add({
        'role': m.kind == 'user' ? 'user' : 'assistant',
        'content': m.kind == 'assistant'
            ? jsonEncode({'reply': c, 'card': null, 'memoryAdd': null})
            : c,
      });
    }
    if (history.length > 10) history.removeRange(0, history.length - 10);
    final client = llm;
    final result = client == null
        ? null
        : await client.reply(history, context: llmContext);
    if (result == null) {
      _addAssistant(
        '这个问题我暂时没连上模型服务。你可以直接问我：看看本周排期、本月赚了多少、有哪笔尾款待收；'
        '或者把报价、工时和改稿轮数发我，我马上帮你体检。',
      );
      return;
    }
    final assistant = _addAssistant(result.reply);
    final memoryAdd = result.memoryAdd;
    if (memoryAdd != null) {
      final addContent = '${memoryAdd['content'] ?? ''}';
      final wasForgotten = forgottenMemories.any(
        (item) => _memoryKey(item) == _memoryKey(addContent),
      );
      // A deleted AI memory must not be resurrected by an old chat echo. Only
      // a fresh, explicit re-declaration from the user may add it back.
      if (!wasForgotten || _userRedeclaredMemory(text, addContent)) {
        final memory = _rememberMemory(
          '${memoryAdd['category'] ?? ''}',
          addContent,
        );
        if (memory != null) {
          assistant.data['memoryAdded'] = {
            'id': memory.id,
            'content': memory.content,
          };
        }
      }
    }
    if (result.sources.isNotEmpty) {
      final cited = _citedIndexes(result.reply);
      final kept = [
        for (final source in result.sources)
          if (cited.contains(source['index'])) source,
      ];
      if (kept.isNotEmpty) assistant.data['sources'] = kept;
    }
    if (result.search != null) assistant.data['search'] = result.search;
    if (!onboarded && result.onboardingPatch != null) {
      assistant.data['onboardingPatch'] = result.onboardingPatch;
      if (deferOnboardingVisuals) {
        // The chat view commits this after the reply bubble has been revealed,
        // so the onboarding card no longer changes before the agent speaks.
        assistant.data['_pendingOnboardingPatch'] = result.onboardingPatch;
      } else {
        final outcome = applyOnboardingPatch(result.onboardingPatch!);
        if (outcome.completed) assistant.data['onboardingCompleted'] = true;
      }
    }
    final card = result.card;
    if (card != null) {
      final kind = card['type'];
      if (kind == 'opportunity') {
        _appendLlmOpportunity(card, text);
      } else if (kind == 'arrears' && pendingArrears.isNotEmpty) {
        _addCard('arrears', _arrearsData(pendingArrears.first));
      } else if (kind == 'guardrail') {
        final facts = _factsFromLlmQuoteCard(card, text);
        if (facts != null) _answerQuoteGuardrail(facts);
      }
    }
  }

  String textForUser(SoloChatMessage m) {
    if (m.fromUser) return m.text;
    return m.text;
  }

  void _appendLlmOpportunity(Map<String, dynamic> card, String text) {
    final price = (card['price'] as num?)?.toDouble();
    final total = (card['totalHours'] as num?)?.toDouble();
    if (price == null || total == null || price <= 0 || total <= 0) return;
    final rate = price / total;
    if (rate + 1e-9 < minHourlyRate) {
      final facts = _factsFromLlmQuoteCard(card, text);
      if (facts != null) _answerQuoteGuardrail(facts);
      return;
    }
    final slot = _freeSlotFor(total);
    if (slot == null) return;
    final title = '${card['taskTitle'] ?? '新报价'}';
    final message = _addCard('opportunity', {
      'title': '机会体检与排期提案',
      'state': 'pending',
      'price': price,
      'baseHours': (card['baseHours'] as num?)?.toDouble() ?? total,
      'revisions': (card['revisions'] as num?)?.toInt() ?? 0,
      'revisionHours': (card['revisionHours'] as num?)?.toDouble() ?? 0,
      'totalHours': total,
      'hourlyRate': rate.round(),
      'deltaPct': ((rate - minHourlyRate) / minHourlyRate * 100).round(),
      'minRate': minHourlyRate,
      'slotDate': _iso(slot.start),
      'slotStart': _hhmm(slot.start),
      'slotEnd': _hhmm(slot.end),
      'slotLabel':
          '${weekDayNames[slot.start.weekday]} ${_timeRange(slot.start, slot.end)}',
      'taskTitle': title,
      'client': '${card['client'] ?? '新客户'}',
      'source': '${card['source'] ?? '新客咨询'}',
      'description': '${card['description'] ?? '自由问答生成的机会提案，确认后写入排期。'}',
      'taskId': '',
    });
    if (market != null) unawaited(refreshMarketQuote(message.id));
  }

  /// Ask the Bocha market tool for a live benchmark and fold the result into
  /// the opportunity card. Loading/ok/no_samples/error are all card state, so
  /// a reload never loses the evidence or source URLs.
  Future<void> refreshMarketQuote(String messageId) async {
    final m = _messageById(messageId);
    if (m == null || m.kind != 'opportunity') return;
    final current = m.data['market'];
    if (current is Map && current['status'] == 'loading') return;
    final token = (m.data['_marketToken'] as int? ?? 0) + 1;
    m.data['_marketToken'] = token;
    m.data['market'] = {'status': 'loading'};
    _persist();
    notifyListeners();
    final client = market;
    if (client == null) {
      m.data['market'] = {
        'status': 'error',
        'error': 'market_not_configured',
        'message': '实时核价服务还没有连接，请稍后再试',
      };
      _persist();
      notifyListeners();
      return;
    }
    final reply = await client.quote({
      'taskTitle': '${m.data['taskTitle'] ?? '新报价'}',
      'price': m.data['price'] ?? 0,
      'baseHours': m.data['baseHours'] ?? 0,
      'revisions': m.data['revisions'] ?? 0,
      'totalHours': m.data['totalHours'] ?? 0,
      'hourlyRate': m.data['hourlyRate'] ?? 0,
      'minRate': m.data['minRate'] ?? minHourlyRate,
    });
    final latest = _messageById(messageId);
    if (latest == null || latest.data['_marketToken'] != token) return;
    if (reply.quote != null) {
      final quote = Map<String, dynamic>.from(reply.quote!);
      final status = '${quote['status'] ?? 'ok'}';
      quote['status'] = status == 'ok' ? 'ok' : 'no_samples';
      if ('${quote['fetchedAt'] ?? ''}'.isEmpty) {
        quote['fetchedAt'] = DateTime.now().toUtc().toIso8601String();
      }
      latest.data['market'] = quote;
    } else {
      latest.data['market'] = {
        'status': 'error',
        'error': reply.error ?? 'market_unavailable',
        'message': reply.message ?? '实时行情暂时不可用，请稍后重试',
        if (reply.upstreamStatus != null)
          'upstreamStatus': reply.upstreamStatus,
      };
    }
    _persist();
    notifyListeners();
  }

  // ---- dynamic leaning memory ---------------------------------------------
  Set<int> _citedIndexes(String reply) => {
    for (final m in RegExp(r'\[(\d{1,2})\]').allMatches(reply))
      if (int.tryParse(m.group(1)!) case final n? when n > 0) n,
  };

  String _memoryKey(String text) =>
      text.replaceAll(RegExp(r'[\s，。,.、；;：:！!？?]'), '').toLowerCase();

  void _forgetMemoryContent(String content) {
    final key = _memoryKey(content);
    if (key.isEmpty) return;
    forgottenMemories.removeWhere((item) => _memoryKey(item) == key);
    forgottenMemories.add(content);
    while (forgottenMemories.length > 10) {
      forgottenMemories.removeAt(0);
    }
  }

  void _unforgetMemoryContent(String content) {
    final key = _memoryKey(content);
    if (key.isEmpty) return;
    forgottenMemories.removeWhere((item) => _memoryKey(item) == key);
  }

  /// True when the current user turn itself re-declares the deleted memory
  /// (not merely the model echoing an old chat turn). Allows a re-add then.
  bool _userRedeclaredMemory(String userText, String content) {
    final user = _memoryKey(userText);
    final mem = _memoryKey(content);
    if (mem.isEmpty) return false;
    if (user.contains(mem)) return true;
    final chars = mem.split('');
    if (chars.length < 4) return false;
    final grams = <String>{
      for (var i = 0; i < chars.length - 1; i++) chars[i] + chars[i + 1],
    };
    if (grams.isEmpty) return false;
    final hits = grams.where(user.contains).length;
    return hits / grams.length >= 0.6;
  }

  /// Add one memory (from memoryAdd or a dismissal reason). Deduplicates on
  /// normalized content and clamps content to 28 characters.
  SoloMemory? _rememberMemory(
    String category,
    String content, {
    String source = 'ai',
  }) {
    if (category != 'skill' && category != 'habit' && category != 'avoid') {
      return null;
    }
    var text = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) return null;
    if (text.runes.length > 28) {
      text = String.fromCharCodes(text.runes.take(28));
    }
    final key = text.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    for (final existing in learnedMemory) {
      if (existing.content.replaceAll(RegExp(r'\s+'), '').toLowerCase() ==
          key) {
        _unforgetMemoryContent(existing.content);
        return existing;
      }
    }
    final memory = SoloMemory(
      id: _nextId('mem'),
      category: category,
      content: text,
      source: source,
    );
    learnedMemory.add(memory);
    _unforgetMemoryContent(memory.content);
    return memory;
  }

  /// Undo the memory hint shown under one AI reply.
  bool undoMemoryAdded(String messageId) {
    final m = _messageById(messageId);
    if (m == null) return false;
    final added = m.data['memoryAdded'];
    if (added is! Map) return false;
    final id = '${added['id'] ?? ''}';
    for (final memory in learnedMemory) {
      if (memory.id == id && memory.source == 'ai') {
        _forgetMemoryContent(memory.content);
      }
    }
    learnedMemory.removeWhere((memory) => memory.id == id);
    m.data.remove('memoryAdded');
    m.data['memoryUndone'] = true;
    _persist();
    notifyListeners();
    return true;
  }

  /// Delete a memory from the "我的接活偏好" card (× button); also hide any hint
  /// referencing it in chat.
  bool removeLearnedMemory(String id) {
    final index = learnedMemory.indexWhere((memory) => memory.id == id);
    if (index < 0) return false;
    final removed = learnedMemory[index];
    if (removed.source == 'ai') _forgetMemoryContent(removed.content);
    learnedMemory.removeAt(index);
    for (final m in chat) {
      final added = m.data['memoryAdded'];
      if (added is Map && '${added['id']}' == id) {
        m.data.remove('memoryAdded');
        m.data['memoryUndone'] = true;
      }
      if ('${m.data['dismissMemoryId'] ?? ''}' == id) {
        m.data.remove('dismissReason');
        m.data.remove('dismissMemoryId');
        m.data.remove('dismissMemoryContent');
      }
    }
    _persist();
    notifyListeners();
    return true;
  }

  /// Optional reason after tapping 暂不安排. Picking one writes an avoid memory
  /// (deduplicated) and leaves the original dismissal intact.
  bool addDismissReason(String messageId, String reason) {
    if (!dismissMemoryReasons.contains(reason)) return false;
    final m = _messageById(messageId);
    if (m == null ||
        m.kind != 'opportunity' ||
        m.data['state'] != 'dismissed') {
      return false;
    }
    if (m.data['dismissReason'] == reason) return false;
    final previous = '${m.data['dismissMemoryId'] ?? ''}';
    if (previous.isNotEmpty) {
      learnedMemory.removeWhere((memory) => memory.id == previous);
    }
    final memory = _rememberMemory('avoid', reason, source: 'dismiss');
    if (memory == null) return false;
    final wasPending = m.data['dismissPending'] == true;
    m.data['dismissReason'] = reason;
    m.data['dismissMemoryId'] = memory.id;
    m.data['dismissMemoryContent'] = memory.content;
    m.data['dismissPending'] = false;
    if (wasPending || m.data['dismissConfirmed'] != true) {
      m.data['dismissConfirmed'] = true;
      _addAssistant('好，这单先不安排，你的原排期保持不变。');
    }
    _persist();
    notifyListeners();
    return true;
  }

  // ---- card actions --------------------------------------------------------
  SoloChatMessage? _messageById(String id) {
    for (final m in chat) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Writes the proposed Saturday slot into the real task list. The card
  /// flips to 已写入周六排期, and 日程/任务 immediately contain the new task.
  bool confirmOpportunity(String messageId) {
    final m = _messageById(messageId);
    if (m == null || m.kind != 'opportunity') return false;
    if (m.data['state'] != 'pending') return false;
    final d = _cardDate(m, 'slotDate');
    if (d == null) return false;
    final start = _at(d, '${m.data['slotStart'] ?? '00:00'}');
    final end = _at(d, '${m.data['slotEnd'] ?? '00:00'}');
    if (!start.isAfter(_clock())) return false;
    if (_conflictAt(start, end) != null) return false;
    final total = (m.data['totalHours'] as num?)?.toDouble() ?? 4.5;
    final price = (m.data['price'] as num?)?.toDouble() ?? 1200;
    final task = SoloTask(
      id: _nextId('task'),
      title: '${m.data['taskTitle'] ?? '电商详情页改版'}',
      client: '${m.data['client'] ?? '小红书客户'}',
      source: '${m.data['source'] ?? '小红书新客'}',
      description: '${m.data['description'] ?? ''}',
      price: price,
      hours: total,
      hourlyRate: (price / total).roundToDouble(),
      status: taskScheduled,
      start: start,
      end: end,
    );
    tasks.add(task);
    m.data['state'] = 'confirmed';
    m.data['taskId'] = task.id;
    _addAssistant(
      '好，已写入周六排期：${m.data['slotLabel']} · ${task.title}。'
      '日程和任务两边都同步了，点「查看详情」就能看到这一单。',
    );
    _persist();
    notifyListeners();
    return true;
  }

  bool dismissOpportunity(String messageId) {
    final m = _messageById(messageId);
    if (m == null || m.kind != 'opportunity' || m.data['state'] != 'pending') {
      return false;
    }
    m.data['state'] = 'dismissed';
    // Expand the optional reason chips first; the confirmation bubble arrives
    // only after a reason is picked or the chips are skipped, so auto-scroll
    // cannot push the chips out of view.
    m.data['dismissPending'] = true;
    m.data['dismissReason'] = '';
    m.data['dismissConfirmed'] = false;
    _persist();
    notifyListeners();
    return true;
  }

  /// Skip the optional “暂不安排” reason; appends the confirmation bubble.
  bool skipDismissReason(String messageId) {
    final m = _messageById(messageId);
    if (m == null ||
        m.kind != 'opportunity' ||
        m.data['state'] != 'dismissed' ||
        m.data['dismissPending'] != true) {
      return false;
    }
    m.data['dismissPending'] = false;
    m.data['dismissConfirmed'] = true;
    _addAssistant('好，这单先不安排，你的原排期保持不变。');
    _persist();
    notifyListeners();
    return true;
  }

  bool showGuardrailScript(String messageId) {
    final m = _messageById(messageId);
    if (m == null || m.kind != 'guardrail') return false;
    if (m.data['scriptShown'] == true) return false;
    final script = '${m.data['script'] ?? ''}'.trim();
    m.data['scriptShown'] = true;
    m.data['state'] = 'script';
    // Agent speaks first; the chat UI holds the card's expansion until this
    // bubble has finished revealing.
    _addAssistant(
      script.isEmpty
          ? '好，拒单话术我帮你拟好了，放在上面的卡片里，可以直接复制。'
          : '好，拒单话术我帮你拟好了，放在上面的卡片里，可以直接复制：\n\n$script',
    );
    _persist();
    notifyListeners();
    return true;
  }

  bool keepGuardrail(String messageId) {
    final m = _messageById(messageId);
    if (m == null || m.kind != 'guardrail') return false;
    if (m.data['state'] == 'kept') return false;
    m.data['state'] = 'kept';
    _addAssistant(
      m.data['dynamic'] == true
          ? '好，这单不接，原排期保持不变，也没有写进日程。'
          : '好，原排期保持不变，这单没有写入日程，也没有动你的周六档期。',
    );
    _persist();
    notifyListeners();
    return true;
  }

  /// Adds a real reminder at tomorrow 10:00 for the Logo tail (or the first
  /// pending arrear) and marks the card as 已设提醒.
  bool addArrearsReminder(String messageId) {
    final m = _messageById(messageId);
    if (m == null || m.kind != 'arrears') return false;
    final task =
        taskById(m.data['taskId'] as String?) ??
        (pendingArrears.isNotEmpty ? pendingArrears.first : null);
    if (task == null) return false;
    if (task.status == taskSettled) {
      m.data['state'] = 'paid';
      _persist();
      notifyListeners();
      return false;
    }
    if (task.reminderAt != null) {
      m.data['state'] = 'reminded';
      _persist();
      notifyListeners();
      return true;
    }
    final at = _tomorrowAt(10);
    task.reminderAt = at;
    reminders.removeWhere((r) => r.taskId == task.id);
    reminders.add(
      SoloReminder(
        id: _nextId('rem'),
        taskId: task.id,
        title: '催收提醒 · ${task.billName}',
        detail: '${task.client} · ${_fmtMoney(task.price)} 尾款',
        at: at,
      ),
    );
    m.data['state'] = 'reminded';
    m.data['reminderAt'] = _iso(at);
    m.data['reminderLabel'] = '${dayLabel(at)} ${_hhmm(at)}';
    _addAssistant(
      '好，已设提醒：${dayLabel(at)} ${_hhmm(at)}，催收「${task.billName}」'
      '${_fmtMoney(task.price)}。提醒会出现在日程里，到点我也记着。',
    );
    _persist();
    notifyListeners();
    return true;
  }

  /// Snapshot sent to the DeepSeek proxy on every free-form request. The
  /// prompt quotes these exact figures instead of inventing numbers.
  Map<String, dynamic> get llmContext => {
    'user': {'name': name, 'role': role, 'credit': '$credit/$creditMax'},
    'baseline': {
      'minHourlyRate': minHourlyRate,
      'redLines': redLines,
      'skills': skills,
    },
    'weeklyCapacity': {
      'delegatedHours': delegatedHours,
      'assignedHours': assignedHours,
      'unassignedHours': unassignedHours,
      'slots': [
        for (final s in sortedWeeklySlots) {'label': s.label, 'hours': s.hours},
      ],
    },
    'ledger': {
      'monthlyGoal': monthlyGoal,
      'monthlyReceived': availableBalance,
      'pendingBalance': pendingBalance,
      'expectedTotal': expectedTotal,
      'progressPct': goalProgress,
      'bills': [
        for (final b in bills)
          {
            'title': b.title,
            'amount': b.amount,
            'status': b.status,
            'timeLabel': b.timeLabel,
          },
      ],
    },
    'pendingArrears': [
      for (final t in pendingArrears)
        {
          'taskId': t.id,
          'project': t.title,
          'client': t.client,
          'amount': t.price,
          'status': '待结算',
          'delivered': _billTimeLabel(t),
        },
    ],
    'upcoming': [
      for (final t in upcomingTasks)
        {
          'taskId': t.id,
          'title': t.title,
          'time': taskWhen(t),
          'client': t.client,
          'source': t.source,
          'hourlyRate': t.hourlyRate,
          'price': t.price,
          'status': taskStatusLabel(t.status),
        },
    ],
    'reminders': [
      for (final r in sortedReminders)
        {'title': r.title, 'at': _iso(r.at), 'done': r.done},
    ],
    'learnedMemory': [
      for (final m in learnedMemory)
        {'category': m.category, 'content': m.content},
    ],
    'forgottenMemories': [...forgottenMemories],
    'onboardingCompleted': onboarded,
    'onboarding': {
      'completed': onboarded,
      'filledFields': [
        if (onboardingFilled.contains('skills')) 'skills',
        if (onboardingFilled.contains('time')) 'timeText',
        if (onboardingFilled.contains('rate')) 'minHourlyRate',
        if (onboardingFilled.contains('reds')) 'rejectRules',
      ],
      'step': onboardingStep + 1,
      'currentValues': {
        'skills': skills,
        'minHourlyRate': minHourlyRate,
        'rejectRules': redLines,
        'timeText': weeklySlotsSummary,
      },
    },
  };
}

/// Bridge the original free time grid ([Availability], Monday=0 half-hour
/// sets) and the Store's canonical recurring [WeeklySlot] list (Monday=1).
Availability weeklyAvailabilityFromSlots(List<WeeklySlot> slots) =>
    Availability.fromJson({
      'weekly': [
        for (final s in slots)
          {'weekday': s.weekday, 'start': s.start, 'end': s.end},
      ],
    });

List<WeeklySlot> slotsFromAvailability(Availability availability) {
  final json = availability.toJson();
  final weekly = (json['weekly'] as List? ?? const [])
      .whereType<Map<Object?, Object?>>()
      .toList();
  return [
    for (final item in weekly)
      WeeklySlot(
        weekday: (item['weekday'] as num).toInt(),
        start: '${item['start']}',
        end: '${item['end']}',
      ),
  ]..sort((a, b) => a.weekday.compareTo(b.weekday));
}

/// The original selector requires every contiguous run to be at least 2h.
bool availabilityHasShortRuns(Availability availability) {
  for (final day in availability.weekdays) {
    for (final run in halfRuns(availability.halves[day]!)) {
      if (run.$2 - run.$1 < 4) return true;
    }
  }
  return false;
}

/// The app-wide singleton. Constructed at import time; on web it restores
/// synchronously from localStorage before the first widget is built.
final SoloStore soloStore = SoloStore();
