import 'package:flutter_test/flutter_test.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';

import 'achievements_support.dart';

void main() {
  group('Achievements.fromJson', () {
    test('reads the recorded reply of the API', () {
      final data = Achievements.fromJson(fixture('achievements_response'));

      expect(data.balance, 145);
      expect(data.todayEarned, 45);
      expect(data.dailyCap, 300);
      expect(data.badges, hasLength(9));
      expect(data.passport.map((s) => s.trailId), [1, 4]);
    });

    test('reads progress as kilometres or a count and unlocks by date', () {
      final data = Achievements.fromJson(fixture('achievements_response'));
      final bronze = data.track(BadgeTrack.distance).first;

      expect(bronze.tier, BadgeTier.bronze);
      expect(bronze.progress, 12.5);
      expect(bronze.goal, 10);
      expect(bronze.unlocked, isTrue);
      expect(data.track(BadgeTrack.reports).any((b) => b.unlocked), isFalse);
    });

    test('lists each track from bronze to gold', () {
      final data = Achievements.fromJson(fixture('achievements_response'));

      expect(
        data.track(BadgeTrack.trails).map((b) => b.tier),
        BadgeTier.values,
      );
    });

    test('skips a badge of a track this version does not know', () {
      final reply = fixture('achievements_response');
      (reply['badges'] as List).add({
        'track': 'photos',
        'tier': 'bronze',
        'goal': 1,
        'progress': 0.0,
        'unlocked_at': null,
      });

      expect(Achievements.fromJson(reply).badges, hasLength(9));
    });

    test('is empty only without points, stamps and unlocked badges', () {
      final reply = fixture('achievements_response');
      expect(Achievements.fromJson(reply).isEmpty, isFalse);

      final fresh = {
        ...reply,
        'balance': 0,
        'passport': [],
        'badges': [
          for (final b in reply['badges'] as List)
            {...(b as Map), 'unlocked_at': null},
        ],
      };
      expect(Achievements.fromJson(fresh).isEmpty, isTrue);
    });

    test('throws on a reply that is not the achievements', () {
      expect(() => Achievements.fromJson({'detail': 'x'}), throwsA(anything));
    });
  });

  group('PassportStamp.name', () {
    final stamp = Achievements.fromJson(
      fixture('achievements_response'),
    ).passport;

    test('uses the translation of the language', () {
      expect(stamp.first.name('en'), 'Vicentine Route');
      expect(stamp.first.name('pt'), 'Rota Vicentina');
    });

    test('falls back to the name kept with the stamp', () {
      expect(stamp.last.name('en'), 'Ponta da Piedade');
    });
  });

  group('PointsPage.fromJson', () {
    test('reads the recorded reply of the API', () {
      final page = PointsPage.fromJson(fixture('points_response'));

      expect(page.entries.map((e) => e.id), [31, 30, 12]);
      expect(page.entries.map((e) => e.kind), [
        PointsKind.trailCompletion,
        PointsKind.poiFirstVisit,
        PointsKind.reportConfirmed,
      ]);
      expect(page.entries.first.points, 100);
      expect(page.entries.first.trailId, 4);
      expect(page.entries.last.trailId, isNull);
      expect(page.nextBefore, 12);
    });

    test('has no next page when next_before is null', () {
      final page = PointsPage.fromJson({'results': [], 'next_before': null});

      expect(page.entries, isEmpty);
      expect(page.nextBefore, isNull);
    });

    test('lists a kind added to the API later as other points', () {
      final entry = PointsEntry.fromJson({
        'id': 1,
        'kind': 'streak_bonus',
        'points': 5,
        'earned_at': '2026-03-05T16:30:00Z',
        'trail_id': null,
        'trail_name': '',
      });

      expect(entry.kind, PointsKind.other);
    });
  });
}
