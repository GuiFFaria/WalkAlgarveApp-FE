import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/tile_failures.dart';

import 'trail_map_redesign_test.dart' hide main;

class _FailedTile extends Fake implements TileImage {}

void reportConnectivity(WidgetTester tester, List<String> results) {
  const channel = MethodChannel('dev.fluttercommunity.plus/connectivity');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (_) async => results,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
}

Future<void> failTiles(WidgetTester tester, int count) async {
  final onError = tester
      .widget<TileLayer>(find.byType(TileLayer))
      .errorTileCallback!;
  for (var i = 0; i < count; i++) {
    onError(_FailedTile(), Exception('refused'), null);
  }
  await tester.pump();
  await tester.pump();
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  const withKey = 'ARCGIS_API_KEY=test-key';

  testWidgets('refused satellite tiles switch the map to OpenStreetMap', (
    tester,
  ) async {
    await started(tester, env: withKey, (_) async {
      reportConnectivity(tester, ['wifi']);
      await failTiles(tester, TileFailures.limit);

      expect(tileUrl(tester), contains('tile.openstreetmap.org'));
      expect(find.text(en.map_osm_attribution), findsOneWidget);
      expect(find.textContaining('Esri'), findsNothing);
    });
  });

  testWidgets('a few failed tiles keep the satellite map', (tester) async {
    await started(tester, env: withKey, (_) async {
      reportConnectivity(tester, ['wifi']);
      await failTiles(tester, TileFailures.limit - 1);

      expect(tileUrl(tester), contains('arcgis'));
    });
  });

  testWidgets('failed tiles while offline keep the satellite map', (
    tester,
  ) async {
    await started(tester, env: withKey, (_) async {
      reportConnectivity(tester, ['none']);
      await failTiles(tester, TileFailures.limit);

      expect(tileUrl(tester), contains('arcgis'));
    });
  });

  test('failures spread over a long walk do not add up', () {
    final failures = TileFailures();
    final start = DateTime(2026);

    for (var i = 0; i < TileFailures.limit * 3; i++) {
      expect(failures.add(start.add(TileFailures.window * i)), isFalse);
    }
  });
}
