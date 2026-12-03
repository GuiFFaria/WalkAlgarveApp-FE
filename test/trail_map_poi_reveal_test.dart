import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'trail_map_history_test.dart' show trail;
import 'trail_map_poi_sheet_test.dart'
    show atTheFirstPoint, close, fix, inSheet, sheet, tapMarker;

// Longitudes about 35 m apart: each is in reach of its own point only.
const points = [-8.41, -8.4104, -8.4108, -8.4112];

Map<String, dynamic> fourPoints() {
  final copy = jsonDecode(jsonEncode(trail)) as Map<String, dynamic>;
  copy['properties']['pois']['features'] = [
    for (final (i, longitude) in points.indexed)
      {
        'id': 11 + i,
        'geometry': {
          'type': 'Point',
          'coordinates': [longitude, 37.09],
        },
        'properties': {'name': 'Point $i'},
      },
  ];
  return copy;
}

List<String> markers() => [
  for (final letter in ['A', 'B', 'C', 'D'])
    if (find
        .descendant(of: find.byType(FlutterMap), matching: find.text(letter))
        .evaluate()
        .isNotEmpty)
      letter,
];

void main() {
  testWidgets('the walk starts with the first two points', (tester) async {
    await atTheFirstPoint(tester, of: fourPoints(), (settle) async {
      expect(markers(), ['A', 'B']);
    });
  });

  testWidgets('reaching a point reveals the one after it', (tester) async {
    await atTheFirstPoint(tester, of: fourPoints(), (settle) async {
      await fix(settle, points[1]);
      expect(markers(), ['A', 'B', 'C']);

      await fix(settle, points[2]);
      expect(markers(), ['A', 'B', 'C', 'D']);
    });
  });

  testWidgets('walking back keeps the revealed points', (tester) async {
    await atTheFirstPoint(tester, of: fourPoints(), (settle) async {
      await fix(settle, points[1]);
      await fix(settle, points[0]);

      expect(markers(), ['A', 'B', 'C']);
    });
  });

  testWidgets('a missed point does not stop the reveal', (tester) async {
    await atTheFirstPoint(tester, of: fourPoints(), (settle) async {
      await fix(settle, points[2]);

      expect(markers(), ['A', 'B', 'C', 'D']);
    });
  });

  testWidgets('a later point can be reopened from its marker', (tester) async {
    await atTheFirstPoint(tester, of: fourPoints(), (settle) async {
      await fix(settle, points[1]);
      await fix(settle, points[2]);
      await close(tester, settle);
      expect(sheet, findsNothing);

      await tapMarker(tester, settle, 'C');
      expect(inSheet('Point 2'), findsOneWidget);
    });
  });
}
