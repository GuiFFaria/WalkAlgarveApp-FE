import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/poi_info_popup.dart';

import 'fake_messages_api.dart';
import 'trail_map_history_test.dart' show location, trail, walkThen;

final en = lookupAppLocalizations(const Locale('en'));

// Longitudes: on the first point, beside it, away from both, on the second.
const atFirst = -8.41;
const besideFirst = -8.40995;
const away = -8.415;
const atSecond = -8.42;

Map<String, dynamic> trailWithPois({double second = atSecond}) {
  final copy = jsonDecode(jsonEncode(trail)) as Map<String, dynamic>;
  final pois = copy['properties']['pois']['features'] as List;
  pois[0]['properties'] = {'name': 'Lagoon'};
  pois[1]['properties'] = {'name': 'Cliffs'};
  pois[1]['geometry']['coordinates'] = [second, 37.09];
  return copy;
}

// With the second point about 18 m on, so both are in reach in between.
const overlapping = -8.4102;
const betweenThem = -8.4101;
const onlySecondInReach = -8.41035;

/// Opens the map, starts the walk on the first point and runs [act].
Future<void> atTheFirstPoint(
  WidgetTester tester,
  Future<void> Function(Future<void> Function() settle) act, {
  Map<String, dynamic>? of,
  FakeMessagesApi? api,
}) async {
  await walkThen(
    tester,
    (settle) async {
      await settle();
      await act(settle);
    },
    of: of ?? trailWithPois(),
    api: (api ?? FakeMessagesApi()).handle,
    walkedTo: const [],
    askToFinish: false,
  );
  await tester.pumpWidget(const SizedBox());
}

Future<void> fix(Future<void> Function() settle, double longitude) async {
  location.success({'latitude': 37.09, 'longitude': longitude});
  await settle();
  // The sheet needs a second frame to slide in.
  await settle();
}

Future<void> close(WidgetTester tester, Future<void> Function() settle) async {
  await tester.tap(find.byTooltip(en.close));
  await settle();
}

Future<void> tapMarker(
  WidgetTester tester,
  Future<void> Function() settle,
  String letter,
) async {
  await tester.tap(
    find.descendant(of: find.byType(FlutterMap), matching: find.text(letter)),
  );
  await settle();
  await settle();
}

final sheet = find.byType(PoiInfoPopup);

Finder inSheet(String text) =>
    find.descendant(of: sheet, matching: find.text(text));

void main() {
  testWidgets('reaching a point shows it with its marker letter', (
    tester,
  ) async {
    await atTheFirstPoint(tester, (settle) async {
      expect(inSheet('A'), findsOneWidget);
      expect(inSheet('Lagoon'), findsOneWidget);
      expect(inSheet(en.no_description), findsOneWidget);
      expect(tester.getRect(sheet).bottom, 600);

      await fix(settle, atSecond);
      expect(inSheet('B'), findsOneWidget);
      expect(inSheet('Cliffs'), findsOneWidget);
    });
  });

  testWidgets('the sheet slides in from below the screen', (tester) async {
    await atTheFirstPoint(tester, (settle) async {
      await fix(settle, away);
      location.success({'latitude': 37.09, 'longitude': atFirst});
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();

      expect(tester.getRect(sheet).top, greaterThanOrEqualTo(600));
      await settle();
      expect(tester.getRect(sheet).bottom, 600);
    });
  });

  testWidgets('leaving the radius closes the sheet', (tester) async {
    await atTheFirstPoint(tester, (settle) async {
      await fix(settle, away);

      expect(sheet, findsNothing);
    });
  });

  testWidgets('a closed sheet stays closed while the user is near', (
    tester,
  ) async {
    await atTheFirstPoint(tester, (settle) async {
      await close(tester, settle);
      await fix(settle, besideFirst);
      await fix(settle, atFirst);

      expect(sheet, findsNothing);
    });
  });

  testWidgets('a closed point opens again when reached again', (tester) async {
    await atTheFirstPoint(tester, (settle) async {
      await close(tester, settle);
      await fix(settle, away);
      await fix(settle, atFirst);

      expect(inSheet('Lagoon'), findsOneWidget);
    });
  });

  testWidgets('the marker reopens a closed point on About', (tester) async {
    await atTheFirstPoint(tester, (settle) async {
      await fix(settle, besideFirst);
      await tester.tap(inSheet(en.fauna));
      await settle();
      await close(tester, settle);

      // The user's own dot is drawn over the marker's centre.
      await tapMarker(tester, settle, 'A');
      await fix(settle, besideFirst);

      expect(inSheet('Lagoon'), findsOneWidget);
      expect(inSheet(en.no_description), findsOneWidget);
    });
  });

  testWidgets('closing one point still shows another one in reach', (
    tester,
  ) async {
    // About 18 m apart, so both are in reach.
    await atTheFirstPoint(tester, (settle) async {
      await close(tester, settle);
      await fix(settle, atFirst);

      expect(inSheet('Cliffs'), findsOneWidget);
      await close(tester, settle);
      await fix(settle, atFirst);
      expect(sheet, findsNothing);
    }, of: trailWithPois(second: overlapping));
  });

  testWidgets('a point picked by its marker is kept while in reach', (
    tester,
  ) async {
    // Tall enough for the markers to show above the sheet.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1200);
    addTearDown(tester.view.reset);

    await atTheFirstPoint(tester, (settle) async {
      await fix(settle, betweenThem);
      expect(inSheet('Lagoon'), findsOneWidget);

      await tapMarker(tester, settle, 'B');
      await tester.tap(inSheet(en.fauna));
      await settle();
      await fix(settle, betweenThem);

      expect(inSheet('Cliffs'), findsOneWidget);
      expect(inSheet(en.no_info), findsOneWidget);
    }, of: trailWithPois(second: overlapping));
  });

  testWidgets('an open point is kept when an earlier one comes into reach', (
    tester,
  ) async {
    await atTheFirstPoint(tester, (settle) async {
      await fix(settle, away);
      await fix(settle, onlySecondInReach);
      await tester.tap(inSheet(en.messages));
      await settle();
      await tester.enterText(find.byType(EditableText), 'still typing');

      await fix(settle, betweenThem);

      expect(inSheet('Cliffs'), findsOneWidget);
      expect(find.text('still typing'), findsOneWidget);
    }, of: trailWithPois(second: overlapping));
  });

  testWidgets('the sheet moves on once its point is out of reach', (
    tester,
  ) async {
    await atTheFirstPoint(tester, (settle) async {
      await fix(settle, onlySecondInReach);

      expect(inSheet('Cliffs'), findsOneWidget);
    }, of: trailWithPois(second: overlapping));
  });

  testWidgets('another point starts on About without the messages', (
    tester,
  ) async {
    final api = FakeMessagesApi();

    await atTheFirstPoint(tester, api: api, (settle) async {
      await tester.tap(inSheet(en.messages));
      await settle();
      await tester.enterText(find.byType(EditableText), 'seen at the lagoon');
      await tester.tap(find.byTooltip(en.send_message));
      await settle();
      await tester.enterText(find.byType(EditableText), 'still typing');

      await fix(settle, atSecond);

      expect(inSheet(en.no_description), findsOneWidget);
      await tester.tap(inSheet(en.messages));
      await settle();
      expect(find.text('seen at the lagoon'), findsNothing);
      expect(find.text('still typing'), findsNothing);
      expect(api.requests.map((r) => '${r.method} ${r.url.path}'), [
        'GET /api/pois/11/messages/',
        'POST /api/pois/11/messages/',
        'GET /api/pois/12/messages/',
      ]);

      await fix(settle, away);
      await fix(settle, atFirst);
      await tester.tap(inSheet(en.messages));
      await settle();
      expect(inSheet('seen at the lagoon'), findsOneWidget);
    });
  });
}
