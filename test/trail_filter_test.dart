import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/views/screens/trails_list/helpers/trail_filter.dart';

Map<String, dynamic> trail(
  int id, {
  String? name,
  num? km,
  num? hours,
  String? difficulty,
  String? type,
  bool? bikes,
  num? rating,
}) =>
    {
      'id': id,
      'properties': {
        'name': name ?? 'Trail $id',
        'distance_km': km,
        'duration_min': hours,
        'difficulty': difficulty,
        'trail_type': type,
        'is_bike_friendly': bikes,
        'average_rating': rating,
      },
    };

List<int> ids(
  List<Map<String, dynamic>> trails, {
  TrailFilter filter = const TrailFilter(),
  String query = '',
  String language = 'en',
}) =>
    filterTrails(trails, filter, query: query, locale: language)
        .map((t) => t['id'] as int)
        .toList();

void main() {
  test('the search ignores case, accents and surrounding spaces', () {
    final trails = [
      trail(1, name: 'Percurso do São João'),
      trail(2, name: 'Serra de Monchique'),
    ];

    expect(ids(trails, query: ' SAO joao '), [1]);
    expect(ids(trails, query: 'sérra'), [2]);
    // The same accent typed as a separate mark.
    expect(ids(trails, query: 'São'), [1]);
  });

  test('the search reads the name in the current language', () {
    final trails = [trail(1, name: 'Seven Valleys')];
    trails.first['properties']['translations'] = [
      {'language': 'pt', 'name': 'Sete Vales'},
    ];

    expect(ids(trails, query: 'vales', language: 'pt'), [1]);
    expect(ids(trails, query: 'vales'), isEmpty);
  });

  test('filters combine', () {
    final trails = [
      trail(1,
          km: 5, hours: 2, difficulty: 'Easy', type: 'CIRCULAR', bikes: true),
      trail(2,
          km: 5, hours: 2, difficulty: 'Hard', type: 'CIRCULAR', bikes: true),
      trail(3,
          km: 20, hours: 2, difficulty: 'easy', type: 'CIRCULAR', bikes: true),
      trail(4,
          km: 5, hours: 9, difficulty: 'Easy', type: 'CIRCULAR', bikes: true),
      trail(5,
          km: 5, hours: 2, difficulty: 'Easy', type: 'LINEAR', bikes: true),
      trail(6,
          km: 5, hours: 2, difficulty: 'Easy', type: 'CIRCULAR', bikes: false),
    ];
    const filter = TrailFilter(
      difficulties: {'easy'},
      maxDistance: 5,
      maxDuration: 2,
      circular: true,
      bikesOnly: true,
    );

    expect(ids(trails, filter: filter), [1]);
  });

  test('several difficulties show any of them', () {
    final trails = [
      trail(1, difficulty: 'Easy'),
      trail(2, difficulty: 'Moderate'),
      trail(3, difficulty: 'Hard'),
    ];
    const filter = TrailFilter(difficulties: {'easy', 'hard'});

    expect(ids(trails, filter: filter), [1, 3]);
  });

  test('a filter hides trails without the value', () {
    final trails = [trail(1)];

    for (final filter in const [
      TrailFilter(difficulties: {'easy'}),
      TrailFilter(maxDistance: 10),
      TrailFilter(maxDuration: 10),
      TrailFilter(circular: true),
      TrailFilter(circular: false),
      TrailFilter(bikesOnly: true),
    ]) {
      expect(ids(trails, filter: filter), isEmpty);
    }
    expect(ids(trails), [1]);
  });

  for (final (sort, expected) in [
    (TrailSort.distance, [2, 3, 1, 4]),
    (TrailSort.duration, [3, 1, 2, 4]),
    (TrailSort.difficulty, [1, 3, 2, 4]),
    (TrailSort.rating, [2, 1, 3, 4]),
  ]) {
    test('sorting by ${sort.name} puts trails without it last', () {
      final trails = [
        trail(4, difficulty: 'Expert'),
        trail(1, km: 9, hours: 3, difficulty: 'Easy', rating: 4),
        trail(2, km: 3, hours: 5, difficulty: 'Hard', rating: 4.5),
        trail(3, km: 7, hours: 1, difficulty: 'Moderate', rating: 2),
      ];

      expect(ids(trails, filter: TrailFilter(sort: sort)), expected);
    });
  }

  test('ties keep the order they came in, and the list is not changed', () {
    final trails = [
      for (var id = 40; id > 0; id--) trail(id, km: 5),
    ];
    final before = [...trails];

    expect(ids(trails), [for (var id = 40; id > 0; id--) id]);
    expect(trails, before);
  });

  test('each filter counts once and sorting does not', () {
    expect(const TrailFilter(sort: TrailSort.rating).activeCount, 0);
    expect(
      const TrailFilter(
        difficulties: {'easy', 'hard'},
        maxDistance: 5,
        maxDuration: 2,
        circular: false,
        bikesOnly: true,
      ).activeCount,
      6,
    );
  });
}
