import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/helpers/weekly_summary.dart';

void main() {
  late tz.Location lisbon;

  setUpAll(() {
    tz_data.initializeTimeZones();
    lisbon = tz.getLocation('Europe/Lisbon');
  });

  WeeklySummaryWindow after(DateTime utc) =>
      WeeklySummaryWindow.after(utc, lisbon);

  group('next delivery', () {
    test('a Wednesday goes to the Monday after', () {
      final window = after(DateTime.utc(2026, 1, 14, 12));

      expect(window.deliveryAt, tz.TZDateTime(lisbon, 2026, 1, 19, 9));
      expect(window.deliveryAt.weekday, DateTime.monday);
    });

    test('a Monday before 09:00 goes to that very morning', () {
      final window = after(DateTime.utc(2026, 1, 19, 8, 59));

      expect(window.deliveryAt, tz.TZDateTime(lisbon, 2026, 1, 19, 9));
    });

    test('a Monday at 09:00 sharp goes to the next week', () {
      final window = after(DateTime.utc(2026, 1, 19, 9));

      expect(window.deliveryAt, tz.TZDateTime(lisbon, 2026, 1, 26, 9));
    });

    test('a Sunday night goes to the next morning', () {
      final window = after(DateTime.utc(2026, 1, 18, 23, 30));

      expect(window.deliveryAt, tz.TZDateTime(lisbon, 2026, 1, 19, 9));
    });

    test('is judged by the zone, not by UTC', () {
      final tokyo = tz.getLocation('Asia/Tokyo');
      // Sunday 20:00 UTC is already Monday 05:00 in Tokyo.
      final window = WeeklySummaryWindow.after(
        DateTime.utc(2026, 1, 18, 20),
        tokyo,
      );

      expect(window.deliveryAt, tz.TZDateTime(tokyo, 2026, 1, 19, 9));
    });

    test('keeps 09:00 on the wall clock when the clocks go forward', () {
      // Lisbon moves to summer time on Sunday 29 March 2026.
      final window = after(DateTime.utc(2026, 3, 25, 12));

      expect(window.deliveryAt.hour, 9);
      expect(window.deliveryAt.toUtc(), DateTime.utc(2026, 3, 30, 8));
    });

    test('keeps 09:00 on the wall clock when the clocks go back', () {
      // Lisbon leaves summer time on Sunday 25 October 2026.
      final window = after(DateTime.utc(2026, 10, 21, 12));

      expect(window.deliveryAt.hour, 9);
      expect(window.deliveryAt.toUtc(), DateTime.utc(2026, 10, 26, 9));
    });
  });

  group('covered week', () {
    test('runs from the Monday a week before to the delivery Monday', () {
      final window = after(DateTime.utc(2026, 1, 14, 12));

      expect(window.from, tz.TZDateTime(lisbon, 2026, 1, 12));
      expect(window.to, tz.TZDateTime(lisbon, 2026, 1, 19));
    });

    test('is a calendar week even when it holds a clock change', () {
      final window = after(DateTime.utc(2026, 3, 25, 12));

      expect(window.from, tz.TZDateTime(lisbon, 2026, 3, 23));
      expect(window.to.difference(window.from), const Duration(hours: 167));
    });

    test('crosses a month and a year', () {
      final window = after(DateTime.utc(2026, 12, 30, 12));

      expect(window.from, tz.TZDateTime(lisbon, 2026, 12, 28));
      expect(window.to, tz.TZDateTime(lisbon, 2027, 1, 4));
      expect(window.deliveryAt, tz.TZDateTime(lisbon, 2027, 1, 4, 9));
    });
  });

  group('distance of a week', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({'user': '{"id": 7}'});
    });

    Future<void> history(
      List<Map<String, Object?>> walks, {
      Object? user = 7,
    }) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'cached_walk_history',
        jsonEncode({'user_id': user, 'walks': walks}),
      );
    }

    Map<String, Object?> walkAt(String endedAt, double km, [String? id]) => {
      'client_uuid': id ?? endedAt,
      'distance_actual_km': km,
      'duration_actual_min': 30,
      'ended_at': endedAt,
    };

    final store = WalkStore(refreshToken: () async => false);
    final from = DateTime.utc(2026, 1, 12);
    final to = DateTime.utc(2026, 1, 19);

    test('adds the walks that ended inside it', () async {
      await history([
        walkAt('2026-01-12T10:00:00Z', 4.5),
        walkAt('2026-01-18T22:00:00Z', 3),
      ]);

      expect(await store.distanceBetween(from, to), 7.5);
    });

    test('counts the first instant and not the last', () async {
      await history([
        walkAt('2026-01-12T00:00:00Z', 2),
        walkAt('2026-01-19T00:00:00Z', 9),
        walkAt('2026-01-11T23:59:59Z', 8),
      ]);

      expect(await store.distanceBetween(from, to), 2);
    });

    test('is zero when no walk fell in the week', () async {
      await history([walkAt('2026-01-05T10:00:00Z', 6)]);

      expect(await store.distanceBetween(from, to), 0);
    });

    test('is unknown when the history was never read', () async {
      expect(await store.distanceBetween(from, to), isNull);
    });

    test('is unknown for another account\'s history', () async {
      await history([walkAt('2026-01-13T10:00:00Z', 6)], user: 8);

      expect(await store.distanceBetween(from, to), isNull);
    });

    test('falls back to the start when the end is missing', () async {
      await history([
        {
          'client_uuid': 'a',
          'distance_actual_km': 3.0,
          'visited_at': '2026-01-14T10:00:00Z',
        },
      ]);

      expect(await store.distanceBetween(from, to), 3);
    });

    test('leaves out a walk with no date, as in an older history', () async {
      await history([
        {'client_uuid': 'a', 'distance_actual_km': 3.0},
      ]);

      expect(await store.distanceBetween(from, to), 0);
    });

    test('counts a completed walk still waiting to be sent', () async {
      await history([walkAt('2026-01-13T10:00:00Z', 2, 'sent')]);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'pending_walks',
        jsonEncode([
          {
            'user_id': 7,
            'client_uuid': 'waiting',
            'completed': true,
            'distance_actual_km': 1.5,
            'ended_at': '2026-01-14T10:00:00Z',
          },
          {
            'user_id': 7,
            'client_uuid': 'stopped early',
            'completed': false,
            'distance_actual_km': 9.0,
            'ended_at': '2026-01-14T11:00:00Z',
          },
        ]),
      );

      expect(await store.distanceBetween(from, to), 3.5);
    });
  });
}
