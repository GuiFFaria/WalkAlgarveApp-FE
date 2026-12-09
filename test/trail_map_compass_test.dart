import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/compass/compass_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/trail_conditions_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.dart';

import 'trail_map_background_test.dart'
    show comeBack, goToBackground, saveSettles, walkToTheEnd;
import 'trail_map_history_test.dart' show listens, location, trail, walkThen;
import 'trail_map_poi_sheet_test.dart' show inSheet;
import 'trail_map_poi_reveal_test.dart' show fourPoints, points;

final en = lookupAppLocalizations(const Locale('en'));

// Away from every point, so that no sheet covers the button.
const away = -8.4118;

Future<void> openCompass(
  WidgetTester tester,
  Future<void> Function() settle,
) async {
  await tester.tap(find.byTooltip(en.compass_open));
  await settle();
  await settle();
}

Future<void> walkTo(Future<void> Function() settle, double longitude) async {
  location.success({'latitude': 37.09, 'longitude': longitude});
  await settle();
}

void mockSensor(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockStreamHandler(
    const EventChannel('hemanthraj/flutter_compass'),
    MockStreamHandler.inline(
      onListen: (_, sink) => sink.success(<double>[90, 0, 15]),
    ),
  );
}

Finder onCompass(String text) =>
    find.descendant(of: find.byType(CompassScreen), matching: find.text(text));

/// Walks [to] on a four point trail and runs [act].
Future<void> walking(
  WidgetTester tester,
  Future<void> Function(Future<void> Function() settle) act, {
  List<double> to = const [away],
  bool sendFixes = true,
}) async {
  mockSensor(tester);
  await walkThen(
    tester,
    act,
    of: fourPoints(),
    walkedTo: to,
    sendFixes: sendFixes,
    askToFinish: false,
  );
  await tester.pumpWidget(const SizedBox());
}

void main() {
  testWidgets('the map leads to the condition reports and back to the walk', (
    tester,
  ) async {
    await walking(tester, (settle) async {
      await tester.tap(find.byTooltip(en.condition_reports));
      await settle();
      await settle();
      expect(find.byType(TrailConditionsScreen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await settle();
      await settle();
      expect(find.byType(TrailConditionsScreen), findsNothing);
      expect(find.text(en.finish_trail_button), findsOneWidget);
    });
  });

  testWidgets('the map button opens the compass on the next point', (
    tester,
  ) async {
    await walking(tester, (settle) async {
      await openCompass(tester, settle);

      expect(find.byType(CompassScreen), findsOneWidget);
      expect(onCompass('90°'), findsOneWidget);
      // The first point was reached on the way.
      expect(onCompass('Point 1'), findsOneWidget);
      expect(onCompass('B'), findsOneWidget);
      expect(onCompass('Point 2'), findsNothing);
      expect(listens, 1);
    });
  });

  testWidgets('before any point is reached the first one is next', (
    tester,
  ) async {
    await walking(tester, sendFixes: false, (settle) async {
      await openCompass(tester, settle);

      expect(onCompass('Point 0'), findsOneWidget);
      expect(onCompass(en.compass_no_location), findsOneWidget);
    });
  });

  testWidgets('a new point closes the compass and shows its sheet', (
    tester,
  ) async {
    await walking(tester, (settle) async {
      await openCompass(tester, settle);
      await walkTo(settle, points[1]);
      await settle();

      expect(find.byType(CompassScreen), findsNothing);
      expect(inSheet('Point 1'), findsOneWidget);
      expect(find.text(en.finish_trail_button), findsOneWidget);
      expect(listens, 1);

      await walkTo(settle, away);
      await openCompass(tester, settle);
      expect(onCompass('Point 2'), findsOneWidget);
    });
  });

  testWidgets('the first point of the walk closes the compass too', (
    tester,
  ) async {
    await walking(tester, sendFixes: false, (settle) async {
      await openCompass(tester, settle);
      await walkTo(settle, points[0]);
      await settle();

      expect(find.byType(CompassScreen), findsNothing);
      expect(inSheet('Point 0'), findsOneWidget);
    });
  });

  testWidgets('passing a point already reached keeps the compass', (
    tester,
  ) async {
    await walking(tester, (settle) async {
      await openCompass(tester, settle);
      await walkTo(settle, points[0]);
      await settle();

      expect(find.byType(CompassScreen), findsOneWidget);
    });
  });

  testWidgets('no point is left after the last one', (tester) async {
    await walking(tester, to: [points[3], -8.413], (settle) async {
      await openCompass(tester, settle);

      expect(onCompass(en.compass_next_point), findsNothing);
      expect(onCompass(en.compass_your_coordinates), findsOneWidget);
    });
  });

  testWidgets('going back keeps the walk running', (tester) async {
    await walking(tester, (settle) async {
      await openCompass(tester, settle);
      await tester.binding.handlePopRoute();
      await settle();
      await settle();

      expect(find.byType(CompassScreen), findsNothing);
      expect(find.byType(TrailMapScreen), findsOneWidget);
      expect(find.text(en.finish_trail_title), findsNothing);
      expect(find.text(en.finish_trail_button), findsOneWidget);
    });
  });

  for (final backgrounded in [false, true]) {
    testWidgets(
      'arriving with the compass open '
      '${backgrounded ? 'in the background shows it on return' : 'shows it'}',
      (tester) async {
        // Without points, nothing but the arrival closes the compass.
        final bare = jsonDecode(jsonEncode(trail)) as Map<String, dynamic>;
        bare['properties'].remove('pois');
        mockSensor(tester);

        final requests = await walkThen(tester, of: bare, askToFinish: false, (
          settle,
        ) async {
          await openCompass(tester, settle);
          if (backgrounded) await goToBackground(tester);
          await walkToTheEnd(settle);
          await saveSettles(tester, settle);

          if (backgrounded) {
            expect(find.byType(TrailCompletionScreen), findsNothing);
            expect(
              find.byType(CompassScreen, skipOffstage: false),
              findsOneWidget,
            );
            await comeBack(tester);
            await saveSettles(tester, settle);
          }

          expect(find.byType(TrailCompletionScreen), findsOneWidget);
          expect(find.byType(CompassScreen, skipOffstage: false), findsNothing);
          expect(
            find.byType(TrailMapScreen, skipOffstage: false),
            findsNothing,
          );
        });

        expect(requests, hasLength(1));
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
