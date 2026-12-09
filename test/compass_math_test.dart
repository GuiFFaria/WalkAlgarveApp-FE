import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/compass/helpers/compass_math.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  test('whole degrees stay between 0 and 359', () {
    expect(wholeDegrees(0), 0);
    expect(wholeDegrees(359.4), 359);
    expect(wholeDegrees(359.6), 0);
    expect(wholeDegrees(360), 0);
    expect(wholeDegrees(-90), 270);
    expect(wholeDegrees(725), 5);
  });

  test('spoken degrees go in steps and wrap at north', () {
    expect(coarseDegrees(252), 250);
    expect(coarseDegrees(252.5), 255);
    expect(coarseDegrees(357.4), 355);
    expect(coarseDegrees(357.5), 0);
    expect(coarseDegrees(359.9), 0);
    expect(coarseDegrees(-3), 355);
    expect(coarseDegrees(0), 0);
  });

  test('north spans both sides of 0', () {
    for (final degrees in [348.75, 359.9, 0.0, 11.2, -5.0, 360.0]) {
      expect(compassPoint(degrees), 'n', reason: '$degrees');
    }
    expect(compassPoint(348.7), 'nnw');
    expect(compassPoint(11.25), 'nne');
    expect(compassPoint(250), 'wsw');
    expect(compassPoint(-90), 'w');
  });

  test('bearings are measured clockwise from north', () {
    const from = LatLng(37, -8);

    expect(bearingBetween(from, const LatLng(37.01, -8)), closeTo(0, 0.1));
    expect(bearingBetween(from, const LatLng(37, -7.99)), closeTo(90, 0.1));
    expect(bearingBetween(from, const LatLng(36.99, -8)), closeTo(180, 0.1));
    expect(bearingBetween(from, const LatLng(37, -8.01)), closeTo(270, 0.1));
  });

  test('distance is the straight line between two places', () {
    expect(
      metresBetween(const LatLng(37.09, -8.41), const LatLng(37.09, -8.42)),
      closeTo(890, 5),
    );
  });

  test('distances turn into kilometres from 1000 m', () {
    expect(formatStraightDistance(0, 'en'), '0 m');
    expect(formatStraightDistance(619.6, 'en'), '620 m');
    expect(formatStraightDistance(999.6, 'en'), '1.0 km');
    expect(formatStraightDistance(2345, 'pt'), '2,3 km');
  });

  test('coordinates follow the language', () {
    const position = LatLng(37.08779, -8.41671);

    expect(formatCoordinates(position, 'en', en), '37.0878° N · 8.4167° W');
    expect(formatCoordinates(position, 'pt', pt), '37,0878° N · 8,4167° O');
  });

  test('coordinates south and east are named as such', () {
    expect(
      formatCoordinates(const LatLng(-1.5, 2.25), 'en', en),
      '1.5000° S · 2.2500° E',
    );
  });

  test('every compass point is named in both languages', () {
    for (final translations in [en, pt]) {
      for (final point in compassPoints) {
        expect(translations.compass_direction_name(point), isNotEmpty);
        expect(translations.compass_direction_short(point), isNotEmpty);
      }
    }
    expect(pt.compass_direction_name('wsw'), 'Oeste-sudoeste');
    expect(pt.compass_direction_short('wsw'), 'OSO');
    expect(en.compass_direction_short('wsw'), 'WSW');
  });
}
