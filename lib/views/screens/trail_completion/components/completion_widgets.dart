import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/utils/translations_helper.dart';
import 'package:walk_algarve_app/utils/walk_format.dart';
import 'package:walk_algarve_app/data/stores/walk_store.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// The check mark, the heading and the name of the trail that was walked.
class CompletionTitle extends StatelessWidget {
  const CompletionTitle({super.key, required this.trail});

  final Map<String, dynamic> trail;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final name = TranslationHelper.getValue(
      trail,
      Localizations.localeOf(context).languageCode,
      'name',
    );

    return Column(
      children: [
        CircleAvatar(
          radius: 34,
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.onPrimaryContainer,
          child: const Icon(Icons.check, size: 36),
        ),
        const SizedBox(height: 8),
        Text(
          translations.trail_completed_title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 4),
        Text(
          name,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// Distance, duration and points of a finished [walk].
class CompletionStats extends StatelessWidget {
  const CompletionStats({super.key, required this.walk});

  final Walk walk;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;

    final stats = [
      (
        WalkFormat.distance(walk.distanceKm, locale),
        translations.completion_distance,
      ),
      (
        WalkFormat.duration(walk.endedAt.difference(walk.startedAt)),
        translations.completion_duration,
      ),
      ('${walk.visitedPoiIds.length}', translations.completion_points),
    ];

    // The tiles stay equally tall when a label takes two lines.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (value, label)) in stats.indexed) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: _StatTile(value: value, label: label),
            ),
          ],
        ],
      ),
    );
  }
}

/// Five stars to rate the trail with.
class RatingPicker extends StatelessWidget {
  const RatingPicker({
    super.key,
    required this.rating,
    required this.enabled,
    required this.onChanged,
  });

  final int? rating;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Column(
      children: [
        Text(
          translations.finish_trail_rating,
          style: theme.textTheme.labelLarge,
        ),
        // Shrinks on narrow screens, where five buttons don't fit.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var star = 1; star <= 5; star++)
                IconButton(
                  tooltip: translations.star_count(star),
                  isSelected: star <= (rating ?? 0),
                  iconSize: 34,
                  color: theme.colorScheme.outline,
                  selectedIcon: Icon(
                    Icons.star,
                    color: theme.colorScheme.secondary,
                  ),
                  icon: const Icon(Icons.star_border),
                  onPressed: enabled ? () => onChanged(star) : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surface,
        shape: AppTheme.corners(
          14,
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// What the user sees once the review is published, or is waiting to be.
class CompletionConfirmation extends StatelessWidget {
  const CompletionConfirmation({super.key, required this.published});

  final bool published;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
        child: Column(
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: Icon(published ? Icons.check : Icons.schedule, size: 40),
            ),
            const SizedBox(height: 14),
            Text(
              published
                  ? translations.review_published_title
                  : translations.review_waiting_title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              published
                  ? translations.review_published_body
                  : translations.review_waiting_body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
