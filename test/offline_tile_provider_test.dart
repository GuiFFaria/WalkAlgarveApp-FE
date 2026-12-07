import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/offline_tile_provider.dart';

void main() {
  late Directory folder;
  late OfflineTileProvider provider;
  final layer = TileLayer(urlTemplate: 'unused');

  setUp(() {
    folder = Directory.systemTemp.createTempSync('tiles');
    File('${folder.path}/18_1_2.jpg').writeAsBytesSync([0xFF, 0xD8]);
    provider = OfflineTileProvider(folder);
  });

  tearDown(() {
    provider.dispose();
    folder.deleteSync(recursive: true);
  });

  test('a saved tile is read from its file', () {
    final image = provider.getImage(const TileCoordinates(1, 2, 18), layer);

    expect((image as FileImage).file.path, '${folder.path}/18_1_2.jpg');
  });

  test('a missing tile is asked for from DGT', () {
    const coordinates = TileCoordinates(2, 2, 18);

    expect(provider.getImage(coordinates, layer), isNot(isA<FileImage>()));
    expect(
      provider.getTileUrl(coordinates, layer),
      startsWith('https://geo.dgterritorio.gov.pt/wms/ortos2025?'),
    );
  });
}
