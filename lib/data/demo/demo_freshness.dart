import 'dart:math' as math;

/// Makes the recorded demo data feel current.
///
/// The recordings were made against a simulated “today” of 2026-12-02. At
/// load time every absolute date and timestamp is shifted so that day becomes
/// the viewer's today, and pending promise deadlines are refreshed at response
/// time so their ten-minute countdown starts when the scene is opened.
///
/// Relative wording such as 今天 / 明天 / 昨天 stays correct because all
/// absolute dates move by the same number of days.
class DemoFreshness {
  DemoFreshness._();

  static final _recordedToday = DateTime(2026, 12, 2);
  static const _weekdayNames = ['一', '二', '三', '四', '五', '六', '日'];

  static final _datePattern = RegExp(
    r'(\d{4})-(\d{2})-(\d{2})(\s*)(?:周([一二三四五六日天]))?'
    r'|(?<!\d)(\d{1,2})/(\d{1,2})(?!\d)'
    r'|(?<!\d)(\d{1,2})-(\d{1,2})(?=\s+\d{1,2}:\d{2})'
    r'|(?:(\d{4})\s*年\s*)?(\d{1,2})\s*月\s*(\d{1,2})\s*日(\s*)'
    r'(?:周([一二三四五六日天]))?',
  );

  static Object? shiftToToday(Object? value, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final days = (today.difference(_recordedToday).inHours / 24).round();
    if (days == 0) return value;
    return _walk(value, days);
  }

  /// Replaces the deadline of every pending promise with ten minutes from now.
  static Object? refreshDeadlines(Object? value, {DateTime? now}) {
    final deadline = (now ?? DateTime.now())
        .add(const Duration(minutes: 10))
        .millisecondsSinceEpoch;
    return _refresh(value, deadline);
  }

  static Object? _walk(Object? value, int days) {
    if (value is int) return _shiftEpoch(value, days);
    if (value is double) return _shiftEpoch(value, days);
    if (value is String) return _shiftText(value, days);
    if (value is List) {
      if (_isEventList(value)) return _walkEvents(value, days);
      return [for (final item in value) _walk(item, days)];
    }
    if (value is Map<String, dynamic>) {
      return {
        for (final entry in value.entries) entry.key: _walk(entry.value, days),
      };
    }
    return value;
  }

  static Object? _refresh(Object? value, int deadline) {
    if (value is Map<String, dynamic>) {
      final pending = value['state'] == 'pending' && value['deadline'] is num;
      return {
        for (final entry in value.entries)
          entry.key: pending && entry.key == 'deadline'
              ? deadline
              : _refresh(entry.value, deadline),
      };
    }
    if (value is List) {
      return [for (final item in value) _refresh(item, deadline)];
    }
    return value;
  }

  static num _shiftEpoch(num value, int days) {
    if (value < 1600000000000 || value > 2200000000000) return value;
    return value + days * Duration.millisecondsPerDay;
  }

  static bool _isEventList(List<Object?> list) {
    if (list.isEmpty) return false;
    var hasText = false;
    for (final event in list) {
      if (event is! Map<String, dynamic> || !event.containsKey('type')) {
        return false;
      }
      final type = event['type'];
      if (type == 'TEXT_MESSAGE_START' || type == 'TEXT_MESSAGE_CONTENT') {
        hasText = true;
      }
    }
    return hasText;
  }

  /// The recorded turns stream text in small chunks; a date or replacement can
  /// span two chunks. Re-assemble, shift, then split back into chunks.
  static List<Object?> _walkEvents(List<Object?> events, int days) {
    final result = <Object?>[];
    var i = 0;
    while (i < events.length) {
      final event = events[i];
      if (event is Map<String, dynamic> &&
          event['type'] == 'TEXT_MESSAGE_START') {
        result.add(_walk(event, days));
        i++;
        final contents = <Map<String, dynamic>>[];
        while (i < events.length) {
          final next = events[i];
          if (next is! Map<String, dynamic> ||
              next['type'] != 'TEXT_MESSAGE_CONTENT') {
            break;
          }
          contents.add(next);
          i++;
        }
        if (contents.isNotEmpty) {
          final source = contents.map((c) => '${c['delta'] ?? ''}').join();
          final shifted = _shiftText(source, days);
          final lengths = [
            for (final content in contents) '${content['delta'] ?? ''}'.length,
          ];
          final pieces = <String>[];
          var position = 0;
          for (final length in lengths) {
            if (position >= shifted.length) break;
            final end = math.min(shifted.length, position + length);
            pieces.add(shifted.substring(position, end));
            position = end;
          }
          if (position < shifted.length) {
            pieces.add(shifted.substring(position));
          }
          if (pieces.isEmpty && shifted.isNotEmpty) pieces.add(shifted);
          for (var p = 0; p < pieces.length; p++) {
            final template = p < contents.length ? contents[p] : contents.last;
            result.add({
              ...Map<String, dynamic>.from(template),
              'delta': pieces[p],
            });
          }
        }
        continue;
      }
      result.add(_walk(event, days));
      i++;
    }
    return result;
  }

  static String _shiftText(String text, int days) {
    return text.replaceAllMapped(_datePattern, (match) {
      if (match[1] != null) {
        final date = DateTime(
          int.parse(match[1]!),
          int.parse(match[2]!),
          int.parse(match[3]!) + days,
        );
        return _isoText(date, match[4] ?? '', match[5]);
      }
      if (match[6] != null) {
        final date = DateTime(
          _recordedToday.year,
          int.parse(match[6]!),
          int.parse(match[7]!) + days,
        );
        return '${_padLike(match[6]!, date.month)}/'
            '${_padLike(match[7]!, date.day)}';
      }
      if (match[8] != null) {
        final date = DateTime(
          _recordedToday.year,
          int.parse(match[8]!),
          int.parse(match[9]!) + days,
        );
        return '${_padLike(match[8]!, date.month)}-'
            '${_padLike(match[9]!, date.day)}';
      }
      final explicitYear = match[10];
      final year = explicitYear == null
          ? _recordedToday.year
          : int.parse(explicitYear);
      final date = DateTime(
        year,
        int.parse(match[11]!),
        int.parse(match[12]!) + days,
      );
      final dayRaw = match[12]!;
      final day = dayRaw.startsWith('0') && dayRaw.length > 1
          ? '${date.day}'.padLeft(dayRaw.length, '0')
          : '${date.day}';
      final yearText = explicitYear == null ? '' : '${date.year}年';
      final weekday = match[14];
      return '$yearText${date.month}月$day日${match[13] ?? ''}'
          '${weekday == null ? '' : '周${_weekdayNames[date.weekday - 1]}'}';
    });
  }

  static String _isoText(DateTime date, String space, String? weekday) {
    final dateText =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    return weekday == null
        ? '$dateText$space'
        : '$dateText$space周${_weekdayNames[date.weekday - 1]}';
  }

  static String _padLike(String raw, int value) {
    final text = '$value';
    return text.length >= raw.length ? text : text.padLeft(raw.length, '0');
  }
}
