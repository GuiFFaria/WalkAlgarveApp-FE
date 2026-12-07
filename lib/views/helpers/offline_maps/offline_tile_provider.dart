import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import 'tile_grid.dart';

/// Draws a tile from the downloaded files, and from DGT where there is none.
class OfflineTileProvider extends NetworkTileProvider {
  final Directory directory;

  OfflineTileProvider(this.directory);

  @override
  String getTileUrl(TileCoordinates coordinates, TileLayer options) =>
      dgtTileUri(_tile(coordinates)).toString();

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final file = File('${directory.path}/${tileFileName(_tile(coordinates))}');
    return file.existsSync()
        ? FileImage(file)
        : super.getImage(coordinates, options);
  }

  Tile _tile(TileCoordinates coordinates) =>
      (z: coordinates.z, x: coordinates.x, y: coordinates.y);
}
