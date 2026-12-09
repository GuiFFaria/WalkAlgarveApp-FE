import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/views/screens/trail_map/controllers/arrival_detector.dart';

/// A point some metres east and north of a spot in the Algarve.
LatLng at(double east, [double north = 0]) =>
    LatLng(37 + north / 111320, -8 + east / (111320 * cos(37 * pi / 180)));

/// The spots passed when going through the corners, one every [step] metres.
List<(double, double)> through(
  List<(double, double)> corners, {
  double step = 20,
}) {
  final spots = [corners.first];
  for (var i = 1; i < corners.length; i++) {
    final (fromEast, fromNorth) = corners[i - 1];
    final (east, north) = corners[i];
    final length = sqrt(pow(east - fromEast, 2) + pow(north - fromNorth, 2));
    final steps = (length / step).ceil();
    for (var s = 1; s <= steps; s++) {
      spots.add((
        fromEast + (east - fromEast) * s / steps,
        fromNorth + (north - fromNorth) * s / steps,
      ));
    }
  }
  return spots;
}

/// Feeds a detector the way a walk does, and counts the arrivals it reports.
class Hiker {
  Hiker(List<(double, double)> route)
    : detector = ArrivalDetector([for (final (e, n) in route) at(e, n)]);

  final ArrivalDetector detector;
  var time = DateTime(2026, 7, 1, 9);
  var arrivals = 0;

  /// One position, [after] the previous one.
  bool seen(double east, double north, [int after = 15]) {
    time = time.add(Duration(seconds: after));
    final arrived = detector.reached(at(east, north), time);
    if (arrived) arrivals++;
    return arrived;
  }

  void walk(List<(double, double)> corners) {
    for (final (east, north) in through(corners)) {
      seen(east, north);
    }
  }
}

const straight = [(0.0, 0.0), (1000.0, 0.0)];

/// Starts and ends at the same spot.
const loop = [
  (0.0, 0.0),
  (400.0, 0.0),
  (400.0, 300.0),
  (0.0, 300.0),
  (0.0, 0.0),
];

/// Ends 25 m from where it starts, after a long way round.
const nearlyClosed = [
  (0.0, 0.0),
  (500.0, 0.0),
  (500.0, 200.0),
  (0.0, 200.0),
  (0.0, 25.0),
];

void main() {
  test('walking the whole route arrives once, near its end', () {
    final hiker = Hiker(straight);

    hiker.walk([(0, 0), (940, 0)]);
    expect(hiker.arrivals, 0);

    hiker.walk([(940, 0), (1000, 0), (1020, 0), (1000, 0)]);
    expect(hiker.arrivals, 1);
  });

  test('the end counts from 30 metres away, not farther', () {
    final hiker = Hiker(straight)..walk([(0, 0), (900, 0)]);

    expect(hiker.seen(965, 0), isFalse);
    expect(hiker.seen(975, 0), isTrue);
  });

  test('a position slightly off the route still follows it', () {
    final hiker = Hiker(straight)..walk([(0, 30), (1000, 20)]);

    expect(hiker.arrivals, 1);
  });

  test('long stretches between route points are followed', () {
    // The route has points only at both ends, a kilometre apart.
    final hiker = Hiker(straight);
    for (var east = 0.0; east <= 1000; east += 100) {
      hiker.seen(east, 0, 80);
    }

    expect(hiker.arrivals, 1);
  });

  test('passing near the end before walking the route does not count', () {
    final hiker = Hiker(nearlyClosed)..walk([(0, 0), (0, 25), (0, 0)]);

    expect(hiker.arrivals, 0);

    hiker.walk(nearlyClosed);
    expect(hiker.arrivals, 1);
  });

  test('a loop counts only after going round it', () {
    final hiker = Hiker(loop)..seen(0, 0);
    for (var i = 0; i < 200; i++) {
      hiker.seen(i.isEven ? 3 : -3, 0);
    }
    expect(hiker.arrivals, 0);

    hiker.walk(loop);
    expect(hiker.arrivals, 1);
  });

  test('a loop counts when positions are missing for part of it', () {
    final hiker = Hiker(loop)
      ..seen(0, 0)
      ..seen(400, 150, 600)
      ..seen(0, 0, 600);

    expect(hiker.arrivals, 1);
  });

  test('a way out and back counts only on return', () {
    const outAndBack = [(0.0, 0.0), (600.0, 0.0), (0.0, 0.0)];
    final hiker = Hiker(outAndBack)..walk([(0, 0), (600, 0)]);
    expect(hiker.arrivals, 0);

    hiker.walk([(600, 0), (0, 0)]);
    expect(hiker.arrivals, 1);
  });

  test('a long gap in positions is caught up', () {
    // As when the phone stays locked for most of the walk.
    final hiker = Hiker(straight)..seen(0, 0);

    expect(hiker.seen(1000, 0, 600), isTrue);
  });

  test('reaching the end faster than anyone walks does not count', () {
    final hiker = Hiker(straight)..seen(0, 0);

    expect(hiker.seen(1000, 0, 30), isFalse);
  });

  test('joining the route far along does not count', () {
    final hiker = Hiker(straight);
    hiker.seen(700, 0);
    hiker.walk([(700, 0), (1000, 0)]);

    expect(hiker.arrivals, 0);
  });

  test('walking the route backwards does not count', () {
    final hiker = Hiker(straight)..walk([(1000, 0), (0, 0)]);

    expect(hiker.arrivals, 0);
  });

  test('a route of fewer than two points is never completed', () {
    for (final route in [
      <(double, double)>[],
      [(0.0, 0.0)],
    ]) {
      expect(Hiker(route).seen(0, 0), isFalse);
    }
  });
}
