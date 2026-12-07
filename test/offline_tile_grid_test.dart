import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/tile_grid.dart';

void main() {
  const start = LatLng(37.09, -8.42);
  const end = LatLng(37.09, -8.38);

  test('an empty path needs no tiles', () {
    expect(tilesAlong(const []), isEmpty);
  });

  test('a single point is covered at every zoom from 12 to 18', () {
    final tiles = tilesAlong(const [start]);

    expect(tiles.map((t) => t.z).toSet(), {12, 13, 14, 15, 16, 17, 18});
    // The tile under the point at zoom 12.
    expect(tiles, contains((z: 12, x: 1952, y: 1593)));
  });

  test('the corridor reaches 250 m from the path and no further', () {
    // At zoom 18 a tile here is about 122 m across.
    final rows = tilesAlong(const [
      start,
      end,
    ], minZoom: 18).map((t) => t.y).toSet();

    expect(rows.length, inInclusiveRange(5, 6));
  });

  test('a long segment is covered in the middle, not only at its ends', () {
    final middle = tilesAlong(const [LatLng(37.09, -8.40)], minZoom: 18);

    expect(tilesAlong(const [start, end], minZoom: 18), containsAll(middle));
  });

  test('a diagonal path takes fewer tiles than its bounding box', () {
    final tiles = tilesAlong(const [start, LatLng(37.12, -8.38)], minZoom: 18);
    final columns = tiles.map((t) => t.x).toSet().length;
    final rows = tiles.map((t) => t.y).toSet().length;

    expect(tiles.length, lessThan(columns * rows / 2));
  });

  test('a tile is asked for by its Web Mercator box', () {
    final uri = dgtTileUri((z: 1, x: 0, y: 0));
    final box = uri.queryParameters['bbox']!.split(',').map(double.parse);

    expect(uri.host, 'geo.dgterritorio.gov.pt');
    expect(uri.queryParameters['layers'], 'Ortos2025-RGB');
    expect(uri.queryParameters['crs'], 'EPSG:3857');
    expect(uri.queryParameters['format'], 'image/jpeg');
    expect(box, [-20037508.342789244, 0, 0, 20037508.342789244]);
  });
}
