import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/poi_info_popup/poi_info_popup.dart';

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

/// Opens the map, starts the walk on the first point and runs [act].
Future<void> atTheFirstPoint(
  WidgetTester tester,
  Future<void> Function(Future<void> Function() settle) act, {
  Map<String, dynamic>? of,
}) async {
  await walkThen(
    tester,
    (settle) async {
      await settle();
      await act(settle);
    },
    of: of ?? trailWithPois(),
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

Future<void> tapFirstMarker(
  WidgetTester tester,
  Future<void> Function() settle,
) async {
  final marker = find.descendant(
    of: find.byType(FlutterMap),
    matching: find.text('A'),
  );
  // Off centre, as the user's own dot is drawn over the marker.
  await tester.tapAt(tester.getCenter(marker) - const Offset(11, 0));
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

      await tapFirstMarker(tester, settle);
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
    }, of: trailWithPois(second: -8.4102));
  });

  testWidgets('another point starts on About without the messages', (
    tester,
  ) async {
    await atTheFirstPoint(tester, (settle) async {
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
    });
  });
}
