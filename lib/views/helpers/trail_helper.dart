import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/condition_store.dart';

/// Reads a trail's facts as the API returns them. Missing facts are null.
class TrailHelper {
  static String photo(Map<String, dynamic> trail) {
    // The API sends an empty address for a trail without a photo.
    return [_properties(trail)['thumbnail_url'], trail['image']]
        .map((url) => url?.toString() ?? '')
        .firstWhere((url) => url.isNotEmpty, orElse: () => '');
  }

  static String? distance(Map<String, dynamic> trail, String locale) {
    final value = _number(_properties(trail)['distance_km'], locale);
    return value == null ? null : '$value km';
  }

  static String? duration(Map<String, dynamic> trail, String locale) {
    // The field is named in minutes but holds hours.
    final value = _number(_properties(trail)['duration_min'], locale);
    return value == null ? null : '$value h';
  }

  static double? distanceKm(Map<String, dynamic> trail) =>
      _value(_properties(trail)['distance_km']);

  static double? durationHours(Map<String, dynamic> trail) =>
      _value(_properties(trail)['duration_min']);

  /// The difficulties the app knows, easiest first.
  static const difficulties = ['easy', 'moderate', 'hard'];

  static String? difficultyKey(Map<String, dynamic> trail) =>
      _text(_properties(trail)['difficulty'])?.toLowerCase();

  static String? type(Map<String, dynamic> trail) {
    final value = _text(_properties(trail)['trail_type']);
    if (value == null) return null;
    return value[0].toUpperCase() + value.substring(1).toLowerCase();
  }

  static bool isCircular(Map<String, dynamic> trail) =>
      type(trail) == 'Circular';

  /// Translates the difficulties the app knows; others are shown as sent.
  static String? difficulty(
    Map<String, dynamic> trail,
    AppLocalizations translations,
  ) {
    final value = _text(_properties(trail)['difficulty']);
    return switch (value?.toLowerCase()) {
      'easy' => translations.difficulty_easy,
      'moderate' => translations.difficulty_moderate,
      'hard' => translations.difficulty_hard,
      _ => value,
    };
  }

  static bool? bikeFriendly(Map<String, dynamic> trail) {
    final value = _properties(trail)['is_bike_friendly'];
    return value is bool ? value : null;
  }

  /// Null without reviews, or on a list saved before they existed.
  /// The tag of the newest active problem, if any.
  static ConditionTag? activeCondition(Map<String, dynamic> trail) {
    final condition = _properties(trail)['active_condition'];
    if (condition is! Map) return null;
    return ConditionTag.values.asNameMap()[condition['tag']] ??
        ConditionTag.other;
  }

  /// [reports] are all the active ones, newest first.
  static void setActiveCondition(
    Map<String, dynamic> trail,
    List<ConditionReport> reports,
  ) {
    final problem = reports
        .where((r) => r.tag != ConditionTag.good)
        .firstOrNull;
    _properties(trail)['active_condition'] = problem == null
        ? null
        : {
            'id': problem.id,
            'tag': problem.tag.name,
            'created_at': problem.createdAt.toIso8601String(),
          };
  }

  static double? averageRating(Map<String, dynamic> trail) {
    final value = _properties(trail)['average_rating'];
    return value is num ? value.toDouble() : null;
  }

  static int? reviewCount(Map<String, dynamic> trail) {
    final value = _properties(trail)['review_count'];
    return value is int ? value : null;
  }

  /// Counts a review just published. An unknown summary is left alone.
  static void addRating(Map<String, dynamic> trail, int rating) {
    final properties = trail['properties'];
    final count = reviewCount(trail);
    final average = averageRating(trail);
    if (properties is! Map || count == null) return;
    if (count > 0 && average == null) return;
    properties['review_count'] = count + 1;
    properties['average_rating'] =
        ((average ?? 0) * count + rating) / (count + 1);
  }

  static void setReviewSummary(
    Map<String, dynamic> trail,
    List<int> ratings,
  ) {
    final properties = trail['properties'];
    if (properties is! Map) return;
    properties['review_count'] = ratings.length;
    properties['average_rating'] = ratings.isEmpty
        ? null
        : ratings.reduce((a, b) => a + b) / ratings.length;
  }

  static bool isFavorite(Map<String, dynamic> trail) {
    final value = _properties(trail)['is_favorite'];
    if (value is num) return value != 0;
    return value.toString().toLowerCase() == 'true';
  }

  static void setFavorite(Map<String, dynamic> trail, bool favorite) {
    final properties = trail['properties'] ??= <String, dynamic>{};
    properties['is_favorite'] = favorite;
  }

  static Map<dynamic, dynamic> _properties(Map<String, dynamic> trail) {
    final properties = trail['properties'];
    return properties is Map ? properties : const {};
  }

  static String? _text(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static double? _value(Object? value) =>
      double.tryParse(value?.toString() ?? '');

  static String? _number(Object? value, String locale) {
    final number = _value(value);
    return number == null ? null : NumberFormat('0.##', locale).format(number);
  }
}
