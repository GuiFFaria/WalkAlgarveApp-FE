import 'dart:math';

import 'package:latlong2/latlong.dart';

const offlineMinZoom = 12;
const offlineMaxZoom = 18;
const offlineCorridorMeters = 250.0;

const dgtWmsUrl = 'https://geo.dgterritorio.gov.pt/wms/ortos2025';

typedef Tile = ({int z, int x, int y});

String tileFileName(Tile tile) => '${tile.z}_${tile.x}_${tile.y}.jpg';

/// DGT only serves a WMS, so each tile is asked for by its Web Mercator box.
Uri dgtTileUri(Tile tile) {
  const half = 20037508.342789244;
  final size = 2 * half / (1 << tile.z);
  final west = -half + tile.x * size;
  final north = half - tile.y * size;
  return Uri.parse(
    '$dgtWmsUrl?service=WMS&version=1.3.0&request=GetMap'
    '&layers=Ortos2025-RGB&styles=&crs=EPSG:3857'
    '&bbox=$west,${north - size},${west + size},$north'
    '&width=256&height=256&format=image/jpeg',
  );
}

/// The tiles that come within [corridorMeters] of [path], without repeats.
Set<Tile> tilesAlong(
  List<LatLng> path, {
  double corridorMeters = offlineCorridorMeters,
  int minZoom = offlineMinZoom,
  int maxZoom = offlineMaxZoom,
}) {
  final tiles = <Tile>{};
  if (path.isEmpty) return tiles;

  for (var z = minZoom; z <= maxZoom; z++) {
    final count = 1 << z;
    Point<double> project(LatLng point) {
      final latitude = point.latitude * pi / 180;
      return Point(
        (point.longitude + 180) / 360 * count,
        (1 - log(tan(latitude) + 1 / cos(latitude)) / pi) / 2 * count,
      );
    }

    // A single point is a segment that starts and ends on it.
    for (var i = 0; i < max(1, path.length - 1); i++) {
      final from = path[i];
      final to = path[min(i + 1, path.length - 1)];
      final a = project(from);
      final b = project(to);
      final latitude = (from.latitude + to.latitude) / 2 * pi / 180;
      final reach = corridorMeters / (40075016.686 * cos(latitude) / count);

      final lastX = (max(a.x, b.x) + reach).floor();
      final lastY = (max(a.y, b.y) + reach).floor();
      for (var x = (min(a.x, b.x) - reach).floor(); x <= lastX; x++) {
        for (var y = (min(a.y, b.y) - reach).floor(); y <= lastY; y++) {
          if (_distanceToSquare(a, b, x, y) <= reach) {
            tiles.add((z: z, x: x, y: y));
          }
        }
      }
    }
  }
  return tiles;
}

/// Between the segment [a]-[b] and the unit square at [x], [y].
double _distanceToSquare(Point<double> a, Point<double> b, int x, int y) {
  if (_crosses(a, b, x, y)) return 0;

  double toSquare(Point<double> p) => Point(
    max(max(x - p.x, p.x - x - 1), 0.0),
    max(max(y - p.y, p.y - y - 1), 0.0),
  ).magnitude;

  double toSegment(num cornerX, num cornerY) {
    final corner = Point(cornerX.toDouble(), cornerY.toDouble());
    final ab = b - a;
    final length = ab.x * ab.x + ab.y * ab.y;
    final along = length == 0
        ? 0.0
        : (((corner.x - a.x) * ab.x + (corner.y - a.y) * ab.y) / length).clamp(
            0.0,
            1.0,
          );
    return corner.distanceTo(Point(a.x + ab.x * along, a.y + ab.y * along));
  }

  return [
    toSquare(a),
    toSquare(b),
    toSegment(x, y),
    toSegment(x + 1, y),
    toSegment(x, y + 1),
    toSegment(x + 1, y + 1),
  ].reduce(min);
}

bool _crosses(Point<double> a, Point<double> b, int x, int y) {
  var enter = 0.0;
  var leave = 1.0;
  for (final (start, delta, low) in [
    (a.x, b.x - a.x, x),
    (a.y, b.y - a.y, y),
  ]) {
    if (delta == 0) {
      if (start < low || start > low + 1) return false;
      continue;
    }
    final first = (low - start) / delta;
    final second = (low + 1 - start) / delta;
    enter = max(enter, min(first, second));
    leave = min(leave, max(first, second));
  }
  return enter <= leave;
}
