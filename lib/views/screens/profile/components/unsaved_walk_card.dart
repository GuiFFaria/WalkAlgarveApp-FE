import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/utils/walk_format.dart';
import 'package:walk_algarve_app/data/stores/walk_store.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// A walk the API turned down, with what the user can do about it.
class UnsavedWalkCard extends StatelessWidget {
  const UnsavedWalkCard({
    super.key,
    required this.walk,
    required this.onRetry,
    required this.onDiscard,
  });

  final RefusedWalk walk;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSecondaryContainer;
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(walk.startedAt.toLocal());
    final distance = WalkFormat.distance(
      walk.distanceKm,
      Localizations.localeOf(context).languageCode,
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: ShapeDecoration(
        color: theme.colorScheme.secondaryContainer,
        shape: AppTheme.corners(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            translations.unsaved_walk_title,
            style: theme.textTheme.titleSmall?.copyWith(color: color),
          ),
          const SizedBox(height: 4),
          Text(
            '$date · $distance',
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onDiscard,
                child: Text(translations.discard),
              ),
              TextButton(onPressed: onRetry, child: Text(translations.retry)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Asks before a walk is deleted for good.
Future<bool> confirmDiscardWalk(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final translations = AppLocalizations.of(dialogContext)!;

      return AlertDialog(
        title: Text(translations.discard_walk_title),
        content: Text(translations.discard_walk_body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(translations.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(translations.discard),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
