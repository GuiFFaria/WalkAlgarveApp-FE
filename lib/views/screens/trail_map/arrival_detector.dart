import 'dart:math';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Follows a hiker along a route and tells when they have walked to its end.
///
/// Being near the last point isn't enough, as routes can start there or pass by
/// it, so positions are matched in the order the route is walked.
class ArrivalDetector {
  ArrivalDetector(this.route) {
    for (var i = 1; i < route.length; i++) {
      _starts.add(_length);
      _length += _metres(route[i - 1], route[i]);
    }
  }

  final List<LatLng> route;

  static const _arrivalRadius = 30.0;
  static const _minimumProgress = 0.8;

  /// How far from the route a position still counts as being on it.
  static const _offRoute = 40.0;

  /// How far back and ahead of the progress so far a position is looked for.
  static const _behind = 50.0;
  static const _ahead = 200.0;

  /// Metres a second; widens the search when positions stop arriving, as with
  /// the phone locked.
  static const _topSpeed = 3.0;

  /// Distance along the route to the start of each segment.
  final _starts = <double>[];
  double _length = 0;
  double _progress = 0;
  DateTime? _seenAt;
  bool _arrived = false;

  /// True once, for the position that completes the route.
  bool reached(LatLng position, DateTime at) {
    if (_arrived || route.length < 2) return false;

    final along = _match(position, at);
    if (along != null) {
      _progress = max(_progress, along);
      _seenAt = at;
    }

    return _arrived =
        _seenAt != null &&
        _progress >= _length * _minimumProgress &&
        _metres(position, route.last) <= _arrivalRadius;
  }

  /// The distance along the route of the first stretch near [position] that the
  /// hiker could be on by now.
  double? _match(LatLng position, DateTime at) {
    final seenAt = _seenAt;
    // The hiker must first be seen in the early part of the route.
    final furthest = seenAt == null
        ? max(_ahead, _length * (1 - _minimumProgress))
        : _progress +
              _ahead +
              at.difference(seenAt).inMilliseconds / 1000 * _topSpeed;

    double? best;
    var bestDistance = double.infinity;
    for (var i = 0; i < _starts.length; i++) {
      final (distance, along) = _project(position, i);
      if (distance <= _offRoute &&
          along >= _progress - _behind &&
          along <= furthest) {
        if (distance < bestDistance) {
          best = along;
          bestDistance = distance;
        }
      } else if (best != null) {
        break;
      }
    }
    return best;
  }

  /// How far [position] is from segment [i], and how far along the route the
  /// nearest spot on it lies.
  (double, double) _project(LatLng position, int i) {
    final from = route[i];
    final to = route[i + 1];
    // Flat coordinates are accurate enough over one segment.
    final scale = cos(from.latitude * pi / 180);
    final dx = (to.longitude - from.longitude) * scale;
    final dy = to.latitude - from.latitude;
    final px = (position.longitude - from.longitude) * scale;
    final py = position.latitude - from.latitude;

    final squared = dx * dx + dy * dy;
    final t = squared == 0
        ? 0.0
        : ((px * dx + py * dy) / squared).clamp(0.0, 1.0);
    final nearest = LatLng(
      from.latitude + (to.latitude - from.latitude) * t,
      from.longitude + (to.longitude - from.longitude) * t,
    );

    return (_metres(position, nearest), _starts[i] + _metres(from, to) * t);
  }

  static double _metres(LatLng a, LatLng b) => Geolocator.distanceBetween(
    a.latitude,
    a.longitude,
    b.latitude,
    b.longitude,
  );
}
