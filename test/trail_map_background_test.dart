import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.dart';

import 'trail_map_history_test.dart' hide main;

// Steps of 135 m or less along the rest of the route.
const toTheEnd = [-8.4115, -8.413, -8.4145, -8.416, -8.4175, -8.419, -8.42];

Future<void> lifecycle(
  WidgetTester tester,
  List<AppLifecycleState> states,
) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
}

Future<void> goToBackground(WidgetTester tester) => lifecycle(tester, [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
]);

Future<void> comeBack(WidgetTester tester) => lifecycle(tester, [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
]);

/// Walks to the end of the route, the last fix stamped [lastFixAt].
Future<void> walkToTheEnd(
  Future<void> Function() settle, {
  DateTime? lastFixAt,
}) async {
  for (final longitude in toTheEnd) {
    final last = longitude == toTheEnd.last;
    location.success({
      'latitude': 37.09,
      'longitude': longitude,
      if (last && lastFixAt != null)
        'timestamp': lastFixAt.millisecondsSinceEpoch,
    });
    await settle();
  }
}

Future<void> saveSettles(
  WidgetTester tester,
  Future<void> Function() settle,
) async {
  for (var i = 0; i < 2; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settle();
  }
  await settle();
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  /// The API, counting the walks it is given.
  (Future<http.Response> Function(http.Request), int Function()) counting() {
    var saves = 0;
    return (
      (request) {
        saves++;
        return confirm(request);
      },
      () => saves,
    );
  }

  testWidgets(
    'a walk finished in the background is saved at once and shown on return',
    (tester) async {
      final (api, saves) = counting();
      final requests = await walkThen(
        tester,
        (settle) async {
          await goToBackground(tester);
          await walkToTheEnd(settle);
          await saveSettles(tester, settle);

          expect(saves(), 1);
          expect(find.byType(TrailCompletionScreen), findsNothing);

          await comeBack(tester);
          await saveSettles(tester, settle);
        },
        askToFinish: false,
        api: api,
      );

      expect(jsonDecode(requests.single.body)['completed'], isTrue);
      expect(find.byType(TrailCompletionScreen), findsOneWidget);
      expect(find.byType(TrailMapScreen), findsNothing);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('the completion screen is not shown again on later returns', (
    tester,
  ) async {
    await walkThen(tester, (settle) async {
      await goToBackground(tester);
      await walkToTheEnd(settle);
      await saveSettles(tester, settle);
      await comeBack(tester);
      await saveSettles(tester, settle);

      await goToBackground(tester);
      await comeBack(tester);
      await saveSettles(tester, settle);
    }, askToFinish: false);

    expect(find.byType(TrailCompletionScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the arrival is dated by the fix, not by the return', (
    tester,
  ) async {
    final arrivedAt = DateTime.now().add(const Duration(minutes: 30));
    final requests = await walkThen(tester, (settle) async {
      await goToBackground(tester);
      await walkToTheEnd(settle, lastFixAt: arrivedAt);
      await saveSettles(tester, settle);
      await comeBack(tester);
      await saveSettles(tester, settle);
    }, askToFinish: false);

    final endedAt = DateTime.parse(
      jsonDecode(requests.single.body)['ended_at'],
    );
    expect(endedAt.millisecondsSinceEpoch, arrivedAt.millisecondsSinceEpoch);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a question left open is closed on return and the walk saved once',
    (tester) async {
      final (api, saves) = counting();
      await walkThen(tester, (settle) async {
        expect(find.text(en.finish_trail_title), findsOneWidget);
        await goToBackground(tester);
        await walkToTheEnd(settle);
        await saveSettles(tester, settle);
        await comeBack(tester);
        await saveSettles(tester, settle);

        expect(saves(), 1);
      }, api: api);

      expect(find.text(en.finish_trail_title), findsNothing);
      expect(find.byType(TrailCompletionScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'finishing from the open question after arriving saves no second walk',
    (tester) async {
      final (api, saves) = counting();
      await walkThen(tester, (settle) async {
        await goToBackground(tester);
        await walkToTheEnd(settle);
        await saveSettles(tester, settle);

        await tester.tap(find.text(en.finish));
        await saveSettles(tester, settle);
        await comeBack(tester);
        await saveSettles(tester, settle);

        expect(saves(), 1);
      }, api: api);

      expect(find.byType(TrailCompletionScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a refused background stream falls back to tracking while open', (
    tester,
  ) async {
    final requests = await walkThen(tester, (settle) async {
      location.error(code: 'PERMISSION_DENIED', message: 'revoked');
      await settle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await settle();

      expect(find.byType(SnackBar), findsNothing);

      location.success({'latitude': 37.09, 'longitude': -8.4125});
      await settle();
      await tester.tap(find.text(en.finish_trail_button));
      await settle();
      await settle();
      await choose(tester, settle, en.finish);
    }, askToFinish: false);

    final saved = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(saved['completed'], isFalse);
    expect(saved['distance_actual_km'], greaterThan(0.2));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a transient error keeps the same stream tracking', (
    tester,
  ) async {
    final requests = await walkThen(tester, (settle) async {
      location.error(code: 'LOCATION_UPDATE_FAILED', message: 'blip');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await settle();

      expect(listens, 1);
      location.success({'latitude': 37.09, 'longitude': -8.4125});
      await settle();
      await tester.tap(find.text(en.finish_trail_button));
      await settle();
      await settle();
      await choose(tester, settle, en.finish);
    }, askToFinish: false);

    expect(
      jsonDecode(requests.single.body)['distance_actual_km'],
      greaterThan(0.2),
    );

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a refused fallback stream is not restarted again', (
    tester,
  ) async {
    await walkThen(tester, (settle) async {
      for (var i = 0; i < 2; i++) {
        location.error(code: 'PERMISSION_DENIED', message: 'revoked');
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await settle();
      }

      expect(listens, 2);
      expect(tester.takeException(), isNull);
      expect(find.byType(TrailMapScreen), findsOneWidget);
    }, askToFinish: false);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('stopping while the permission is pending starts no stream', (
    tester,
  ) async {
    final gate = Completer<void>();
    await walkThen(tester, (settle) async {
      await tester.tap(find.text(en.finish_trail_button));
      await settle();
      await settle();
      await choose(tester, settle, en.finish);

      gate.complete();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await settle();
    }, askToFinish: false, sendFixes: false, permissionGate: gate.future);

    expect(listens, 0);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a fix stamped before the start does not end the walk before it', (
    tester,
  ) async {
    final requests = await walkThen(tester, (settle) async {
      await walkToTheEnd(
        settle,
        lastFixAt: DateTime.now().subtract(const Duration(hours: 1)),
      );
      await saveSettles(tester, settle);
    }, askToFinish: false);

    final saved = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(saved['completed'], isTrue);
    expect(
      DateTime.parse(saved['ended_at']).isBefore(
        DateTime.parse(saved['visited_at']),
      ),
      isFalse,
    );

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tracking starts although the notification permission is denied', (
    tester,
  ) async {
    final requests = await walkThen(tester, (settle) async {
      await tester.tap(find.text(en.finish_trail_button));
      await settle();
      await settle();
      await choose(tester, settle, en.finish);
    }, askToFinish: false, notificationsAllowed: false);

    expect(permissionCalls, contains('requestPermissions'));
    expect(listens, 1);
    expect(jsonDecode(requests.single.body)['distance_actual_km'], greaterThan(0.4));

    await tester.pumpWidget(const SizedBox());
  });
}
