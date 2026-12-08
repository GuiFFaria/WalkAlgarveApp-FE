import 'package:walk_algarve_app/views/helpers/trail_helper.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';

enum TrailSort { distance, duration, difficulty, rating }

/// What the walker asked to see of a zone's trails.
class TrailFilter {
  /// Lower case, as in [TrailHelper.difficulties]; empty shows all.
  final Set<String> difficulties;
  final double? maxDistance;
  final double? maxDuration;

  /// Null shows both kinds of route.
  final bool? circular;
  final bool bikesOnly;
  final TrailSort sort;

  const TrailFilter({
    this.difficulties = const {},
    this.maxDistance,
    this.maxDuration,
    this.circular,
    this.bikesOnly = false,
    this.sort = TrailSort.distance,
  });

  /// The nullable filters take a function, so they can be set back to null.
  TrailFilter copyWith({
    Set<String>? difficulties,
    double? Function()? maxDistance,
    double? Function()? maxDuration,
    bool? Function()? circular,
    bool? bikesOnly,
    TrailSort? sort,
  }) =>
      TrailFilter(
        difficulties: difficulties ?? this.difficulties,
        maxDistance: maxDistance == null ? this.maxDistance : maxDistance(),
        maxDuration: maxDuration == null ? this.maxDuration : maxDuration(),
        circular: circular == null ? this.circular : circular(),
        bikesOnly: bikesOnly ?? this.bikesOnly,
        sort: sort ?? this.sort,
      );

  int get activeCount =>
      difficulties.length +
      [maxDistance, maxDuration, circular].nonNulls.length +
      (bikesOnly ? 1 : 0);

  bool _allows(Map<String, dynamic> trail) {
    bool within(double? value, double? max) =>
        max == null || (value != null && value <= max);

    return (difficulties.isEmpty ||
            difficulties.contains(TrailHelper.difficultyKey(trail))) &&
        within(TrailHelper.distanceKm(trail), maxDistance) &&
        within(TrailHelper.durationHours(trail), maxDuration) &&
        (circular == null ||
            TrailHelper.type(trail) == (circular! ? 'Circular' : 'Linear')) &&
        (!bikesOnly || TrailHelper.bikeFriendly(trail) == true);
  }

  /// Lower comes first; null goes last.
  double? _rank(Map<String, dynamic> trail) {
    switch (sort) {
      case TrailSort.distance:
        return TrailHelper.distanceKm(trail);
      case TrailSort.duration:
        return TrailHelper.durationHours(trail);
      case TrailSort.difficulty:
        final key = TrailHelper.difficultyKey(trail);
        final index = TrailHelper.difficulties.indexOf(key ?? '');
        return index < 0 ? null : index.toDouble();
      case TrailSort.rating:
        final rating = TrailHelper.averageRating(trail);
        return rating == null ? null : -rating;
    }
  }
}

/// A new list of the [trails] that match, in the filter's order.
List<Map<String, dynamic>> filterTrails(
  List<Map<String, dynamic>> trails,
  TrailFilter filter, {
  required String query,
  required String locale,
}) {
  final wanted = _fold(query);
  bool named(Map<String, dynamic> trail) =>
      wanted.isEmpty ||
      _fold(TranslationHelper.getValue(trail, locale, 'name'))
          .contains(wanted);

  final matches = [
    for (final (index, trail) in trails.indexed)
      if (filter._allows(trail) && named(trail))
        (rank: filter._rank(trail) ?? double.infinity, index: index),
  ]..sort((a, b) {
      final order = a.rank.compareTo(b.rank);
      // List.sort alone does not keep ties in order.
      return order != 0 ? order : a.index.compareTo(b.index);
    });

  return [for (final match in matches) trails[match.index]];
}

const _accented = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
const _plain = 'aaaaaeeeeiiiiooooouuuucn';

String _fold(String text) => text
    .trim()
    .toLowerCase()
    // Accents can also arrive as separate marks.
    .replaceAll(RegExp(r'[̀-ͯ]'), '')
    .split('')
    .map((letter) {
  final index = _accented.indexOf(letter);
  return index < 0 ? letter : _plain[index];
}).join();
