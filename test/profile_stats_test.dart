import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/favorites_store.dart';
import 'package:walk_algarve_app/views/helpers/profile_stats.dart';

Map<String, dynamic> trail(int id, bool favorite) => {
  'id': id,
  'properties': {'is_favorite': favorite},
};

void signIn({Map<String, Object> extra = const {}}) {
  SharedPreferences.setMockInitialValues({
    'auth_token': 'old',
    'user': jsonEncode({'id': 7}),
    ...extra,
  });
}

ProfileStats stats({bool fresh = true, bool renews = true}) => ProfileStats(
  ensureFreshToken: () async => fresh,
  refreshToken: () async {
    if (renews) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', 'new');
    }
    return renews;
  },
);

Future<T> api<T>(
  Future<T> Function() action,
  Future<http.Response> Function(http.Request request) handler,
) => http.runWithClient(
  action,
  () => MockClient((request) => handler(request)),
);

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

void main() {
  setUp(() => dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api'));

  group('favorites', () {
    test('counts the trails marked as favorite', () async {
      signIn();

      final count = await api(
        () => stats().favorites(),
        (_) async => json([trail(1, true), trail(2, false), trail(3, true)]),
      );

      expect(count, 2);
    });

    test('reads a list of features too', () async {
      signIn();

      final count = await api(
        () => stats().favorites(),
        (_) async => json({
          'features': [trail(1, true), trail(2, true)],
        }),
      );

      expect(count, 2);
    });

    test('is zero when no trail is a favorite', () async {
      signIn();

      final count = await api(
        () => stats().favorites(),
        (_) async => json([trail(1, false)]),
      );

      expect(count, 0);
    });

    test('is zero when there are no trails', () async {
      signIn();

      expect(await api(() => stats().favorites(), (_) async => json([])), 0);
    });

    test('asks for every trail, signed in', () async {
      signIn();
      late http.Request sent;

      await api(() => stats().favorites(), (request) async {
        sent = request;
        return json([]);
      });

      expect(sent.url.toString(), 'http://api.test/api/trails/');
      expect(sent.headers['Authorization'], 'Bearer old');
    });

    test('applies changes still waiting to be sent', () async {
      signIn(
        extra: {
          'pending_favorites': jsonEncode([
            {'trail_id': 2, 'favorite': true, 'user_id': 7},
            {'trail_id': 1, 'favorite': false, 'user_id': 7},
            {'trail_id': 9, 'favorite': true, 'user_id': 8},
          ]),
        },
      );

      final count = await api(
        () => stats().favorites(),
        (_) async => json([trail(1, true), trail(3, true)]),
      );

      expect(count, 2);
    });

    test('is unknown when it never could be read', () async {
      signIn();

      final count = await api(
        () => stats().favorites(),
        (_) async => throw http.ClientException('offline'),
      );

      expect(count, isNull);
    });

    test('is unknown after an error reply', () async {
      signIn();

      final count = await api(
        () => stats().favorites(),
        (_) async => json({'detail': 'oops'}, 500),
      );

      expect(count, isNull);
    });

    test('is unknown for a reply that is not a trail list', () async {
      signIn();

      final count = await api(
        () => stats().favorites(),
        (_) async => http.Response('<html>sign in</html>', 200),
      );

      expect(count, isNull);
    });

    test('keeps the last count when offline', () async {
      signIn();
      await api(
        () => stats().favorites(),
        (_) async => json([trail(1, true), trail(2, true)]),
      );

      final count = await api(
        () => stats().favorites(),
        (_) async => throw http.ClientException('offline'),
      );

      expect(count, 2);
    });

    test('does not use another account\'s last count', () async {
      signIn(
        extra: {
          'cached_favorite_trails': jsonEncode({
            'user_id': 8,
            'ids': [1, 2],
          }),
        },
      );

      final count = await api(
        () => stats().favorites(),
        (_) async => throw http.ClientException('offline'),
      );

      expect(count, isNull);
    });

    test('does not ask the API without a usable token', () async {
      signIn();
      var asked = false;

      final count = await api(() => stats(fresh: false).favorites(), (_) async {
        asked = true;
        return json([trail(1, true)]);
      });

      expect(asked, isFalse);
      expect(count, isNull);
    });

    test('renews the token after a 401 and asks again', () async {
      signIn();
      final tokens = <String?>[];

      final count = await api(() => stats().favorites(), (request) async {
        tokens.add(request.headers['Authorization']);
        return request.headers['Authorization'] == 'Bearer new'
            ? json([trail(1, true)])
            : json({}, 401);
      });

      expect(tokens, ['Bearer old', 'Bearer new']);
      expect(count, 1);
    });
  });

  test('a favorite change announces that the count may have moved', () async {
    signIn();
    final before = ProfileStats.changes.value;

    // Offline, so the change is only queued.
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => ['none'],
        );
    await api(
      () => FavoritesStore(refreshToken: () async => false).setFavorite(1, true),
      (_) async => throw http.ClientException('offline'),
    );

    expect(ProfileStats.changes.value, greaterThan(before));
  });

  group('zones', () {
    test('counts the zones owned', () async {
      signIn();

      final count = await api(
        () => stats().zones(),
        (_) async => json({
          'zones_owned': [1, 4, 5],
        }),
      );

      expect(count, 3);
    });

    test('is zero when the user owns none', () async {
      signIn();

      final count = await api(
        () => stats().zones(),
        (_) async => json({'zones_owned': []}),
      );

      expect(count, 0);
    });

    test('is zero when the reply names no zones', () async {
      signIn();

      expect(await api(() => stats().zones(), (_) async => json({})), 0);
    });

    test('asks for the user\'s zones, signed in', () async {
      signIn();
      late http.Request sent;

      await api(() => stats().zones(), (request) async {
        sent = request;
        return json({'zones_owned': []});
      });

      expect(sent.url.toString(), 'http://api.test/api/user/zones/');
      expect(sent.headers['Authorization'], 'Bearer old');
    });

    test('renews the token after a 401 and asks again', () async {
      signIn();
      final tokens = <String?>[];

      final count = await api(() => stats().zones(), (request) async {
        tokens.add(request.headers['Authorization']);
        return request.headers['Authorization'] == 'Bearer new'
            ? json({
                'zones_owned': [2],
              })
            : json({}, 401);
      });

      expect(tokens, ['Bearer old', 'Bearer new']);
      expect(count, 1);
    });

    test('is unknown when the token cannot be renewed', () async {
      signIn();

      final count = await api(
        () => stats(renews: false).zones(),
        (_) async => json({}, 401),
      );

      expect(count, isNull);
    });

    test('is unknown when never read and offline', () async {
      signIn();

      final count = await api(
        () => stats().zones(),
        (_) async => throw http.ClientException('offline'),
      );

      expect(count, isNull);
    });

    test('keeps the zones last read when offline', () async {
      signIn(extra: {'cached_user_zones': '[1, 2]'});

      final count = await api(
        () => stats().zones(),
        (_) async => throw http.ClientException('offline'),
      );

      expect(count, 2);
    });

    test('is unknown for a reply that is not the zones object', () async {
      signIn();

      final count = await api(() => stats().zones(), (_) async => json([1]));

      expect(count, isNull);
    });
  });
}
