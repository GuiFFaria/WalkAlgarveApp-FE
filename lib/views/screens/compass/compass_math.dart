import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/walk_format.dart';

/// The sixteen points of the compass, clockwise from north.
const compassPoints = [
  'n', 'nne', 'ne', 'ene', 'e', 'ese', 'se', 'sse', //
  's', 'ssw', 'sw', 'wsw', 'w', 'wnw', 'nw', 'nnw',
];

double normalizeDegrees(double degrees) => (degrees % 360 + 360) % 360;

/// Whole degrees from 0 to 359.
int wholeDegrees(double degrees) => normalizeDegrees(degrees).round() % 360;

/// Degrees rounded to the nearest [step], for what is read aloud.
int coarseDegrees(double degrees, {int step = 5}) =>
    (normalizeDegrees(degrees) / step).round() * step % 360;

String compassPoint(double degrees) =>
    compassPoints[((normalizeDegrees(degrees) + 11.25) ~/ 22.5) % 16];

double bearingBetween(LatLng from, LatLng to) => normalizeDegrees(
  Geolocator.bearingBetween(
    from.latitude,
    from.longitude,
    to.latitude,
    to.longitude,
  ),
);

double metresBetween(LatLng from, LatLng to) => Geolocator.distanceBetween(
  from.latitude,
  from.longitude,
  to.latitude,
  to.longitude,
);

String formatStraightDistance(double metres, String locale) =>
    metres.round() < 1000
    ? '${metres.round()} m'
    : WalkFormat.distance(metres / 1000, locale);

String formatCoordinates(
  LatLng position,
  String locale,
  AppLocalizations translations,
) {
  final number = NumberFormat('0.0000', locale);
  String part(double value, String positive, String negative) =>
      '${number.format(value.abs())}° '
      '${translations.compass_direction_short(value < 0 ? negative : positive)}';

  return '${part(position.latitude, 'n', 's')} · '
      '${part(position.longitude, 'e', 'w')}';
}
