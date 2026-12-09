import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

final startedAt = DateTime(2026, 7, 1, 11);
final endedAt = DateTime(2026, 7, 1, 12, 30);

Walk walk({Object? trailId = 6}) => Walk(
  trailId: trailId,
  startedAt: startedAt,
  endedAt: endedAt,
  distanceKm: 5.12345,
  visitedPoiIds: [11, 12],
  completed: true,
);

/// A fake API that keeps one record per client_uuid, as the real one does.
class Api {
  final records = <String, Map<String, dynamic>>{};
  final requests = <http.Request>[];

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    if (request.method == 'PATCH') {
      final id = int.parse(request.url.pathSegments.reversed.elementAt(1));
      final record = records.values.firstWhere((r) => r['id'] == id);
      return http.Response(jsonEncode(record..addAll(body)), 200);
    }
    final uuid = body['client_uuid'] as String;
    final repeat = records.containsKey(uuid);
    final record = records.putIfAbsent(
      uuid,
      () => {...body, 'id': 31 + records.length},
    );
    return http.Response(jsonEncode(record), repeat ? 200 : 201);
  }
}

Future<T> against<T>(
  Future<http.Response> Function(http.Request) api,
  Future<T> Function() action,
) => http.runWithClient(action, () => MockClient(api));

Future<List<dynamic>> waiting() async {
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString('pending_walks') ?? '[]');
}

String describe(http.Request r) => '${r.method} ${r.url.path}';

Future<http.Response> offline(http.Request _) async =>
    throw http.ClientException('offline');

void main() {
  late WalkStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'old',
      'refresh_token': 'refresh',
      'user': '{"id": 7}',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    store = WalkStore(refreshToken: AuthProvider().tryRefreshAccessToken);
  });

  Future<void> save(Walk walk) async {
    await store.add(walk);
    await store.sync();
  }

  test('sends a finished walk in one request, with times in UTC', () async {
    final api = Api();

    await against(api.handle, () => save(walk()));

    final request = api.requests.single;
    expect(describe(request), 'POST /api/users/7/history/');
    expect(request.headers['Authorization'], 'Bearer old');
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    expect(
      body.remove('client_uuid'),
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
          r'[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(body, {
      'trail': 6,
      'visited_at': startedAt.toUtc().toIso8601String(),
      'ended_at': endedAt.toUtc().toIso8601String(),
      'duration_actual_min': 90,
      'distance_actual_km': 5.123,
      'pois_visited': [11, 12],
      'completed': true,
    });
    expect(await waiting(), isEmpty);
  });

  test(
    'counts a walk the API confirmed, so points can be read again',
    () async {
      final before = WalkStore.saves.value;

      await against(Api().handle, () => save(walk()));

      expect(WalkStore.saves.value, before + 1);
    },
  );

  test('does not count a walk that could not be sent', () async {
    final before = WalkStore.saves.value;

    await against(offline, () => save(walk()));

    expect(WalkStore.saves.value, before);
  });

  test('each walk gets its own ID', () async {
    final api = Api();

    await against(api.handle, () async {
      await save(walk());
      await save(walk());
    });

    expect(api.records, hasLength(2));
  });

  test('an offline walk is sent once later, with its original times', () async {
    final api = Api();

    await against(offline, () => save(walk()));
    expect(await waiting(), hasLength(1));

    await against(api.handle, () async {
      await store.sync();
      await store.sync();
    });

    final body = jsonDecode(api.requests.single.body) as Map<String, dynamic>;
    expect(body['visited_at'], startedAt.toUtc().toIso8601String());
    expect(body['ended_at'], endedAt.toUtc().toIso8601String());
    expect(body.keys, isNot(contains('user_id')));
    expect(await waiting(), isEmpty);
  });

  test(
    'after a lost reply the same record is updated, not duplicated',
    () async {
      final api = Api();

      await against((request) async {
        await api.handle(request);
        throw http.ClientException('reply lost');
      }, () => save(walk()));
      await against(api.handle, store.sync);

      expect(api.records, hasLength(1));
      expect(api.requests.map(describe), [
        'POST /api/users/7/history/',
        'POST /api/users/7/history/',
        'PATCH /api/users/7/history/31/',
      ]);
      final update = jsonDecode(api.requests.last.body) as Map<String, dynamic>;
      expect(update.keys, {
        'ended_at',
        'duration_actual_min',
        'distance_actual_km',
        'pois_visited',
        'completed',
      });
      expect(await waiting(), isEmpty);
    },
  );

  test('a walk keeps waiting until the update goes through', () async {
    final api = Api();

    Future<http.Response> losingUpdates(http.Request request) async {
      final response = await api.handle(request);
      return request.method == 'PATCH' || response.statusCode == 201
          ? http.Response('', 503)
          : response;
    }

    await against(losingUpdates, () async {
      await save(walk());
      await store.sync();
    });

    expect(api.requests.last.method, 'PATCH');
    expect(await waiting(), hasLength(1));
  });

  final unconfirmed = <String, Future<http.Response> Function(http.Request)>{
    'a lost connection': offline,
    'a slow server': (_) async => throw TimeoutException('slow'),
    'a server error': (_) async => http.Response('', 500),
    'a busy server': (_) async => http.Response('', 429),
    'a redirect': (_) async => http.Response('', 302),
    'a Wi-Fi sign-in page': (_) async => http.Response('<html>', 200),
    'a reply about another walk': (_) async =>
        http.Response('{"id": 1, "client_uuid": "other"}', 201),
  };
  unconfirmed.forEach((situation, api) {
    test('$situation keeps the walk waiting', () async {
      await against(api, () => save(walk()));

      expect(await waiting(), hasLength(1));
    });
  });

  Future<http.Response> refusing(http.Request _) async =>
      http.Response('{"visited_at": ["future"]}', 400);

  test('a walk the server refuses is kept and not sent again', () async {
    final refused = walk();
    await against(refusing, () => save(refused));
    final api = Api();

    await against(api.handle, store.sync);

    expect(api.requests, isEmpty);
    expect((await store.refused()).single.clientUuid, refused.clientUuid);
  });

  test('a refused walk is saved once when allowed again', () async {
    final refused = walk();
    await against(refusing, () => save(refused));
    final api = Api();

    await against(api.handle, () async {
      await store.allowResend(refused.clientUuid);
      await store.sync();
      await store.sync();
    });

    expect(api.requests, hasLength(1));
    expect(
      jsonDecode(api.requests.single.body).keys,
      isNot(contains('refused')),
    );
    expect(await waiting(), isEmpty);
  });

  final outcomes =
      <String, (Future<http.Response> Function(http.Request), WalkStatus)>{
        'confirmed': (Api().handle, WalkStatus.saved),
        'sent without a connection': (offline, WalkStatus.waiting),
        'turned down': (refusing, WalkStatus.refused),
      };
  outcomes.forEach((situation, expected) {
    final (api, status) = expected;
    test('a walk $situation is reported as ${status.name}', () async {
      final sent = walk();

      final outcome = await against(api, () async {
        await store.add(sent);
        return store.outcome(sent.clientUuid);
      });

      expect(outcome, status);
    });
  });

  test('retrying a refused walk offline leaves it waiting', () async {
    final refused = walk();
    await against(refusing, () => save(refused));

    final outcome = await against(offline, () async {
      await store.allowResend(refused.clientUuid);
      return store.outcome(refused.clientUuid);
    });

    expect(outcome, WalkStatus.waiting);
    expect(await store.refused(), isEmpty);
  });

  test('a rating added to a refused walk keeps it and tries again', () async {
    final refused = walk();
    await against(refusing, () => save(refused));
    final api = Api();

    await against(api.handle, () => save(refused.rated(rating: 4, notes: '')));

    expect(api.records.values.single['rating'], 4);
    expect(await waiting(), isEmpty);
  });

  test('describes a refused walk by its start and distance', () async {
    await against(refusing, () => save(walk()));

    final refused = (await store.refused()).single;

    expect(refused.startedAt, startedAt.toUtc());
    expect(refused.distanceKm, 5.123);
  });

  test('refused walks are listed only for their account', () async {
    await against(refusing, () => save(walk()));
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('user', '{"id": 8}');

    expect(await store.refused(), isEmpty);
  });

  test('discarding removes only that refused walk', () async {
    final first = walk();
    final second = walk();
    await against(refusing, () async {
      await save(first);
      await save(second);
    });

    await store.discard(first.clientUuid);

    expect((await waiting()).single['client_uuid'], second.clientUuid);
  });

  test('discarding leaves a walk that is waiting to be sent', () async {
    final pending = walk();
    await against(offline, () => save(pending));

    await store.discard(pending.clientUuid);

    expect(await waiting(), hasLength(1));
  });

  test('totals leave refused walks out', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cached_walk_history', '{"user_id":7,"walks":[]}');
    await against(refusing, () => save(walk()));

    final totals = await store.totals();

    expect(totals!.distanceKm, 0);
  });

  test('a walk the server fails on does not hold back the next', () async {
    await against(offline, () async {
      await save(walk(trailId: 1));
      await save(walk(trailId: 2));
    });
    final api = Api();

    await against(
      (request) async => jsonDecode(request.body)['trail'] == 1
          ? http.Response('', 500)
          : api.handle(request),
      store.sync,
    );

    expect(api.records.values.single['trail'], 2);
    expect((await waiting()).single['trail'], 1);
  });

  test('sending stops when there is no connection', () async {
    await against(offline, () async {
      await save(walk());
      await save(walk());
    });
    var requests = 0;

    await against((request) async {
      requests++;
      return offline(request);
    }, store.sync);

    expect(requests, 1);
    expect(await waiting(), hasLength(2));
  });

  // The provider has not loaded any token, as right after signing in.
  test('renews an expired session and sends again', () async {
    final api = Api();

    await against((request) async {
      if (request.url.path.endsWith('/token/refresh/')) {
        return http.Response('{"access": "new"}', 200);
      }
      return request.headers['Authorization'] == 'Bearer old'
          ? http.Response('{}', 401)
          : api.handle(request);
    }, () => save(walk()));

    expect(api.requests.single.headers['Authorization'], 'Bearer new');
    expect(await waiting(), isEmpty);
  });

  test(
    'without a new token the walk waits and the user stays signed in',
    () async {
      await against((request) async {
        if (request.url.path.endsWith('/token/refresh/')) {
          return offline(request);
        }
        return http.Response('{}', 401);
      }, () => save(walk()));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('refresh_token'), 'refresh');
      expect(await waiting(), hasLength(1));
    },
  );

  test(
    'walks wait through a logout and only their account sends them',
    () async {
      await against(offline, () => save(walk()));
      await AuthProvider().logout();
      final prefs = await SharedPreferences.getInstance();
      final api = Api();

      await against(api.handle, store.sync);
      await prefs.setString('user', '{"id": 8}');
      await against(api.handle, store.sync);
      expect(api.requests, isEmpty);

      await prefs.setString('user', '{"id": 7}');
      await against(api.handle, store.sync);

      expect(describe(api.requests.single), 'POST /api/users/7/history/');
      expect(await waiting(), isEmpty);
    },
  );

  test('syncing twice at once sends each walk once', () async {
    await against(offline, () => save(walk()));
    final api = Api();

    await against(api.handle, () => Future.wait([store.sync(), store.sync()]));

    expect(api.requests, hasLength(1));
  });

  test('a walk added while another is being sent is not lost', () async {
    final api = Api();
    final release = Completer<void>();

    await against(
      (request) async {
        await release.future;
        return api.handle(request);
      },
      () async {
        await store.add(walk(trailId: 1));
        final first = store.sync();
        await pumpEventQueue();
        await store.add(walk(trailId: 2));
        final second = store.sync();
        release.complete();
        await Future.wait([first, second]);
      },
    );

    expect(api.records.values.map((r) => r['trail']), [1, 2]);
    expect(await waiting(), isEmpty);
  });

  test('a walk can be recorded as not completed', () async {
    final api = Api();

    await against(
      api.handle,
      () => save(
        Walk(
          trailId: 6,
          startedAt: startedAt,
          endedAt: endedAt,
          distanceKm: 1,
          visitedPoiIds: [],
          completed: false,
        ),
      ),
    );

    expect(api.records.values.single['completed'], isFalse);
  });

  test('a rating added to a waiting walk goes with it', () async {
    final first = walk();
    await against(offline, () => save(first));
    final api = Api();

    await against(
      api.handle,
      () => save(first.rated(rating: 4, notes: 'Great')),
    );

    final body = jsonDecode(api.requests.single.body) as Map<String, dynamic>;
    expect(body['client_uuid'], first.clientUuid);
    expect(body['rating'], 4);
    expect(body['notes'], 'Great');
    expect(await waiting(), isEmpty);
  });

  test('a rating added to a sent walk updates its record', () async {
    final api = Api();
    final first = walk();

    await against(api.handle, () async {
      await save(first);
      await save(first.rated(rating: 5, notes: ''));
    });

    expect(api.records.values.single['rating'], 5);
    expect(api.records.values.single.keys, isNot(contains('notes')));
    expect(api.requests.last.method, 'PATCH');
    expect(await waiting(), isEmpty);
  });

  test('a rating added while the walk is being sent is not lost', () async {
    final api = Api();
    final release = Completer<void>();
    final first = walk();

    await against(
      (request) async {
        await release.future;
        return api.handle(request);
      },
      () async {
        await store.add(first);
        final sending = store.sync();
        await pumpEventQueue();
        await store.add(first.rated(rating: 3, notes: ''));
        final again = store.sync();
        release.complete();
        await Future.wait([sending, again]);
      },
    );

    expect(api.records.values.single['rating'], 3);
    expect(await waiting(), isEmpty);
  });

  test('a walk without a user or a trail is not kept', () async {
    expect(await store.add(walk(trailId: null)), isFalse);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user');
    expect(await store.add(walk()), isFalse);

    expect(await waiting(), isEmpty);
  });

  test('a walk that cannot be written is reported as not stored', () async {
    // Not something JSON can hold.
    expect(await store.add(walk(trailId: Object())), isFalse);
  });

  test('a stored walk is reported as stored', () async {
    expect(await store.add(walk()), isTrue);
  });

  test('says whether a walk is still stored', () async {
    final stored = walk();
    final other = walk();
    await against(offline, () => save(stored));

    expect(await store.has(stored.clientUuid), isTrue);
    expect(await store.has(other.clientUuid), isFalse);

    await against(Api().handle, store.sync);

    expect(await store.has(stored.clientUuid), isFalse);
  });
}
