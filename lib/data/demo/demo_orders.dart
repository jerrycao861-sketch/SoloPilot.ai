import 'dart:convert';

import '../../domain/models/session.dart';
import 'demo_tasks.dart';

/// Generates the task-detail pages the recordings never captured.
///
/// The recordings only contain two complete order details, but their cards can
/// open many more tasks. This builder fills the gaps from the task rows and the
/// page order summaries, using the two recorded details as templates.
class DemoOrderDetails {
  DemoOrderDetails._();

  static const _keyPrefix = 'orderDetail?scheduleId=';

  static void fill(
    Json pages,
    DemoTaskIndex index,
    Json places, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final active = _template(pages, completed: false);
    final done = _template(pages, completed: true);
    if (active == null && done == null) return;

    final existing = <String>{
      for (final key in pages.keys)
        if (key.startsWith(_keyPrefix)) key.substring(_keyPrefix.length),
    };
    final orderIds = <String>{};
    for (final order in _maps(pages['orders'])) {
      final id = order['id'];
      if (id is! String || id.isEmpty) continue;
      orderIds.add(id);
      if (existing.contains(id)) continue;
      final summary = _copy(order) as Json;
      final completed = _isDone(summary);
      final template = completed ? done ?? active : active ?? done;
      if (template == null) continue;
      pages['$_keyPrefix$id'] = _build(
        summary: summary,
        template: template,
        completed: completed,
        now: current,
      );
      existing.add(id);
    }

    for (final task in index.tasks.values) {
      if (existing.contains(task.id) || orderIds.contains(task.id)) continue;
      final summary = _summaryFromTask(task, places, current);
      final completed = _isDone(summary);
      final template = completed ? done ?? active : active ?? done;
      if (template == null) continue;
      pages['$_keyPrefix${task.id}'] = _build(
        summary: summary,
        template: template,
        completed: completed,
        now: current,
      );
      existing.add(task.id);
    }
  }

  static Json? _template(Json pages, {required bool completed}) {
    final wanted = completed ? 'completed' : 'active';
    for (final entry in pages.entries) {
      if (!entry.key.startsWith(_keyPrefix)) continue;
      final value = entry.value;
      if (value is! Map<String, dynamic> || value['status'] != wanted) continue;
      final detail = value['detail'];
      if (detail is! Map<String, dynamic> || detail['online'] == true) continue;
      return value;
    }
    return null;
  }

  static Json _build({
    required Json summary,
    required Json template,
    required bool completed,
    required DateTime now,
  }) {
    final requirements = summary['requirements'] is Map<String, dynamic>
        ? summary['requirements'] as Map<String, dynamic>
        : <String, dynamic>{};
    final address = requirements['address'] is Map<String, dynamic>
        ? requirements['address'] as Map<String, dynamic>
        : <String, dynamic>{};
    final view = summary['view'] is Map<String, dynamic>
        ? summary['view'] as Map<String, dynamic>
        : <String, dynamic>{};
    final schedule = _scheduleFromOrder(summary, now);
    final title = _text(summary['title']).isEmpty
        ? '演示任务'
        : _text(summary['title']);

    final addressDetail = _text(address['detail']);
    final region = _text(address['region']);
    final brand = _text(requirements['brand']);
    final fullAddress = '${region.replaceAll(' ', '')}$addressDetail';
    final viewStatus = view['status'] is Map<String, dynamic>
        ? Json.from(view['status'] as Map)
        : {
            'text': completed ? '已完成' : '待开始',
            'tone': completed ? 'success' : 'primary',
          };
    final net = _number(view['earn']) ?? _number(summary['total']) ?? 0;
    final gross = _number(summary['total']) ?? net;
    final timeLabel = _text(view['when']).isEmpty
        ? _text(summary['time'])
        : _text(view['when']);
    final distance = _distance(summary);

    final detail = _copy(template['detail']) as Json;
    detail['status'] = viewStatus;
    detail['date'] = timeLabel;
    detail['address'] = addressDetail;
    detail['fullAddress'] = fullAddress;
    detail['brand'] = brand;
    detail['distance'] = distance;
    detail['locked'] = false;
    detail['closed'] = false;
    detail['canCancel'] = false;
    detail['created'] =
        _formatMillis(summary['created']) ?? _text(detail['created']);
    detail['phone'] = _text(address['phone']).isEmpty
        ? _text(detail['phone'])
        : _text(address['phone']);
    detail.remove('review');
    if (_review(summary, brand) case final review?) {
      detail['review'] = review;
    }
    detail['amount'] = {
      'net': net,
      'rows': [
        ['任务金额', gross, ''],
        ['平台补贴', 0, '+'],
        ['预估个税', 0, '–'],
      ],
    };
    detail['steps'] = _steps(
      templateDetail: detail,
      title: title,
      timeLabel: timeLabel,
      fullAddress: fullAddress,
      schedule: schedule,
      net: net,
    );

    final result = _copy(summary) as Json;
    result['detail'] = detail;
    return result;
  }

  static List<Object?> _steps({
    required Json templateDetail,
    required String title,
    required String timeLabel,
    required String fullAddress,
    required ({String date, String start, String end}) schedule,
    required num net,
  }) {
    final source = templateDetail['steps'];
    if (source is! List) return const [];
    final steps = <Object?>[];
    for (var i = 0; i < source.length; i++) {
      final raw = source[i];
      if (raw is! Map<String, dynamic>) continue;
      final step = _copy(raw) as Json;
      step.remove('action');
      step.remove('countdown');
      step.remove('time');
      step.remove('done');
      if (step.containsKey('caption') || i == 0) {
        step['caption'] = fullAddress;
      }
      final evidence = step['evidence'];
      if (evidence is Map<String, dynamic>) {
        final sheet = _copy(evidence) as Json;
        sheet['task'] = title;
        sheet['date'] = timeLabel;
        sheet['start'] = schedule.start;
        sheet['end'] = schedule.end;
        sheet['location'] = fullAddress;
        final duration = _duration(schedule.start, schedule.end);
        if (duration.isNotEmpty) sheet['duration'] = duration;
        step['evidence'] = sheet;
      }
      if (step.containsKey('settled')) step['settled'] = net;
      steps.add(step);
    }
    return steps;
  }

  static Json? _review(Json summary, String brand) {
    final reviews = summary['reviews'];
    if (reviews is! Map<String, dynamic>) return null;
    final client = reviews['client'];
    if (client is! Map<String, dynamic> || client['score'] is! num) return null;
    return {
      'score': client['score'],
      'content': _text(client['text']),
      'by': brand,
    };
  }

  static Json _summaryFromTask(DemoTask task, Json places, DateTime now) {
    final schedule = _parseSchedule(task.time, now);
    final net = _money(task.pay);
    final shop = _shop(task.shop);
    final home = _homeAddress(places);
    final completed = _looksDone(task.status);
    final title = task.title.isEmpty ? '演示任务' : task.title;
    final statusText = task.status.isEmpty
        ? (completed ? '已完成' : '待开始')
        : task.status;
    final nowMs = now.millisecondsSinceEpoch;
    final startAt = _startMillis(schedule, nowMs);
    final address = {
      'name': '任务负责人',
      'phone': home.phone,
      'region': home.region,
      'detail': home.detail,
      'tag': shop.brand.isEmpty ? title : shop.brand,
    };
    final requirements = {
      'brand': shop.brand.isEmpty ? title : shop.brand,
      'brief': '按任务要求完成现场服务，提交结果后等待负责人验收。',
      'files': <Object?>[],
      'address': address,
      'schedule': {
        'date': schedule.date,
        'start': schedule.start,
        'end': schedule.end,
      },
    };
    final view = {
      'stage': completed ? 'done' : 'ready',
      'startAt': startAt,
      'recentAt': nowMs,
      'earn': net,
      'when': task.time,
      'place': task.shop.isEmpty ? home.detail : task.shop,
      'note': null,
      'status': {'text': statusText, 'tone': completed ? 'success' : 'primary'},
    };
    return {
      'id': task.id,
      'serviceId': 's16',
      'title': title,
      'cover': task.cover.isEmpty ? 'retail-promo' : task.cover,
      'provider': '周屿',
      'deliveryMode': 'onsite',
      'client': '任务负责人',
      'clientContact': '',
      'tier': {
        'name': '任务履约',
        'price': net,
        'days': 1,
        'concepts': 1,
        'revisions': 0,
        'items': ['按任务要求完成现场服务'],
      },
      'addons': <Object?>[],
      'total': net,
      'fee': 0,
      'days': 1,
      'status': completed ? 'completed' : 'active',
      'created': nowMs,
      'paid': nowMs,
      'started': startAt,
      'requirements': requirements,
      'deliveries': <Object?>[],
      'reviews': <String, dynamic>{},
      'messages': <Object?>[],
      'events': [
        {'text': 'AI 助理已安排任务', 'at': nowMs},
      ],
      'fulfillment': {
        'step': 0,
        'completedAt': <Object?>[],
        'messages': <Object?>[],
      },
      'punches': <String, dynamic>{},
      'assistantDemo': {
        'key': 'demo',
        'generatedAt': nowMs,
        'transitMinutes': 15,
        'distance': shop.distance,
      },
      'pool': false,
      'view': view,
    };
  }

  static ({String date, String start, String end}) _scheduleFromOrder(
    Json summary,
    DateTime now,
  ) {
    final requirements = summary['requirements'];
    final schedule = requirements is Map<String, dynamic>
        ? requirements['schedule']
        : null;
    if (schedule is Map<String, dynamic>) {
      final date = _text(schedule['date']);
      final start = _text(schedule['start']);
      final end = _text(schedule['end']);
      if (date.isNotEmpty) return (date: date, start: start, end: end);
    }
    final view = summary['view'];
    final label = view is Map<String, dynamic> ? _text(view['when']) : '';
    return _parseSchedule(label, now);
  }

  static ({String date, String start, String end}) _parseSchedule(
    String label,
    DateTime now,
  ) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime date = today;
    final iso = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(label);
    final chinese = RegExp(r'(\d{1,2})月(\d{1,2})日').firstMatch(label);
    if (iso != null) {
      date = DateTime(
        int.parse(iso[1]!),
        int.parse(iso[2]!),
        int.parse(iso[3]!),
      );
    } else if (chinese != null) {
      date = DateTime(now.year, int.parse(chinese[1]!), int.parse(chinese[2]!));
    } else if (label.contains('明天')) {
      date = today.add(const Duration(days: 1));
    } else if (label.contains('后天')) {
      date = today.add(const Duration(days: 2));
    }

    final range = RegExp(r'(\d{1,2}:\d{2})\s*[～–—~－-]\s*(\d{1,2}:\d{2})')
        .firstMatch(label);
    return (
      date:
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}',
      start: range?[1] ?? '',
      end: range?[2] ?? '',
    );
  }

  static String _distance(Json summary) {
    final assistant = summary['assistantDemo'];
    if (assistant is! Map<String, dynamic>) return '';
    final distance = _text(assistant['distance']);
    if (distance.isEmpty) return '';
    final transit = _number(assistant['transitMinutes']);
    return transit == null
        ? '距我 $distance'
        : '距我 $distance · 公交预计 ${transit.toInt()} 分钟';
  }

  static ({String region, String detail, String phone}) _homeAddress(
    Json places,
  ) {
    final list = _maps(places['places']);
    final place = list.isEmpty ? null : list.first;
    final district = _text(place?['district']);
    final street = _text(place?['street']);
    final name = _text(place?['name']);
    final detail = [street, name].where((part) => part.isNotEmpty).join(' ');
    return (
      region: '上海市 上海市 ${district.isEmpty ? '云川区' : district}',
      detail: detail.isEmpty ? '云川区' : detail,
      phone: '13900001234',
    );
  }

  static ({String brand, String distance}) _shop(String shop) {
    final parts = shop.split(' · ');
    return (
      brand: parts.isEmpty ? '' : parts.first,
      distance: parts.length > 1 ? parts.sublist(1).join(' · ') : '',
    );
  }

  static bool _looksDone(String status) =>
      status.contains('完成') || status.contains('结算');

  static String _duration(String start, String end) {
    final a = _minutes(start);
    final b = _minutes(end);
    if (a == null || b == null || b <= a) return '';
    final minutes = b - a;
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '$rest 分钟';
    if (rest == 0) return '$hours 小时';
    return '$hours 小时 $rest 分钟';
  }

  static int? _minutes(String clock) {
    final parts = clock.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return hour * 60 + minute;
  }

  static int _startMillis(
    ({String date, String start, String end}) schedule,
    int fallback,
  ) {
    if (schedule.date.isEmpty || schedule.start.isEmpty) return fallback;
    final parsed = DateTime.tryParse('${schedule.date}T${schedule.start}:00');
    return parsed?.millisecondsSinceEpoch ?? fallback;
  }

  static String? _formatMillis(Object? value) {
    if (value is! num) return null;
    final date = DateTime.fromMillisecondsSinceEpoch(value.toInt());
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}:${two(date.second)}';
  }

  static num _money(String text) {
    final match = RegExp(r'\d+(?:\.\d+)?').firstMatch(text);
    return match == null ? 0 : num.parse(match[0]!);
  }

  static num? _number(Object? value) => value is num ? value : null;

  static String _text(Object? value) => value is String ? value : '';

  static bool _isDone(Json summary) {
    if (summary['status'] == 'completed') return true;
    final view = summary['view'];
    return view is Map<String, dynamic> &&
        (view['stage'] == 'done' || view['stage'] == 'paid');
  }

  static List<Map<String, dynamic>> _maps(Object? value) => value is List
      ? [
          for (final item in value)
            if (item is Map<String, dynamic>) item,
        ]
      : const [];

  static Object? _copy(Object? value) =>
      value == null ? null : jsonDecode(jsonEncode(value));
}
