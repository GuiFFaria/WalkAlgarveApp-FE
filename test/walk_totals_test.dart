import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

Walk walk({double km = 2, int minutes = 30, bool completed = true}) => Walk(
  trailId: 6,
  startedAt: DateTime(2026, 7, 1, 9),
  endedAt: DateTime(2026, 7, 1, 9, minutes),
  distanceKm: km,
  visitedPoiIds: const [],
  completed: completed,
);

Map<String, dynamic> record({
  double? km = 5.5,
  int? minutes = 90,
  bool completed = true,
  String? uuid,
}) => {
  'distance_actual_km': km,
  'duration_actual_min': minutes,
  'completed': completed,
  'client_uuid': uuid,
};

Future<http.Response> Function(http.Request) history(
  List<Map<String, dynamic>> records,
) =>
    (_) async => http.Response(jsonEncode(records), 200);

Future<http.Response> offline(http.Request _) async =>
    throw http.ClientException('offline');

Future<T> against<T>(
  Future<http.Response> Function(http.Request) api,
  Future<T> Function() action,
) => http.runWithClient(action, () => MockClient(api));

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

  Future<(double, int)?> totals() async {
    final totals = await store.totals();
    return totals == null
        ? null
        : (totals.distanceKm, totals.duration.inMinutes);
  }

  Future<void> read(List<Map<String, dynamic>> records) =>
      against(history(records), store.refreshHistory);

  test('adds up the completed walks of the signed-in user', () async {
    final requests = <http.Request>[];

    await against((request) {
      requests.add(request);
      return history([
        record(),
        record(km: 1.5, minutes: 20),
        record(km: 9, minutes: 200, completed: false),
        record(km: null, minutes: null),
      ])(request);
    }, store.refreshHistory);

    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/users/7/history/');
    expect(requests.single.headers['Authorization'], 'Bearer old');
    expect(await totals(), (7.0, 110));
  });

  test('a user without completed walks has zero totals', () async {
    await read([]);

    expect(await totals(), (0.0, 0));
  });

  test('totals are unknown until the history has been read', () async {
    await against(offline, () async {
      await store.add(walk());
      await store.refreshHistory();
    });

    expect(await totals(), isNull);
  });

  test('counts a walk still waiting to be sent', () async {
    await read([record()]);
    await store.add(walk());
    await store.add(walk(completed: false));

    expect(await totals(), (7.5, 120));
  });

  test('counts a walk once when the API already has it', () async {
    final waiting = walk();
    await store.add(waiting);

    await read([record(km: 2, minutes: 30, uuid: waiting.clientUuid)]);

    expect(await totals(), (2.0, 30));
  });

  test('a walk sent since the last reading stays counted', () async {
    await read([record()]);

    await against(
      (request) async {
        final sent = jsonDecode(request.body);
        return http.Response(
          jsonEncode({'id': 1, 'client_uuid': sent['client_uuid']}),
          201,
        );
      },
      () async {
        await store.add(walk());
        await store.sync();
      },
    );

    expect(await totals(), (7.5, 120));
  });

  final failures = <String, Future<http.Response> Function(http.Request)>{
    'a lost connection': offline,
    'a server error': (_) async => http.Response('', 500),
    'a rejected session': (_) async => http.Response('{}', 401),
    'a Wi-Fi sign-in page': (_) async => http.Response('<html>', 200),
    'a reply that is not a list': (_) async => http.Response('{}', 200),
  };
  failures.forEach((situation, api) {
    test('$situation keeps the totals read before', () async {
      await read([record()]);

      await against(api, store.refreshHistory);

      expect(await totals(), (5.5, 90));
    });
  });

  test('renews an expired session to read the history', () async {
    await against((request) async {
      if (request.url.path.endsWith('/token/refresh/')) {
        return http.Response('{"access": "new"}', 200);
      }
      return request.headers['Authorization'] == 'Bearer old'
          ? http.Response('{}', 401)
          : history([record()])(request);
    }, store.refreshHistory);

    expect(await totals(), (5.5, 90));
  });

  test('another account does not see the totals', () async {
    await read([record()]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user', '{"id": 8}');

    expect(await totals(), isNull);
  });

  test('logging out removes the history that was read', () async {
    await read([record()]);

    await AuthProvider().logout();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isNot(contains('cached_walk_history')));
  });

  test('a history arriving after logout is not kept', () async {
    await against((request) async {
      await AuthProvider().logout();
      return history([record()])(request);
    }, store.refreshHistory);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isNot(contains('cached_walk_history')));
  });

  test('a reading does not overtake a walk being sent', () async {
    await read([]);
    final release = Completer<void>();
    final records = <Map<String, dynamic>>[];

    await against(
      (request) async {
        if (request.method == 'GET') {
          return history(records)(request);
        }
        await release.future;
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        records.add({...sent, 'id': 1});
        return http.Response(jsonEncode(records.single), 201);
      },
      () async {
        await store.add(walk());
        final sending = store.sync();
        await pumpEventQueue();
        final reading = store.refreshHistory();
        await pumpEventQueue();
        release.complete();
        await Future.wait([sending, reading]);
      },
    );

    expect(await totals(), (2.0, 30));
  });
}
