import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.functions.dart';

// GeoJSON order: longitude, then latitude.
Map<String, dynamic> point(double lng, double lat) => {
  'geometry': {
    'coordinates': [lng, lat],
  },
};

Map<String, dynamic> trail({
  List<List<double>> path = const [],
  List<dynamic>? pois,
}) => {
  'geometry': {'coordinates': path},
  'properties': {
    if (pois != null) 'pois': {'features': pois},
  },
};

void main() {
  test('the route is read as latitude and longitude, in order', () {
    final path = extractPath(
      trail(
        path: [
          [-8.0, 37.0],
          [-7.9, 37.1],
        ],
      ),
    );

    expect(path, const [LatLng(37.0, -8.0), LatLng(37.1, -7.9)]);
  });

  test('an empty route has no points', () {
    expect(extractPath(trail()), isEmpty);
  });

  test('the points of interest are those of the trail', () {
    final poi = point(-8.0, 37.0);

    expect(extractPois(trail(pois: [poi])), [poi]);
  });

  test('a trail without points of interest has none', () {
    expect(extractPois(trail()), isEmpty);
    expect(extractPois(<String, dynamic>{}), isEmpty);
  });

  test('points of interest are lettered from A', () {
    expect([0, 1, 25].map(poiLetter), ['A', 'B', 'Z']);
  });

  test('a point counts as reached within 25 metres, not farther', () {
    const user = LatLng(37.0, -8.0);

    // About 24 m and 26 m north.
    expect(isUserNearPoi(user, point(-8.0, 37.000216)), isTrue);
    expect(isUserNearPoi(user, point(-8.0, 37.000234)), isFalse);
  });

  test('points of interest are ordered by distance from the start', () {
    final near = point(-8.0, 37.001);
    final far = point(-8.0, 37.01);
    final walk = trail(
      path: [
        [-8.0, 37.0],
        [-8.0, 37.02],
      ],
      pois: [far, near],
    );

    sortPoisByDistanceFromStart(walk);

    expect(extractPois(walk), [near, far]);
  });

  test('without a route the points of interest keep their order', () {
    final near = point(-8.0, 37.001);
    final far = point(-8.0, 37.01);
    final walk = trail(pois: [far, near]);

    sortPoisByDistanceFromStart(walk);

    expect(extractPois(walk), [far, near]);
  });

  test('sorting a trail without points of interest does nothing', () {
    expect(() => sortPoisByDistanceFromStart(trail()), returnsNormally);
  });
}
