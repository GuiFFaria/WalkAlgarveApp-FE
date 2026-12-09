import 'dart:math';

import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/utils/trail_helper.dart';
import 'package:walk_algarve_app/views/screens/trails_list/helpers/trail_filter.dart';
import 'package:walk_algarve_app/views/screens/trails_list/components/trail_filter_chips.dart';

/// Returns the chosen filter, or null when the sheet is closed without one.
Future<TrailFilter?> showTrailFilterSheet(
  BuildContext context, {
  required TrailFilter filter,
  required List<Map<String, dynamic>> trails,
  required String locale,
  required int Function(TrailFilter) count,
}) {
  return showModalBottomSheet<TrailFilter>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _TrailFilterSheet(
      filter: filter,
      trails: trails,
      locale: locale,
      count: count,
    ),
  );
}

class _TrailFilterSheet extends StatefulWidget {
  final TrailFilter filter;
  final List<Map<String, dynamic>> trails;
  final String locale;
  final int Function(TrailFilter) count;

  const _TrailFilterSheet({
    required this.filter,
    required this.trails,
    required this.locale,
    required this.count,
  });

  @override
  State<_TrailFilterSheet> createState() => _TrailFilterSheetState();
}

class _TrailFilterSheetState extends State<_TrailFilterSheet> {
  late TrailFilter draft = widget.filter;

  void _set(TrailFilter changed) => setState(() => draft = changed);

  /// The slider's far end, which means no limit.
  int _longest(double? Function(Map<String, dynamic>) value) => widget.trails
      .map((trail) => value(trail)?.ceil() ?? 0)
      .fold(0, max);

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final longestDistance = _longest(TrailHelper.distanceKm);
    final longestDuration = _longest(TrailHelper.durationHours);

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
        );

    Widget option(String label, bool selected, TrailFilter whenTapped) =>
        ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          backgroundColor: colors.surface,
          selectedColor: colors.primaryContainer,
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
          ),
          onSelected: (_) => _set(whenTapped),
        );

    List<Widget> limit({
      required int longest,
      required double? value,
      required String unit,
      required String Function(String) title,
      required TrailFilter Function(double?) changed,
    }) {
      // A slider needs at least two stops.
      if (longest < 2) return const [];
      final position = min(value ?? longest.toDouble(), longest.toDouble());
      final label = value == null
          ? translations.filter_no_limit
          : trailAmount(value, unit, widget.locale);

      return [
        heading(title(label)),
        Slider(
          min: 1,
          max: longest.toDouble(),
          divisions: longest - 1,
          value: max(position, 1),
          label: label,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          onChanged: (chosen) => _set(
            changed(chosen >= longest ? null : chosen.roundToDouble()),
          ),
        ),
      ];
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      translations.filters,
                      style: theme.textTheme.titleLarge,
                    ),
                    heading(translations.filter_difficulty),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final key in TrailHelper.difficulties)
                          option(
                            trailDifficultyLabel(key, translations),
                            draft.difficulties.contains(key),
                            draft.copyWith(
                              difficulties: draft.difficulties.contains(key)
                                  ? ({...draft.difficulties}..remove(key))
                                  : {...draft.difficulties, key},
                            ),
                          ),
                      ],
                    ),
                    ...limit(
                      longest: longestDistance,
                      value: draft.maxDistance,
                      unit: 'km',
                      title: translations.filter_max_distance,
                      changed: (value) =>
                          draft.copyWith(maxDistance: () => value),
                    ),
                    ...limit(
                      longest: longestDuration,
                      value: draft.maxDuration,
                      unit: 'h',
                      title: translations.filter_max_duration,
                      changed: (value) =>
                          draft.copyWith(maxDuration: () => value),
                    ),
                    heading(translations.filter_route_type),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (label, circular) in [
                          (translations.filter_all_routes, null),
                          (translations.filter_circular, true),
                          (translations.filter_linear, false),
                        ])
                          option(
                            label,
                            draft.circular == circular,
                            draft.copyWith(circular: () => circular),
                          ),
                      ],
                    ),
                    heading(translations.filter_bikes),
                    Wrap(
                      children: [
                        option(
                          translations.filter_bikes_only,
                          draft.bikesOnly,
                          draft.copyWith(bikesOnly: !draft.bikesOnly),
                        ),
                      ],
                    ),
                    heading(translations.sort_by),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final sort in TrailSort.values)
                          option(
                            trailSortLabel(sort, translations),
                            draft.sort == sort,
                            draft.copyWith(sort: sort),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _set(TrailFilter(sort: draft.sort)),
                child: Text(translations.clear_filters),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, draft),
              child: Text(translations.show_trails(widget.count(draft))),
            ),
          ],
        ),
      ),
    );
  }
}
