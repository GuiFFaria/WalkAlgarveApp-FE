import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/achievements_store.dart';

import 'achievements_support.dart';

AchievementsStore store() => AchievementsStore(refreshToken: () async => false);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': 'token',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connect(true);
  });

  group('loadAchievements', () {
    test('reads the totals, badges and passport with the token', () async {
      final requests = <http.Request>[];
      final result = await withApi(
        api(requests: requests),
        () => store().loadAchievements(),
      );

      expect(result.status, AchievementsStatus.loaded);
      expect(result.data!.balance, 145);
      expect(
        requests.single.url.toString(),
        'http://api.test/api/user/achievements/',
      );
      expect(requests.single.headers['Authorization'], 'Bearer token');
    });

    test('saves the reading and serves it when offline', () async {
      await withApi(api(), () => store().loadAchievements());
      connect(false);
      final result = await store().loadAchievements();

      expect(result.status, AchievementsStatus.offline);
      expect(result.data!.balance, 145);
    });

    test('has no data offline when nothing was ever saved', () async {
      connect(false);
      final result = await store().loadAchievements();

      expect(result.status, AchievementsStatus.offline);
      expect(result.data, isNull);
    });

    test('does not serve the saved copy of another account', () async {
      await withApi(api(), () => store().loadAchievements());
      SharedPreferences.setMockInitialValues({
        ...{
          for (final key in (await SharedPreferences.getInstance()).getKeys())
            key: (await SharedPreferences.getInstance()).get(key)!,
        },
        'user': '{"id": 8}',
      });
      connect(false);

      final result = await store().loadAchievements();

      expect(result.data, isNull);
    });

    test('keeps the saved copy when the API fails', () async {
      await withApi(api(), () => store().loadAchievements());
      final result = await withApi(
        api(status: 500),
        () => store().loadAchievements(),
      );

      expect(result.status, AchievementsStatus.failed);
      expect(result.data!.balance, 145);
    });

    test('fails on a reply that is not the achievements', () async {
      final result = await withApi(
        (_) async => http.Response('<html>Wi-Fi sign in</html>', 200),
        () => store().loadAchievements(),
      );

      expect(result.status, AchievementsStatus.failed);
      expect(result.data, isNull);
    });

    test('reports an ended session on 401', () async {
      final result = await withApi(
        api(status: 401),
        () => store().loadAchievements(),
      );

      expect(result.status, AchievementsStatus.sessionExpired);
      expect(result.data, isNull);
    });

    test('treats 403 as a failure that keeps the saved copy', () async {
      await withApi(api(), () => store().loadAchievements());
      final result = await withApi(
        api(status: 403),
        () => store().loadAchievements(),
      );

      expect(result.status, AchievementsStatus.failed);
      expect(result.data!.balance, 145);
    });

    test('fails when nobody is signed in', () async {
      SharedPreferences.setMockInitialValues({});

      final result = await store().loadAchievements();

      expect(result.status, AchievementsStatus.failed);
    });
  });

  group('loadPoints', () {
    test('asks for the newest page with the page size', () async {
      final requests = <http.Request>[];
      final result = await withApi(
        api(requests: requests),
        () => store().loadPoints(),
      );

      expect(result.page!.entries, hasLength(3));
      expect(result.page!.nextBefore, 12);
      expect(requests.single.url.queryParameters, {
        'limit': '${AchievementsStore.pageSize}',
      });
    });

    test('asks for the page after the cursor', () async {
      final requests = <http.Request>[];
      await withApi(
        api(
          requests: requests,
          pages: {
            12: {'results': [], 'next_before': null},
          },
        ),
        () => store().loadPoints(before: 12),
      );

      expect(requests.single.url.queryParameters['before'], '12');
    });

    test('saves only the newest page', () async {
      await withApi(
        api(
          pages: {
            null: fixture('points_response'),
            12: {
              'results': [
                {
                  'id': 5,
                  'kind': 'poi_first_visit',
                  'points': 10,
                  'earned_at': '2026-02-01T10:00:00Z',
                  'trail_id': 1,
                  'trail_name': 'Older',
                },
              ],
              'next_before': null,
            },
          },
        ),
        () async {
          await store().loadPoints();
          await store().loadPoints(before: 12);
        },
      );
      connect(false);

      final newest = await store().loadPoints();
      final older = await store().loadPoints(before: 12);

      expect(newest.page!.entries.map((e) => e.id), [31, 30, 12]);
      expect(older.status, AchievementsStatus.offline);
      expect(older.page, isNull);
    });

    test('reports a rejected cursor as a failure', () async {
      final result = await withApi(
        api(status: 400),
        () => store().loadPoints(before: 12),
      );

      expect(result.status, AchievementsStatus.failed);
    });
  });

  group('clear', () {
    test('removes the saved readings but not the seen badges', () async {
      await withApi(api(), () async {
        await store().loadAchievements();
        await store().loadPoints();
      });
      final prefs = await SharedPreferences.getInstance();
      await AchievementsStore.saveSeenBadges(prefs, 7, {'distance:bronze'});

      await AchievementsStore.clear();

      expect(prefs.containsKey(AchievementsStore.achievementsKey), isFalse);
      expect(prefs.containsKey(AchievementsStore.pointsKey), isFalse);
      expect(AchievementsStore.seenBadges(prefs, 7), {'distance:bronze'});
    });
  });

  test('signing out removes the saved readings', () async {
    await withApi(api(), () async {
      await store().loadAchievements();
      await store().loadPoints();
    });

    await AuthProvider().logout();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(AchievementsStore.achievementsKey), isFalse);
    expect(prefs.containsKey(AchievementsStore.pointsKey), isFalse);
  });

  group('seen badges', () {
    test('are null for an account that never had any saved', () async {
      final prefs = await SharedPreferences.getInstance();

      expect(AchievementsStore.seenBadges(prefs, 7), isNull);
    });

    test('are kept apart for each account', () async {
      final prefs = await SharedPreferences.getInstance();
      await AchievementsStore.saveSeenBadges(prefs, 7, {'a:bronze'});
      await AchievementsStore.saveSeenBadges(prefs, 8, <String>{});

      expect(AchievementsStore.seenBadges(prefs, 7), {'a:bronze'});
      expect(AchievementsStore.seenBadges(prefs, 8), isEmpty);
    });
  });
}
