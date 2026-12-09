import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/screens/achievements/badge_style.dart';

/// One card per badge track: its current level and the progress toward the
/// next locked one.
class BadgesSection extends StatelessWidget {
  const BadgesSection({super.key, required this.achievements});

  final Achievements achievements;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final track in BadgeTrack.values)
          if (achievements.track(track) case final badges
              when badges.isNotEmpty)
            _TrackCard(track: track, badges: badges),
      ],
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.track, required this.badges});

  final BadgeTrack track;
  final List<BadgeStatus> badges;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final current = badges.where((b) => b.unlocked).lastOrNull;
    final next = badges.where((b) => !b.unlocked).firstOrNull;
    final title = current == null
        ? track.label(t)
        : '${track.label(t)} · ${current.tier.label(t)}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: next == null
                    ? 1
                    : (next.progress / next.goal).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              next == null
                  ? t.badge_all_unlocked
                  : _progress(context, t, next, hasTier: current != null),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "12 / 50 km to silver", or without a tier yet "0 / 1 confirmed reports".
  String _progress(
    BuildContext context,
    AppLocalizations t,
    BadgeStatus next, {
    required bool hasTier,
  }) {
    final locale = Localizations.localeOf(context).languageCode;
    final base = next.track == BadgeTrack.distance
        ? t.badge_progress_distance(
            NumberFormat('0.#', locale).format(next.progress),
            next.goal,
          )
        : t.badge_progress_count(next.progress.floor(), next.goal);
    if (hasTier) {
      return '$base ${t.badge_to_tier(next.tier.label(t).toLowerCase())}';
    }
    return switch (next.track) {
      BadgeTrack.distance => base,
      BadgeTrack.trails => '$base ${t.badge_unit_trails}',
      BadgeTrack.reports => '$base ${t.badge_unit_reports}',
    };
  }
}
