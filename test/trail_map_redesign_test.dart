import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/map_markers.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'trail_map_history_test.dart' hide main;

Map<String, dynamic> withPois(int count) {
  final copy = jsonDecode(jsonEncode(trail)) as Map<String, dynamic>;
  final pois = copy['properties']['pois']['features'] as List;
  pois.removeRange(count, pois.length);
  return copy;
}

String tileUrl(WidgetTester tester) =>
    tester.widget<TileLayer>(find.byType(TileLayer)).urlTemplate!;

/// Opens the map with the start question still open, then runs [act].
Future<void> atTheStartQuestion(
  WidgetTester tester,
  Future<void> Function(Future<void> Function() settle) act, {
  Locale locale = const Locale('en'),
}) async {
  await walkThen(
    tester,
    act,
    answerStart: false,
    askToFinish: false,
    locale: locale,
  );
}

/// Starts the walk without sending a position, then runs [act].
Future<void> started(
  WidgetTester tester,
  Future<void> Function(Future<void> Function() settle) act, {
  Locale locale = const Locale('en'),
  Map<String, dynamic>? of,
  String env = '',
  ThemeData? theme,
  bool locationAllowed = true,
}) async {
  await walkThen(
    tester,
    act,
    sendFixes: false,
    askToFinish: false,
    locale: locale,
    of: of,
    env: env,
    theme: theme,
    locationAllowed: locationAllowed,
  );
  await tester.pumpWidget(const SizedBox());
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  testWidgets('the start question is a sheet over the trail facts', (
    tester,
  ) async {
    await atTheStartQuestion(tester, locale: const Locale('pt'), (_) async {
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text(pt.start_trail_title), findsOneWidget);
      expect(find.text('Test trail'), findsOneWidget);
      expect(find.text('1 km · 1 h · Linear · Fácil'), findsOneWidget);
      expect(find.text(pt.trail_progress), findsNothing);
      expect(find.text(pt.finish_trail_button), findsNothing);
      expect(listens, 0);
    });
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the trail name follows the app language', (tester) async {
    final translated = withPois(2);
    (translated['properties'] as Map)['translations'] = <dynamic>[
      {'language': 'pt', 'name': 'Trilho de teste'},
    ];

    await walkThen(
      tester,
      (_) async {
        expect(find.text('Trilho de teste'), findsOneWidget);
        expect(find.text('Test trail'), findsNothing);
      },
      answerStart: false,
      askToFinish: false,
      locale: const Locale('pt'),
      of: translated,
    );
    await tester.pumpWidget(const SizedBox());
  });

  for (final (way, leave) in <(String, Future<void> Function(WidgetTester))>[
    ('the Back button', (tester) => tester.tap(find.text(en.back))),
    ('the phone back button', (tester) => tester.binding.handlePopRoute()),
    ('a tap outside', (tester) => tester.tapAt(const Offset(400, 150))),
    (
      'a swipe down',
      (tester) => tester.fling(
        find.text(en.start_trail_title),
        const Offset(0, 400),
        1000,
      ),
    ),
  ]) {
    testWidgets('leaving the start question with $way starts no walk', (
      tester,
    ) async {
      await atTheStartQuestion(tester, (settle) async {
        await leave(tester);
        await tester.pumpAndSettle();

        expect(find.byType(TrailMapScreen), findsNothing);
        expect(listens, 0);
      });
    });
  }

  for (final (locale, distance) in [('en', '0.0 km'), ('pt', '0,0 km')]) {
    testWidgets('the progress card is shown in $locale', (tester) async {
      final translations = lookupAppLocalizations(Locale(locale));

      await started(tester, locale: Locale(locale), (_) async {
        expect(find.text(translations.trail_progress), findsOneWidget);
        expect(find.text(translations.trail_time), findsOneWidget);
        expect(
          find.textContaining(
            '$distance ${translations.trail_progress_total('1 km')}',
          ),
          findsOneWidget,
        );
        expect(find.text(translations.finish_trail_button), findsOneWidget);
      });
    });
  }

  testWidgets('the progress card follows the distance walked', (tester) async {
    await started(tester, (settle) async {
      for (final longitude in [-8.41, -8.415]) {
        location.success({'latitude': 37.09, 'longitude': longitude});
        await settle();
      }

      expect(find.textContaining('0.4 km of 1 km'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(0.44, 0.02),
      );
    });
  });

  testWidgets('a refused location keeps the card at zero', (tester) async {
    await started(tester, locationAllowed: false, (_) async {
      expect(listens, 0);
      expect(find.textContaining('0.0 km of 1 km'), findsOneWidget);
      expect(find.text(en.finish_trail_button), findsOneWidget);
    });
  });

  testWidgets('without a key the map is OpenStreetMap and says so', (
    tester,
  ) async {
    await started(tester, env: 'ARCGIS_API_KEY=', (_) async {
      expect(tileUrl(tester), contains('tile.openstreetmap.org'));
      expect(find.text(en.map_osm_attribution), findsOneWidget);
      expect(find.textContaining('Esri'), findsNothing);
    });
  });

  testWidgets('with a key the map is Esri imagery and credits it', (
    tester,
  ) async {
    await started(tester, env: 'ARCGIS_API_KEY=test-key', (_) async {
      expect(
        tileUrl(tester),
        'https://ibasemaps-api.arcgis.com/arcgis/rest/services/'
        'World_Imagery/MapServer/tile/{z}/{y}/{x}?token=test-key',
      );
      expect(find.textContaining('Powered by Esri'), findsOneWidget);
      expect(
        find.textContaining('Imagery: Esri, Vantor, Earthstar Geographics'),
        findsOneWidget,
      );
      expect(find.text(en.map_osm_attribution), findsNothing);
    });
  });

  for (final count in [0, 1]) {
    testWidgets('a trail with $count points marks only those', (tester) async {
      await started(tester, of: withPois(count), (_) async {
        expect(find.byType(PoiMarker), findsNWidgets(count));
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('a point is marked as reached once the user gets there', (
    tester,
  ) async {
    List<bool> reached() => tester
        .widgetList<PoiMarker>(find.byType(PoiMarker))
        .map((marker) => marker.reached)
        .toList();

    await started(tester, (settle) async {
      // Zoomed out, so that both ends of the trail have their marker drawn.
      tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!
          .move(const LatLng(37.09, -8.415), 13);
      await settle();
      expect(reached(), [true, false]);

      location.success({'latitude': 37.09, 'longitude': -8.42});
      await settle();
      expect(reached(), [true, true]);
    });
  });

  testWidgets('the dark theme shows the card and the walk controls', (
    tester,
  ) async {
    await started(tester, theme: AppTheme.dark, (_) async {
      expect(find.text(en.trail_progress), findsOneWidget);
      expect(find.text(en.finish_trail_button), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a narrow phone with large text does not overflow', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await started(
      tester,
      locale: const Locale('pt'),
      env: 'ARCGIS_API_KEY=test-key',
      (_) async {
        expect(tester.takeException(), isNull);
      },
    );
  });
}
