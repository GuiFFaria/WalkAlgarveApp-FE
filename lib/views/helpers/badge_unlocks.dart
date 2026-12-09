import 'package:walk_algarve_app/views/helpers/achievements.dart';

/// What a reading of the badges adds to those already seen.
class BadgeDiff {
  const BadgeDiff({required this.fresh, required this.unlockedKeys});

  /// Unlocked since the last reading, in the order the API lists them.
  final List<BadgeStatus> fresh;

  /// Every unlocked badge, to save once the user has seen them.
  final Set<String> unlockedKeys;
}

/// Finds the badges to celebrate, without depending on any screen.
class BadgeUnlocks {
  /// [seen] is null for an account whose badges were never read: those it
  /// already holds are not news, so nothing is fresh.
  static BadgeDiff diff(Iterable<BadgeStatus> badges, Set<String>? seen) {
    final unlocked = [
      for (final badge in badges)
        if (badge.unlocked) badge,
    ];
    return BadgeDiff(
      fresh: seen == null
          ? const []
          : [
              for (final badge in unlocked)
                if (!seen.contains(badge.key)) badge,
            ],
      unlockedKeys: {for (final badge in unlocked) badge.key},
    );
  }
}
