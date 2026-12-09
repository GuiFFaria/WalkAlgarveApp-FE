import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/screens/achievements/badge_style.dart';

/// One card per badge track, with its three levels and the progress toward
/// the next locked one.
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
    final next = badges.where((b) => !b.unlocked).firstOrNull;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(track.icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    track.label(t),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final badge in badges) Expanded(child: _Medal(badge)),
              ],
            ),
            const SizedBox(height: 14),
            if (next == null)
              Text(
                t.badge_all_unlocked,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.tertiary,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              _NextLevel(next),
          ],
        ),
      ),
    );
  }
}

class _Medal extends StatelessWidget {
  const _Medal(this.badge);

  final BadgeStatus badge;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final unlockedAt = badge.unlockedAt;
    final caption = unlockedAt == null
        ? t.badge_locked
        : t.badge_unlocked_on(
            DateFormat.yMMMd(locale).format(unlockedAt.toLocal()),
          );

    return Semantics(
      label: '${badge.trackName(t)}, ${badge.tierName(t)}, $caption',
      excludeSemantics: true,
      child: Column(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: badge.unlocked
                ? badge.tierColor
                : theme.colorScheme.surfaceContainerHighest,
            child: Icon(
              badge.unlocked ? badge.trackIcon : Icons.lock_outline,
              color: badge.unlocked
                  ? Colors.white
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            badge.tierName(t),
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _NextLevel extends StatelessWidget {
  const _NextLevel(this.badge);

  final BadgeStatus badge;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final fraction = (badge.progress / badge.goal).clamp(0.0, 1.0);
    final progress = badge.track == BadgeTrack.distance
        ? t.badge_progress_distance(
            NumberFormat('0.0', locale).format(badge.progress),
            badge.goal,
          )
        : t.badge_progress_count(badge.progress.floor(), badge.goal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t.badge_next_level(badge.tierName(t)),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(progress, style: theme.textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 8,
            color: badge.tierColor,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}
