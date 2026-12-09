import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/screens/trails_list/helpers/trail_filter.dart';

String trailDifficultyLabel(String key, AppLocalizations translations) =>
    switch (key) {
      'easy' => translations.difficulty_easy,
      'moderate' => translations.difficulty_moderate,
      _ => translations.difficulty_hard,
    };

String trailSortLabel(TrailSort sort, AppLocalizations translations) =>
    switch (sort) {
      TrailSort.distance => translations.sort_distance,
      TrailSort.duration => translations.sort_duration,
      TrailSort.difficulty => translations.sort_difficulty,
      TrailSort.rating => translations.sort_rating,
    };

String trailAmount(double value, String unit, String locale) =>
    '${NumberFormat('0.##', locale).format(value)} $unit';

/// One removable chip for each active filter.
class TrailFilterChips extends StatelessWidget {
  final TrailFilter filter;
  final String locale;
  final ValueChanged<TrailFilter> onChanged;

  const TrailFilterChips({
    super.key,
    required this.filter,
    required this.locale,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;

    Widget chip(String label, TrailFilter without) => InputChip(
          label: Text(label),
          backgroundColor: colors.primaryContainer,
          side: BorderSide(color: colors.primary),
          onDeleted: () => onChanged(without),
        );

    return Wrap(
      spacing: 8,
      children: [
        for (final key in filter.difficulties)
          chip(
            trailDifficultyLabel(key, translations),
            filter.copyWith(
              difficulties: {...filter.difficulties}..remove(key),
            ),
          ),
        if (filter.maxDistance case final max?)
          chip(
            translations.filter_up_to(trailAmount(max, 'km', locale)),
            filter.copyWith(maxDistance: () => null),
          ),
        if (filter.maxDuration case final max?)
          chip(
            translations.filter_up_to(trailAmount(max, 'h', locale)),
            filter.copyWith(maxDuration: () => null),
          ),
        if (filter.circular case final circular?)
          chip(
            circular
                ? translations.filter_circular
                : translations.filter_linear,
            filter.copyWith(circular: () => null),
          ),
        if (filter.bikesOnly)
          chip(
            translations.bike_friendly,
            filter.copyWith(bikesOnly: false),
          ),
      ],
    );
  }
}
