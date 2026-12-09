import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/services/offline_maps/offline_tile_provider.dart';
import 'package:walk_algarve_app/views/screens/offline_maps/offline_maps_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_details/components/offline_map_section.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/tile_failures.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'offline_maps_support.dart';
import 'trail_map_history_test.dart' show trail;
import 'trail_map_redesign_test.dart' show started, tileUrl;
import 'trail_map_tile_fallback_test.dart' show failTiles;

Future<void> show(
  WidgetTester tester,
  Widget screen, {
  Locale locale = const Locale('en'),
}) => tester.pumpWidget(
  ChangeNotifierProvider(
    create: (_) => LocaleProvider(),
    child: MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: screen,
    ),
  ),
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));
  final section = Scaffold(
    body: OfflineMapSection(trail: trail as Map<String, dynamic>),
  );

  testWidgets('a trail downloads its map and then says it is there', (
    tester,
  ) async {
    useTemporaryMaps();
    mockConnection(() => true);
    final answer = Completer<http.Response>();

    await http.runWithClient(() async {
      await show(tester, section);
      await tester.tap(find.text(en.offline_map_download));
      await tester.pump();

      expect(find.text(en.offline_map_downloading(0)), findsOneWidget);
      expect(find.text(en.cancel), findsOneWidget);

      answer.complete(jpeg());
      await tester.pumpAndSettle();

      expect(find.text(en.offline_map_ready('0.0 MB')), findsOneWidget);
      expect(find.text(en.offline_map_download), findsNothing);
    }, () => MockClient((_) => answer.future));
  });

  testWidgets('downloading without a connection says why, in Portuguese', (
    tester,
  ) async {
    useTemporaryMaps();
    mockConnection(() => false);
    await show(tester, section, locale: const Locale('pt'));

    await tester.tap(find.text(pt.offline_map_download));
    await tester.pumpAndSettle();

    expect(find.text(pt.offline_map_offline), findsOneWidget);
    expect(find.text(pt.offline_map_download), findsOneWidget);
  });

  testWidgets('the list shows each map and deletes it after asking', (
    tester,
  ) async {
    final maps = useTemporaryMaps();
    saveMap(maps, 6);
    await show(tester, const OfflineMapsScreen(), locale: const Locale('pt'));

    expect(find.text('Test trail PT'), findsOneWidget);
    expect(find.textContaining('4,2 MB'), findsOneWidget);

    await tester.tap(find.byTooltip(pt.offline_map_delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pt.cancel));
    await tester.pumpAndSettle();
    expect(maps.find(6), isNotNull);

    await tester.tap(find.byTooltip(pt.offline_map_delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pt.delete));
    await tester.pumpAndSettle();

    expect(maps.find(6), isNull);
    expect(find.text(pt.offline_maps_empty_title), findsOneWidget);
  });

  testWidgets('the list without maps explains how to get one', (tester) async {
    useTemporaryMaps();
    await show(tester, const OfflineMapsScreen());

    expect(find.text(en.offline_maps_empty_body), findsOneWidget);
  });

  testWidgets('a downloaded trail draws its files, credited to DGT', (
    tester,
  ) async {
    saveMap(useTemporaryMaps(), 6);

    await started(tester, env: 'ARCGIS_API_KEY=test-key', (_) async {
      final layer = tester.widget<TileLayer>(find.byType(TileLayer));
      expect(layer.tileProvider, isA<OfflineTileProvider>());
      expect(layer.maxNativeZoom, 18);
      expect(tileUrl(tester), contains('dgterritorio'));
      expect(find.textContaining('DGT Ortofotos 2025'), findsOneWidget);
      expect(find.textContaining('Esri'), findsNothing);
      // Refused tiles must not swap a downloaded map for OpenStreetMap.
      expect(layer.errorTileCallback, isNull);
    });
  });

  testWidgets('another trail keeps the usual imagery', (tester) async {
    saveMap(useTemporaryMaps(), 99);

    await started(tester, env: 'ARCGIS_API_KEY=test-key', (_) async {
      expect(tileUrl(tester), contains('arcgis'));
      await failTiles(tester, TileFailures.limit - 1);
    });
  });
}
