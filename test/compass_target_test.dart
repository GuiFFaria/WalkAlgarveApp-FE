import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/views/screens/compass/compass_target.dart';

Map<String, dynamic> point(Object? coordinates, {bool geometry = true}) => {
  'id': 1,
  if (geometry) 'geometry': {'type': 'Point', 'coordinates': coordinates},
};

String letter(int index) => String.fromCharCode(65 + index);

CompassTarget target(
  List<dynamic> pois, {
  CompassTarget current = const CompassTarget(),
  LatLng? position,
  int firstIndex = 0,
}) => compassTargetFor(
  current: current,
  position: position,
  pois: pois,
  firstIndex: firstIndex,
  letterOf: letter,
);

void main() {
  const here = LatLng(37.09, -8.41);

  group('a point', () {
    test('is read from its coordinates, longitude first', () {
      final found = CompassPoint.tryFrom(
        letter: 'B',
        poi: point([-8.42, 37.1]),
      )!;

      expect(found.letter, 'B');
      expect(found.location, const LatLng(37.1, -8.42));
    });

    test('takes whole numbers too', () {
      expect(
        CompassPoint.tryFrom(letter: 'A', poi: point([-8, 37]))!.location,
        const LatLng(37, -8),
      );
    });

    for (final (what, poi) in <(String, dynamic)>[
      ('no geometry', point(null, geometry: false)),
      ('no coordinates', point(null)),
      ('one coordinate', point([-8.4])),
      ('empty coordinates', point(<double>[])),
      ('text coordinates', point(['-8.4', '37.1'])),
      ('coordinates that are not a list', point('-8.4,37.1')),
      ('a geometry that is not a map', {'geometry': 'here'}),
      ('a latitude out of range', point([-8.4, 91])),
      ('a longitude out of range', point([181, 37.1])),
      ('a coordinate that is not a number', point([double.nan, 37.1])),
      ('no map at all', 'not a point'),
      ('null', null),
    ]) {
      test('without usable coordinates ($what) is none', () {
        expect(CompassPoint.tryFrom(letter: 'A', poi: poi), isNull);
      });
    }
  });

  group('the target', () {
    final pois = [
      point([-8.41, 37.09]),
      point([-8.42, 37.09]),
      point([-8.43, 37.09]),
    ];

    test('is the first point from where it is told to start', () {
      final found = target(pois, position: here, firstIndex: 1);

      expect(found.position, here);
      expect(found.next!.letter, 'B');
      expect(found.next!.poi, same(pois[1]));
    });

    test('skips points that cannot be pointed at, keeping letters', () {
      final found = target([
        point([-8.41, 37.09]),
        point(null, geometry: false),
        point(['x', 'y']),
        point([-8.44, 37.09]),
      ], firstIndex: 1);

      expect(found.next!.letter, 'D');
      expect(found.next!.location, const LatLng(37.09, -8.44));
    });

    test('has no point when only unusable ones are left', () {
      final found = target(
        [
          point([-8.41, 37.09]),
          point(null),
        ],
        position: here,
        firstIndex: 1,
      );

      expect(found.next, isNull);
      expect(found.position, here);
    });

    test('has no point past the last one', () {
      expect(target(pois, firstIndex: 3).next, isNull);
      expect(target(const [], firstIndex: 0).next, isNull);
    });

    test('is the very same object when nothing changed', () {
      final first = target(pois, position: here);

      expect(target(pois, current: first, position: here), same(first));
      expect(
        target(pois, current: first, position: const LatLng(37.09, -8.41)),
        same(first),
      );
    });

    test(
      'is the same object when there is nothing to point at either time',
      () {
        final first = target(const [], position: here);

        expect(target(const [], current: first, position: here), same(first));
      },
    );

    test('is a new one when the position moved', () {
      final first = target(pois, position: here);
      final moved = target(
        pois,
        current: first,
        position: const LatLng(37.09, -8.411),
      );

      expect(moved, isNot(same(first)));
      expect(moved.position, const LatLng(37.09, -8.411));
      expect(moved.next, same(first.next));
    });

    test('is a new one when the next point changed', () {
      final first = target(pois, position: here);
      final onwards = target(
        pois,
        current: first,
        position: here,
        firstIndex: 1,
      );

      expect(onwards, isNot(same(first)));
      expect(onwards.next!.letter, 'B');
    });

    test('is a new one when the position first becomes known', () {
      final first = target(pois);

      expect(target(pois, current: first, position: here).position, here);
    });
  });
}
