import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/badge_unlocks.dart';

BadgeStatus badge(BadgeTrack track, BadgeTier tier, {bool unlocked = false}) =>
    BadgeStatus(
      track: track,
      tier: tier,
      goal: 1,
      progress: unlocked ? 1 : 0,
      unlockedAt: unlocked ? DateTime.utc(2026, 3, 1) : null,
    );

void main() {
  final distanceBronze = badge(
    BadgeTrack.distance,
    BadgeTier.bronze,
    unlocked: true,
  );
  final trailsBronze = badge(
    BadgeTrack.trails,
    BadgeTier.bronze,
    unlocked: true,
  );
  final reportsBronze = badge(BadgeTrack.reports, BadgeTier.bronze);

  group('BadgeUnlocks.diff', () {
    test('has nothing fresh the first time, but records what is unlocked', () {
      final diff = BadgeUnlocks.diff([
        distanceBronze,
        trailsBronze,
        reportsBronze,
      ], null);

      expect(diff.fresh, isEmpty);
      expect(diff.unlockedKeys, {'distance:bronze', 'trails:bronze'});
    });

    test('finds the badges unlocked since they were last seen', () {
      final diff = BadgeUnlocks.diff(
        [distanceBronze, trailsBronze, reportsBronze],
        {'distance:bronze'},
      );

      expect(diff.fresh.map((b) => b.key), ['trails:bronze']);
    });

    test('has nothing fresh when every unlocked badge was seen', () {
      final diff = BadgeUnlocks.diff(
        [distanceBronze, reportsBronze],
        {'distance:bronze'},
      );

      expect(diff.fresh, isEmpty);
    });

    test('never counts a locked badge', () {
      final diff = BadgeUnlocks.diff([reportsBronze], <String>{});

      expect(diff.fresh, isEmpty);
      expect(diff.unlockedKeys, isEmpty);
    });

    test('tells apart the tiers of one track', () {
      final silver = badge(
        BadgeTrack.distance,
        BadgeTier.silver,
        unlocked: true,
      );
      final diff = BadgeUnlocks.diff(
        [distanceBronze, silver],
        {'distance:bronze'},
      );

      expect(diff.fresh.map((b) => b.key), ['distance:silver']);
    });

    test('has nothing fresh for no badges', () {
      expect(BadgeUnlocks.diff(const [], <String>{}).fresh, isEmpty);
    });
  });
}
