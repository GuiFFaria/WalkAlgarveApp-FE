import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/list_skeleton/list_skeleton_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/star_rating/star_rating_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/data/stores/trail_history_store.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

const channel = MethodChannel('dev.fluttercommunity.plus/connectivity');

void connect(bool online) {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        channel,
        (_) async => [online ? 'wifi' : 'none'],
      );
}

Map<String, dynamic> walk(
  int id,
  int trail,
  String visitedAt, {
  bool completed = true,
  Object? km = 3.5,
  Object? minutes = 70,
}) => {
  'id': id,
  'user': 7,
  'trail': trail,
  'visited_at': visitedAt,
  'ended_at': minutes == null ? null : visitedAt,
  'duration_actual_min': minutes,
  'distance_actual_km': km,
  'pois_visited': 0,
  'completed': completed,
  'rating': null,
  'notes': '',
  'client_uuid': 'uuid-$id',
};

Map<String, dynamic> trail(int id, String name, {String? namePt}) => {
  'id': id,
  'properties': {
    'name': name,
    'translations': [
      if (namePt != null) {'language': 'pt', 'name': namePt},
    ],
  },
};

typedef Handler = Future<http.Response> Function(http.Request request);

/// Answers the history with [walks] and the trail list with [trails].
Handler api({
  required List<Map<String, dynamic>> walks,
  List<Map<String, dynamic>>? trails,
}) => (request) async {
  if (request.url.path.endsWith('/history/')) {
    return http.Response(jsonEncode(walks), 200);
  }
  return http.Response(
    jsonEncode({
      'features': trails ?? [trail(1, 'Rota Vicentina')],
    }),
    200,
  );
};

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

Future<void> show(
  WidgetTester tester,
  Handler handler, {
  Widget screen = const TrailHistoryScreen(),
  Locale locale = const Locale('en'),
  Future<void> Function()? act,
  bool settleAfter = true,
}) => http.runWithClient(() async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: MaterialApp(
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );
  if (!settleAfter) {
    await tester.pump();
    return;
  }
  await settle(tester);
  await act?.call();
}, () => MockClient(handler));

Map<String, dynamic> savedHistory(int userId, {String name = 'Saved trail'}) =>
    {
      'user_id': userId,
      'walks': [walk(5, 1, '2025-03-04T10:00:00Z')],
      'trails': {
        '1': {
          'properties': {'name': name, 'translations': []},
        },
      },
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': 'token',
      'refresh_token': 'refresh',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connect(true);
  });

  testWidgets(
    'shows each walk with trail, date, distance, duration and badge',
    (tester) async {
      await show(
        tester,
        api(
          walks: [
            walk(1, 1, '2025-03-04T10:00:00Z'),
            walk(2, 2, '2025-03-05T10:00:00Z', completed: false, km: '1.25'),
          ],
          trails: [trail(1, 'Rota Vicentina'), trail(2, 'Ria Formosa')],
        ),
      );

      expect(find.text('Rota Vicentina'), findsOneWidget);
      expect(find.text('Ria Formosa'), findsOneWidget);
      expect(find.text(en.completed), findsOneWidget);
      expect(find.text(en.trail_history_incomplete), findsOneWidget);
      expect(find.textContaining('3.5 km · 1 h 10 min'), findsOneWidget);
      expect(find.textContaining('1.3 km'), findsOneWidget);
    },
  );

  testWidgets('shows the user\'s own rating and comment', (tester) async {
    final rated = walk(1, 1, '2025-03-04T10:00:00Z')
      ..['rating'] = 4
      ..['notes'] = 'Falésias incríveis';

    await show(
      tester,
      (request) async => request.url.path.endsWith('/history/')
          // UTF-8 without a charset, as the API replies.
          ? http.Response.bytes(
              utf8.encode(jsonEncode([rated])),
              200,
              headers: {'content-type': 'application/json'},
            )
          : http.Response('[]', 200),
    );

    expect(find.byType(StarRatingWidget), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNWidgets(4));
    expect(find.text('Falésias incríveis'), findsOneWidget);
  });

  testWidgets('a walk without a rating shows no stars', (tester) async {
    await show(tester, api(walks: [walk(1, 1, '2025-03-04T10:00:00Z')]));

    expect(find.byType(StarRatingWidget), findsNothing);
  });

  testWidgets('shows the start date in local time', (tester) async {
    await show(tester, api(walks: [walk(1, 1, '2025-03-04T23:30:00Z')]));

    final expected = DateFormat.yMMMd(
      'en',
    ).format(DateTime.utc(2025, 3, 4, 23, 30).toLocal());
    expect(find.textContaining(expected), findsOneWidget);
  });

  testWidgets('a walk without end, duration or distance still shows', (
    tester,
  ) async {
    await show(
      tester,
      api(
        walks: [
          walk(
            1,
            1,
            '2025-03-04T10:00:00Z',
            completed: false,
            km: null,
            minutes: null,
          ),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Rota Vicentina'), findsOneWidget);
    expect(find.text(en.trail_history_incomplete), findsOneWidget);
    expect(find.textContaining(' km'), findsNothing);
    expect(find.textContaining(' min'), findsNothing);
  });

  testWidgets('lists the newest walk first', (tester) async {
    await show(
      tester,
      api(
        walks: [
          walk(1, 1, '2025-01-01T10:00:00Z'),
          walk(3, 3, '2025-03-01T10:00:00Z'),
          walk(2, 2, '2025-02-01T10:00:00Z'),
        ],
        trails: [trail(1, 'Oldest'), trail(2, 'Middle'), trail(3, 'Newest')],
      ),
    );

    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Newest'), lessThan(top('Middle')));
    expect(top('Middle'), lessThan(top('Oldest')));
  });

  testWidgets('names a trail missing from the trail list as untitled', (
    tester,
  ) async {
    await show(tester, api(walks: [walk(1, 99, '2025-03-04T10:00:00Z')]));

    expect(find.text(en.untitled_trail), findsOneWidget);
  });

  testWidgets('names trails in the language of the app', (tester) async {
    final handler = api(
      walks: [walk(1, 1, '2025-03-04T10:00:00Z', completed: false)],
      trails: [trail(1, 'Seven Hanging Valleys', namePt: 'Sete Vales')],
    );
    await show(tester, handler, locale: const Locale('pt'));

    expect(find.text('Sete Vales'), findsOneWidget);
    expect(find.text(pt.trail_history_incomplete), findsOneWidget);
    expect(find.text(pt.history), findsOneWidget);
  });

  testWidgets('shows the empty message when there are no walks', (
    tester,
  ) async {
    await show(tester, api(walks: []));

    expect(find.byType(EmptyStateWidget), findsOneWidget);
    expect(find.text(en.trail_history_empty), findsOneWidget);
  });

  testWidgets('shows the empty message in Portuguese', (tester) async {
    await show(tester, api(walks: []), locale: const Locale('pt'));

    expect(find.text(pt.trail_history_empty), findsOneWidget);
  });

  testWidgets('shows placeholders until the history arrives', (tester) async {
    final reply = Completer<http.Response>();
    await show(tester, (_) => reply.future, settleAfter: false);

    expect(find.byType(ListSkeletonWidget), findsOneWidget);
    reply.complete(http.Response('[]', 200));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  });

  testWidgets('shows an error when the API fails, and retries', (tester) async {
    var failing = true;
    await show(tester, (request) async {
      if (failing) return http.Response('boom', 500);
      return api(walks: [walk(1, 1, '2025-03-04T10:00:00Z')])(request);
    });

    expect(find.text(en.trail_history_error), findsOneWidget);
    expect(find.text('Rota Vicentina'), findsNothing);

    failing = false;
    await http.runWithClient(() async {
      await tester.tap(find.text(en.retry));
      await settle(tester);
    }, () => MockClient(api(walks: [walk(1, 1, '2025-03-04T10:00:00Z')])));

    expect(find.text('Rota Vicentina'), findsOneWidget);
  });

  testWidgets('shows an error when the reply is not JSON', (tester) async {
    await show(
      tester,
      (_) async => http.Response('<html>Wi-Fi sign in</html>', 200),
    );

    expect(find.text(en.trail_history_error), findsOneWidget);
  });

  testWidgets('offline, shows the saved history with a notice', (tester) async {
    connect(false);
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      TrailHistoryStore.cacheKey: jsonEncode(savedHistory(7)),
    });
    await show(tester, (_) async => throw http.ClientException('offline'));

    expect(find.text('Saved trail'), findsOneWidget);
    expect(find.text(en.offline_saved_data), findsOneWidget);
  });

  testWidgets('offline with nothing saved says so', (tester) async {
    connect(false);
    await show(tester, (_) async => throw http.ClientException('offline'));

    expect(find.text(en.trail_history_offline_empty), findsOneWidget);
    expect(find.text(en.trail_history_error), findsNothing);
  });

  testWidgets('a failed connection falls back to the saved history', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      TrailHistoryStore.cacheKey: jsonEncode(savedHistory(7)),
    });
    await show(tester, (_) async => throw http.ClientException('no route'));

    expect(find.text('Saved trail'), findsOneWidget);
    expect(find.text(en.offline_saved_data), findsOneWidget);
  });

  testWidgets('a history saved for another user is not shown', (tester) async {
    connect(false);
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      TrailHistoryStore.cacheKey: jsonEncode(savedHistory(8)),
    });
    await show(tester, (_) async => throw http.ClientException('offline'));

    expect(find.text('Saved trail'), findsNothing);
    expect(find.text(en.trail_history_offline_empty), findsOneWidget);
  });

  testWidgets('a 401 renews the token and asks again', (tester) async {
    var historyCalls = 0;
    final seen = <String?>[];
    await show(tester, (request) async {
      if (request.url.path.endsWith('/auth/token/refresh/')) {
        return http.Response('{"access": "renewed"}', 200);
      }
      if (request.url.path.endsWith('/history/')) {
        seen.add(request.headers['Authorization']);
        historyCalls++;
        return historyCalls == 1
            ? http.Response('{}', 401)
            : http.Response(
                jsonEncode([walk(1, 1, '2025-03-04T10:00:00Z')]),
                200,
              );
      }
      return http.Response(jsonEncode([trail(1, 'Rota Vicentina')]), 200);
    });

    expect(seen, ['Bearer token', 'Bearer renewed']);
    expect(find.text('Rota Vicentina'), findsOneWidget);
  });

  testWidgets('a 401 that cannot be renewed says the session expired', (
    tester,
  ) async {
    await show(tester, (request) async {
      if (request.url.path.endsWith('/auth/token/refresh/')) {
        return http.Response('{}', 401);
      }
      return http.Response('{}', 401);
    });

    expect(find.text(en.session_expired), findsOneWidget);
    expect(find.text(en.retry), findsNothing);
  });

  testWidgets('a 403 says the session expired', (tester) async {
    await show(tester, (_) async => http.Response('{}', 403));

    expect(find.text(en.session_expired), findsOneWidget);
    expect(find.text(en.retry), findsNothing);
  });

  testWidgets('saves the history under the signed-in user', (tester) async {
    await show(
      tester,
      api(walks: [walk(1, 1, '2025-03-04T10:00:00Z', completed: false)]),
    );

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(TrailHistoryStore.cacheKey)!);
    expect(saved['user_id'], 7);
    expect(saved['walks'], hasLength(1));
    expect(saved['walks'][0]['completed'], isFalse);
    expect(saved['trails']['1']['properties']['name'], 'Rota Vicentina');
  });

  testWidgets('logging out removes the saved history', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      TrailHistoryStore.cacheKey: jsonEncode(savedHistory(7)),
      'cached_walk_history': '[]',
    });
    final auth = AuthProvider();
    await http.runWithClient(
      () => auth.logout(),
      () => MockClient(api(walks: [])),
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(TrailHistoryStore.cacheKey), isFalse);
  });

  testWidgets('the history is read again when its tab is shown', (
    tester,
  ) async {
    final visible = ValueNotifier(false);
    var minutes = 10;
    Future<http.Response> handler(http.Request request) async {
      if (request.url.path.endsWith('/history/')) {
        return http.Response(
          jsonEncode([walk(1, 1, '2025-03-04T10:00:00Z', minutes: minutes)]),
          200,
        );
      }
      return http.Response(jsonEncode([trail(1, 'Rota Vicentina')]), 200);
    }

    await show(
      tester,
      handler,
      screen: ValueListenableBuilder(
        valueListenable: visible,
        builder: (_, shown, __) => TrailHistoryScreen(visible: shown),
      ),
      act: () async {
        minutes = 45;
        visible.value = true;
        await settle(tester);
      },
    );

    expect(find.textContaining('45 min'), findsOneWidget);
  });

  testWidgets('the Profile option opens the history', (tester) async {
    await show(
      tester,
      api(walks: [walk(1, 1, '2025-03-04T10:00:00Z')]),
      screen: const ProfileScreen(),
      act: () async {
        await tester.ensureVisible(find.text(en.trail_history_option));
        await tester.pumpAndSettle();
        await tester.tap(find.text(en.trail_history_option));
        await settle(tester);
      },
    );

    expect(find.byType(TrailHistoryScreen), findsOneWidget);
    expect(find.text('Rota Vicentina'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  group('loading', () {
    testWidgets('nothing is read until the tab is first shown', (tester) async {
      final visible = ValueNotifier(false);
      final paths = <String>[];
      Future<http.Response> handler(http.Request request) {
        paths.add(request.url.path);
        return api(walks: [walk(1, 1, '2025-03-04T10:00:00Z')])(request);
      }

      await show(
        tester,
        handler,
        screen: ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, shown, __) => TrailHistoryScreen(visible: shown),
        ),
        act: () async {
          expect(paths, isEmpty);
          visible.value = true;
          await settle(tester);
        },
      );

      expect(paths.where((p) => p.endsWith('/history/')), hasLength(1));
      expect(find.text('Rota Vicentina'), findsOneWidget);
    });

    testWidgets('a tab that failed is read again on return', (tester) async {
      final visible = ValueNotifier(true);
      var failing = true;
      Future<http.Response> handler(http.Request request) async {
        if (failing) return http.Response('boom', 500);
        return api(walks: [walk(1, 1, '2025-03-04T10:00:00Z')])(request);
      }

      await show(
        tester,
        handler,
        screen: ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, shown, __) => TrailHistoryScreen(visible: shown),
        ),
        act: () async {
          expect(find.text(en.trail_history_error), findsOneWidget);
          failing = false;
          visible.value = false;
          await settle(tester);
          visible.value = true;
          await settle(tester);
        },
      );

      expect(find.text('Rota Vicentina'), findsOneWidget);
      expect(find.text(en.trail_history_error), findsNothing);
    });

    testWidgets('saved names are reused without fetching the trail list', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        TrailHistoryStore.cacheKey: jsonEncode(savedHistory(7)),
      });
      final paths = <String>[];
      await show(tester, (request) async {
        paths.add(request.url.path);
        return http.Response(
          jsonEncode([walk(5, 1, '2025-03-04T10:00:00Z')]),
          200,
        );
      });

      expect(paths.where((p) => p.endsWith('/trails/')), isEmpty);
      expect(find.text('Saved trail'), findsOneWidget);
    });

    testWidgets('a walk on an unknown trail fetches the trail list', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        TrailHistoryStore.cacheKey: jsonEncode(savedHistory(7)),
      });
      final paths = <String>[];
      await show(tester, (request) async {
        paths.add(request.url.path);
        if (request.url.path.endsWith('/history/')) {
          return http.Response(
            jsonEncode([walk(6, 2, '2025-03-05T10:00:00Z')]),
            200,
          );
        }
        return http.Response(jsonEncode([trail(2, 'Fresh trail')]), 200);
      });

      expect(paths.where((p) => p.endsWith('/trails/')), hasLength(1));
      expect(find.text('Fresh trail'), findsOneWidget);
    });

    testWidgets('a failing trail list keeps the saved names and the history', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        TrailHistoryStore.cacheKey: jsonEncode(savedHistory(7)),
      });
      await show(tester, (request) async {
        if (request.url.path.endsWith('/history/')) {
          return http.Response(
            jsonEncode([
              walk(5, 1, '2025-03-04T10:00:00Z'),
              walk(6, 2, '2025-03-05T10:00:00Z'),
            ]),
            200,
          );
        }
        return http.Response('boom', 500);
      });

      expect(find.text('Saved trail'), findsOneWidget);
      expect(find.text(en.untitled_trail), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString(TrailHistoryStore.cacheKey)!);
      expect(saved['trails'].keys, ['1']);
    });
  });

  group('a failed reload', () {
    testWidgets('keeps the list on screen and says it is not fresh', (
      tester,
    ) async {
      final visible = ValueNotifier(true);
      var failing = false;
      Future<http.Response> handler(http.Request request) async {
        if (failing) return http.Response('boom', 500);
        return api(walks: [walk(1, 1, '2025-03-04T10:00:00Z')])(request);
      }

      await show(
        tester,
        handler,
        screen: ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, shown, __) => TrailHistoryScreen(visible: shown),
        ),
        act: () async {
          failing = true;
          visible.value = false;
          await settle(tester);
          visible.value = true;
          await settle(tester);
        },
      );

      expect(find.text('Rota Vicentina'), findsOneWidget);
      expect(find.text(en.trail_history_refresh_failed), findsOneWidget);
      expect(find.text(en.trail_history_error), findsNothing);
    });

    testWidgets('shows the saved history when the first reading fails', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        TrailHistoryStore.cacheKey: jsonEncode(savedHistory(7)),
      });
      await show(tester, (_) async => http.Response('<html></html>', 200));

      expect(find.text('Saved trail'), findsOneWidget);
      expect(find.text(en.trail_history_refresh_failed), findsOneWidget);
    });
  });

  group('records', () {
    testWidgets('without a usable visited_at are skipped and logged', (
      tester,
    ) async {
      final logs = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add('$message');
      addTearDown(() => debugPrint = original);

      final broken = walk(2, 1, '2025-03-04T10:00:00Z')..['visited_at'] = null;
      await show(
        tester,
        api(walks: [walk(1, 1, '2025-03-04T10:00:00Z'), broken]),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Rota Vicentina'), findsOneWidget);
      expect(logs.any((l) => l.contains('Skipped walk 2')), isTrue);
    });

    testWidgets('with a null trail show as untitled', (tester) async {
      final orphan = walk(1, 1, '2025-03-04T10:00:00Z')..['trail'] = null;
      await show(tester, api(walks: [orphan]));

      expect(tester.takeException(), isNull);
      expect(find.text(en.untitled_trail), findsOneWidget);
    });

    testWidgets('with string-typed numbers show them', (tester) async {
      await show(
        tester,
        api(
          walks: [walk(1, 1, '2025-03-04T10:00:00Z', km: '2.5', minutes: '45')],
        ),
      );

      expect(find.textContaining('2.5 km · 45 min'), findsOneWidget);
    });

    test('on the same instant sort by numeric id, newest first', () {
      TrailWalk at(Object id) => TrailWalk(
        id: id,
        trailId: 1,
        visitedAt: DateTime.utc(2025, 3, 4),
        completed: true,
      );
      final history = TrailHistory(
        walks: [at(9), at(10), at(2)],
        trails: const {},
      );

      expect(history.walks.map((w) => w.id), [10, 9, 2]);
    });
  });

  testWidgets('a user who changed while loading gets no saved history', (
    tester,
  ) async {
    await show(tester, (request) async {
      if (request.url.path.endsWith('/history/')) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user', '{"id": 8}');
        return http.Response(
          jsonEncode([walk(1, 1, '2025-03-04T10:00:00Z')]),
          200,
        );
      }
      return http.Response(jsonEncode([trail(1, 'Rota Vicentina')]), 200);
    });

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(TrailHistoryStore.cacheKey), isFalse);
  });
}
