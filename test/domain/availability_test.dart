import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zhuanqiandazi/domain/models/availability.dart';

void main() {
  final cases = (jsonDecode(
    File('test/domain/golden/time_summary.json').readAsStringSync(),
  ) as List<Object?>).cast<Map<String, dynamic>>();

  for (final golden in cases) {
    test('${golden['name']} reads as the app shows it', () {
      final availability = Availability.fromJson(golden['availability']);
      expect(availability.gridKeys, golden['keys']);
      expect(summarizeSlots(availability), golden['summary']);
      expect([
        for (final group in selectedTimeGroups(availability))
          {'days': group.days, 'times': group.times},
      ], golden['groups']);
      expect(availability.hours, golden['hours']);
      expect(availability.toJson(), golden['availability']);
    });
  }

  test('only well-formed ranges count', () {
    final availability = Availability.fromJson({
      'weekly': [
        {'weekday': 8, 'start': '09:00', 'end': '10:00'},
        {'weekday': 1, 'start': '09:15', 'end': '10:00'},
        {'weekday': 2, 'start': '23:00', 'end': '24:00'},
      ],
      'dates': 'soon',
    });
    expect(availability.toJson(), {
      'weekly': [
        {'weekday': 2, 'start': '23:00', 'end': '24:00'},
      ],
      'dates': <Object?>[],
    });
  });

  test(
    'an explicit day off replaces the weekly schedule and survives a snapshot',
    () {
      final data = {
        'weekly': [
          {'weekday': 1, 'start': '09:00', 'end': '11:00'},
        ],
        'dates': [
          {'date': '2026-11-30', 'slots': <Object?>[]},
          {
            'date': '2026-12-07',
            'slots': [
              {'start': '14:00', 'end': '15:00'},
            ],
          },
        ],
      };
      final schedule = Availability.fromJson(data);
      expect(schedule.toJson(), data);
      expect(schedule.weeklyHours, 2);
      expect(selectedDateGroups(schedule).first.times, ['全天不可接活']);
      expect(summarizeSlots(schedule), contains('11/30 全天不可接活'));
    },
  );
}
