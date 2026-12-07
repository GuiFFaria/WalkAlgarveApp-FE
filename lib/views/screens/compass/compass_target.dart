import 'package:latlong2/latlong.dart';

/// What the trail map tells the compass about the walk.
class CompassTarget {
  final LatLng? position;
  final CompassPoint? next;

  const CompassTarget({this.position, this.next});
}

/// A point of interest, with the letter of its map marker.
class CompassPoint {
  final String letter;
  final Map<String, dynamic> poi;
  final LatLng location;

  const CompassPoint._(this.letter, this.poi, this.location);

  /// Null for a point without usable coordinates, which has nothing to point at.
  static CompassPoint? tryFrom({required String letter, required dynamic poi}) {
    if (poi is! Map<String, dynamic>) return null;
    final location = _locationOf(poi);
    return location == null ? null : CompassPoint._(letter, poi, location);
  }

  static LatLng? _locationOf(Map<String, dynamic> poi) {
    final geometry = poi['geometry'];
    final coordinates = geometry is Map ? geometry['coordinates'] : null;
    if (coordinates is! List || coordinates.length < 2) return null;
    final longitude = coordinates[0];
    final latitude = coordinates[1];
    if (longitude is! num || latitude is! num) return null;
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      return null;
    }
    return LatLng(latitude.toDouble(), longitude.toDouble());
  }
}

/// The target for [position] and the first usable point from [firstIndex] on.
///
/// Gives back [current] itself when nothing changed, so that there is nothing
/// to allocate or notify.
CompassTarget compassTargetFor({
  required CompassTarget current,
  required LatLng? position,
  required List<dynamic> pois,
  required int firstIndex,
  required String Function(int index) letterOf,
}) {
  var index = firstIndex;
  CompassPoint? next;
  while (index < pois.length) {
    final poi = pois[index];
    // Compared before building one, as this runs for every position.
    if (identical(current.next?.poi, poi)) {
      next = current.next;
      break;
    }
    next = CompassPoint.tryFrom(letter: letterOf(index), poi: poi);
    if (next != null) break;
    index++;
  }

  if (current.position == position && identical(current.next, next)) {
    return current;
  }
  return CompassTarget(position: position, next: next);
}
