import 'session.dart';

/// Weekday characters, Monday first.
const dayNames = ['一', '二', '三', '四', '五', '六', '日'];

/// The days the time sheet offers dates for, starting today.
const windowDays = 30;

final _clock = RegExp(r'^([01]\d|2[0-4]):([03]0)$');

int? _half(Object? clock) {
  final match = clock is String ? _clock.firstMatch(clock) : null;
  if (match == null) return null;
  final half = int.parse(match[1]!) * 2 + int.parse(match[2]!) ~/ 30;
  return half <= 48 ? half : null;
}

String _clockOf(int half) =>
    '${(half ~/ 2).toString().padLeft(2, '0')}:${half.isOdd ? '30' : '00'}';

/// Consecutive half hours as `[start, end)` half indexes.
List<(int, int)> halfRuns(Iterable<int> halves) {
  final sorted = halves.toSet().toList()..sort();
  final out = <(int, int)>[];
  for (final h in sorted) {
    if (out.isNotEmpty && out.last.$2 == h) {
      out.last = (out.last.$1, h + 1);
    } else {
      out.add((h, h + 1));
    }
  }
  return out;
}

/// Half hours chosen per scope: a weekday (0 is Monday) or a `YYYY-MM-DD` date.
///
/// Reads and writes the contract's `{weekly: [{weekday, start, end}], dates: [{date, slots}]}`,
/// where weekday 1 is Monday.
class Availability {
  Availability([Map<Object, Set<int>>? halves]) : halves = halves ?? {};

  factory Availability.fromJson(Object? json) {
    final halves = <Object, Set<int>>{};
    void add(Object scope, Object? range) {
      if (range is! Map) return;
      final start = _half(range['start']), end = _half(range['end']);
      if (start == null || end == null) return;
      for (var h = start; h < end; h++) {
        (halves[scope] ??= {}).add(h);
      }
    }

    if (json case {'weekly': final List<Object?> weekly}) {
      for (final item in weekly) {
        if (item case {'weekday': final int weekday}
            when weekday >= 1 && weekday <= 7) {
          add(weekday - 1, item);
        }
      }
    }
    if (json case {'dates': final List<Object?> dates}) {
      for (final day in dates) {
        if (day case {
          'date': final String date,
          'slots': final List<Object?> slots,
        }) {
          final parsed = DateTime.tryParse(date);
          if (parsed == null || dateKey(parsed) != date) continue;
          // An explicit empty day overrides a recurring shift on that date.
          if (slots.isEmpty) halves[date] = {};
          for (final slot in slots) {
            add(date, slot);
          }
        }
      }
    }
    return Availability(halves);
  }

  final Map<Object, Set<int>> halves;

  List<int> get weekdays => [
    for (final scope in halves.keys)
      if (scope is int && halves[scope]!.isNotEmpty) scope,
  ]..sort();
  List<String> get dates => [
    for (final scope in halves.keys)
      if (scope is String) scope,
  ]..sort();
  bool get isEmpty => weekdays.isEmpty && dates.isEmpty;
  bool get hasDates => dates.isNotEmpty;

  /// Every chosen half hour counts, weekly and dated alike.
  double get hours => halves.values.fold<int>(0, (n, s) => n + s.length) / 2;

  double get weeklyHours =>
      weekdays.fold<int>(0, (n, day) => n + halves[day]!.length) / 2;

  Json toJson() => {
    'weekly': [
      for (final day in weekdays)
        for (final (start, end) in halfRuns(halves[day]!))
          {'weekday': day + 1, 'start': _clockOf(start), 'end': _clockOf(end)},
    ],
    'dates': [
      for (final date in dates)
        {
          'date': date,
          'slots': [
            for (final (start, end) in halfRuns(halves[date]!))
              {'start': _clockOf(start), 'end': _clockOf(end)},
          ],
        },
    ],
  };

  /// 原设计稿's slot keys: `4-18` is Friday 18:00–19:00, `4-18.5` only its second half,
  /// `2026-12-05-9` a dated hour.
  List<String> get gridKeys => [
    for (final scope in [...weekdays, ...dates])
      for (var hour = 0; hour < 24; hour++)
        if (halves[scope]!.contains(hour * 2) &&
            halves[scope]!.contains(hour * 2 + 1))
          '$scope-$hour'
        else if (halves[scope]!.contains(hour * 2))
          '$scope-$hour.0'
        else if (halves[scope]!.contains(hour * 2 + 1))
          '$scope-$hour.5',
  ];
}

/// A suggested recurring range stays separate from the user's weekly and dated choices.
class ScheduleSuggestion {
  const ScheduleSuggestion._(
    this.day,
    this.start,
    this.end,
    this.reason,
    this.source,
  );

  final int day, start, end;
  final String reason, source;

  static ScheduleSuggestion? fromJson(Object? value) {
    if (value
        case {
          'weekday': final int day,
          'start': final String start,
          'end': final String end,
          'reason': final String reason,
          'source': final String source,
        }
        when day >= 1 &&
            day <= 7 &&
            reason.trim().isNotEmpty &&
            source.trim().isNotEmpty) {
      final from = _half(start), to = _half(end);
      if (from != null && to != null && from < to) {
        return ScheduleSuggestion._(day - 1, from, to, reason, source);
      }
    }
    return null;
  }

  Iterable<int> get halves sync* {
    for (int h = start; h < end; h++) {
      yield h;
    }
  }

  bool includedIn(Availability current) =>
      current.halves[day]?.containsAll(halves) ?? false;

  Availability addTo(Availability current) => Availability({
    ...current.halves,
    day: {...?current.halves[day], ...halves},
  });

  Availability removeFrom(Availability current) => Availability({
    ...current.halves,
    day: {...?current.halves[day]}..removeAll(halves),
  });
}

String hourText(num hour) =>
    '${hour.floor().toString().padLeft(2, '0')}${hour % 1 == 0 ? ':00' : ':30'}';

String _rangeCn(num start, num end) => '${hourText(start)}-${hourText(end)}';

String formatHours(double hours) => hours == hours.roundToDouble()
    ? hours.toInt().toString()
    : hours.toString();

DateTime _day(String date) => DateTime.parse('${date}T00:00:00Z');

/// 0 is Monday.
int weekdayOfDate(String date) => _day(date).weekday - 1;

String dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// [windowDays] dates from [today] (`YYYY-MM-DD`).
List<String> windowDates(String today) {
  final first = _day(today);
  return [
    for (var i = 0; i < windowDays; i++) dateKey(first.add(Duration(days: i))),
  ];
}

String monthDay(String date) {
  final parts = date.split('-');
  return '${int.parse(parts[1])}/${int.parse(parts[2])}';
}

/// 每周一至周五 for three or more days in a row, otherwise 每周六、每周日.
String dayRange(List<int> days) {
  final sorted = days.toSet().toList()..sort();
  final runs = <List<int>>[];
  for (final d in sorted) {
    if (runs.isNotEmpty && d == runs.last.last + 1) {
      runs.last.add(d);
    } else {
      runs.add([d]);
    }
  }
  return runs
      .map(
        (run) => run.length >= 3
            ? '每周${dayNames[run.first]}至周${dayNames[run.last]}'
            : run.map((d) => '每周${dayNames[d]}').join('、'),
      )
      .join('、');
}

/// 周一至周五、周日; 每天 when all seven are chosen.
String describeDays(List<int> days) {
  final sorted = days.toSet().toList()..sort();
  if (sorted.isEmpty) return '';
  if (sorted.length == 7) return '每天';
  final out = <String>[];
  for (var i = 0; i < sorted.length; i++) {
    final start = sorted[i];
    while (i + 1 < sorted.length && sorted[i + 1] == sorted[i] + 1) {
      i++;
    }
    final end = sorted[i];
    if (end - start >= 2) {
      out.add('周${dayNames[start]}至周${dayNames[end]}');
    } else {
      for (var d = start; d <= end; d++) {
        out.add('周${dayNames[d]}');
      }
    }
  }
  return out.join('、');
}

typedef TimeGroup = ({String days, List<String> times});

/// Weekdays with the same ranges share a row; dated rows follow.
List<TimeGroup> selectedTimeGroups(Availability availability) {
  final groups = <String, ({List<int> days, List<String> times})>{};
  for (final day in availability.weekdays) {
    final times = [
      for (final (start, end) in halfRuns(availability.halves[day]!))
        start.isOdd || end.isOdd
            ? '${hourText(start / 2)}–${hourText(end / 2)}'
            : _rangeCn(start / 2, end / 2),
    ];
    (groups[times.join('|')] ??= (days: <int>[], times: times)).days.add(day);
  }
  return [
    for (final group in groups.values)
      (days: dayRange(group.days), times: group.times),
    ...selectedDateGroups(availability),
  ];
}

/// Dates next to each other on the calendar with the same ranges share a row.
List<TimeGroup> selectedDateGroups(Availability availability) {
  final dates = availability.dates;
  List<String> timesOf(String date) => [
    if (availability.halves[date]!.isEmpty) '全天不可接活',
    for (final (start, end) in halfRuns(availability.halves[date]!))
      _rangeCn(start / 2, end / 2),
  ];
  final rows = <TimeGroup>[];
  for (var i = 0; i < dates.length; i++) {
    final times = timesOf(dates[i]);
    var end = i;
    while (end + 1 < dates.length &&
        timesOf(dates[end + 1]).join('|') == times.join('|') &&
        _day(dates[end + 1]).difference(_day(dates[end])).inDays == 1) {
      end++;
    }
    final run = dates.sublist(i, end + 1);
    final weekdays = run.map(weekdayOfDate).toList();
    rows.add((
      days: run.length == 1
          ? '${monthDay(run.first)} 周${dayNames[weekdays.first]}'
          : '${monthDay(run.first)}–${monthDay(run.last)}（${describeDays(weekdays)}）',
      times: times,
    ));
    i = end;
  }
  return rows;
}

String _shortDayLabel(String label) {
  final date = RegExp(r'^(\d{1,2}/\d{1,2}(?:–\d{1,2}/\d{1,2})?)')
      .firstMatch(label);
  if (date != null) return date[1]!;
  return switch (label) {
    '每周一至周五' => '工作日',
    '每周六、每周日' => '周末',
    '每周一至周日' => '每天',
    _ => label,
  };
}

/// The time card's summary: how many ranges on which days; clock times stay in the rows.
String summarizeSlots(Availability availability) {
  if (availability.isEmpty) return '';
  final weekly = <String>[];
  for (final group in selectedTimeGroups(availability)) {
    final label = _shortDayLabel(group.days);
    if (RegExp(r'^\d{1,2}/\d{1,2}').hasMatch(label)) continue;
    final count = group.times.length;
    weekly.add(
      RegExp(r'[–、]|至').hasMatch(label)
          ? '$label各 $count 个时段'
          : '$label $count 个时段',
    );
  }
  final dates = availability.dates
      .where((d) => availability.halves[d]!.isNotEmpty)
      .toList();
  final daysOff = availability.dates.where(
    (d) => availability.halves[d]!.isEmpty,
  );
  final off = [
    if (daysOff.isNotEmpty) '${daysOff.map(monthDay).join('、')} 全天不可接活',
  ];
  if (dates.isEmpty) {
    return [if (weekly.isNotEmpty) weekly.join('、'), ...off].join('；');
  }
  final segments = dates.fold<int>(
    0,
    (n, date) => n + halfRuns(availability.halves[date]!).length,
  );
  final range = dates.length == 1
      ? monthDay(dates.first)
      : '${monthDay(dates.first)}–${monthDay(dates.last)}';
  final hours =
      dates.fold<int>(0, (n, date) => n + availability.halves[date]!.length) /
      2;
  final dated =
      '${dates.length == 1 ? '$range 这一天' : '$range 有 ${dates.length} 天'}'
      '，$segments 个时间段，共 ${formatHours(hours)} 小时';
  return [...weekly, dated, ...off].join('；');
}

/* ----------------------- 半小时格 ↔ 小时格（对齐 原设计稿） ----------------------- */

final _legacySlotRe = RegExp(r'^[0-6]-(?:[0-9]|1[0-9]|2[0-3])(?:\.[05])?$');
final _dateSlotRe = RegExp(
  r'^\d{4}-\d{2}-\d{2}-(?:[0-9]|1[0-9]|2[0-3])(?:\.[05])?$',
);
final _parseSlotRe = RegExp(
  r'^(?:(\d{4}-\d{2}-\d{2})|([0-6]))[- ]?([0-9]|1[0-9]|2[0-3])(\.0|\.5)?$',
);

/// `2026-11-28-9` 是具体日期键；`4-18` 是每周键。
bool isDateSlot(String slot) => _dateSlotRe.hasMatch(slot);

/// 日期键取日期部分 `2026-11-28`；每周键返回空串。
String slotDate(String slot) => isDateSlot(slot) ? slot.substring(0, 10) : '';

({int group, int day, double hour})? _slotOrder(String slot) {
  final match = _parseSlotRe.firstMatch(slot);
  if (match == null) return null;
  final date = match.group(1);
  final hour = int.parse(match.group(3)!);
  final half = match.group(4) == '.5' ? 0.5 : 0.0;
  if (date != null) {
    return (
      group: 1,
      day: int.parse(date.replaceAll('-', '')),
      hour: hour + half,
    );
  }
  return (group: 0, day: int.parse(match.group(2)!), hour: hour + half);
}

int _compareSlots(String a, String b) {
  final oa = _slotOrder(a), ob = _slotOrder(b);
  if (oa == null || ob == null) return a.compareTo(b);
  final byGroup = oa.group.compareTo(ob.group);
  if (byGroup != 0) return byGroup;
  final byDay = oa.day.compareTo(ob.day);
  if (byDay != 0) return byDay;
  return oa.hour.compareTo(ob.hour);
}

/// 整点键拆成两个半小时键（`0-18` → `0-18.0` + `0-18.5`）；已带 `.0/.5` 的原样保留。
/// 结果按「每周键在前、日期键在后，各自按天 + 小时」排序。
List<String> halfHourSlots(List<String> slots) {
  final halves = <String>{};
  for (final slot in slots) {
    if (!_legacySlotRe.hasMatch(slot) && !_dateSlotRe.hasMatch(slot)) continue;
    if (slot.contains('.')) {
      halves.add(slot);
    } else {
      halves.add('$slot.0');
      halves.add('$slot.5');
    }
  }
  final list = halves.toList()..sort(_compareSlots);
  return list;
}

/// 不足 2 小时的连续半小时区间，按每周几或具体日期独立计算。
class ShortPeriod {
  ShortPeriod({required this.day, required this.start, required this.end});
  final String day;
  double start, end;
  final List<String> slots = [];
}

List<ShortPeriod> shortAvailabilityPeriods(List<String> slots) {
  final halves = halfHourSlots(slots);
  final periods = <ShortPeriod>[];
  for (final slot in halves) {
    final split = slot.lastIndexOf('-');
    final day = slot.substring(0, split);
    final start = double.parse(slot.substring(split + 1));
    final previous = periods.isEmpty ? null : periods.last;
    if (previous != null && previous.day == day && previous.end == start) {
      previous.end += 0.5;
      previous.slots.add(slot);
    } else {
      periods.add(
        ShortPeriod(day: day, start: start, end: start + 0.5)..slots.add(slot),
      );
    }
  }
  return periods.where((period) => period.end - period.start < 2).toList();
}

/// 小时格 → Availability：支持每周键（`4-18`、`4-18.5`）与日期键（`2026-12-05-9.5`）。
Availability availabilityFromSlots(List<String> slots) {
  final halves = <Object, Set<int>>{};
  void add(Object scope, int hour, int? halfIndex) {
    final set = halves.putIfAbsent(scope, () => <int>{});
    if (halfIndex == null) {
      set
        ..add(hour * 2)
        ..add(hour * 2 + 1);
    } else {
      set.add(hour * 2 + halfIndex);
    }
  }

  final weekly = RegExp(r'^([0-6])-(\d{1,2})(?:\.([05]))?$');
  final dated = RegExp(r'^(\d{4}-\d{2}-\d{2})-(\d{1,2})(?:\.([05]))?$');
  for (final slot in slots) {
    final w = weekly.firstMatch(slot);
    if (w != null) {
      add(
        int.parse(w.group(1)!),
        int.parse(w.group(2)!),
        w.group(3) == null ? null : (w.group(3) == '5' ? 1 : 0),
      );
      continue;
    }
    final d = dated.firstMatch(slot);
    if (d != null) {
      add(
        d.group(1)!,
        int.parse(d.group(2)!),
        d.group(3) == null ? null : (d.group(3) == '5' ? 1 : 0),
      );
    }
  }
  return Availability(halves);
}
