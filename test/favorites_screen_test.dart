import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/list_skeleton/list_skeleton_widget.dart';
import 'package:walk_algarve_app/views/components/trail_card/trail_card_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/data/stores/favorite_trails_store.dart';
import 'package:walk_algarve_app/data/stores/favorites_store.dart';
import 'package:walk_algarve_app/views/screens/favorites/favorites_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

void connect(bool online) {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [online ? 'wifi' : 'none'],
      );
}

/// A token good until 2100, so nothing renews it before a request.
final validToken =
    'h.${base64Url.encode(utf8.encode('{"exp": 4102444800}'))}.s';

Map<String, dynamic> trail(int id, String name) => {
  'id': id,
  'type': 'Feature',
  'properties': {'name': name, 'translations': [], 'is_favorite': true},
};

/// The server's favorites, flipped by the toggle as the real API does.
class FakeApi {
  FakeApi(this.favorites);

  List<Map<String, dynamic>> favorites;
  final requests = <String>[];
  final toggled = <int>[];
  int listStatus = 200;
  int toggleStatus = 200;
  String? listBody;
  Completer<void>? holdList;

  /// Answers a toggle instead of [toggleStatus].
  Future<int> Function(int id)? onToggle;

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    requests.add('${request.method} $path');
    if (request.method == 'POST') {
      final id = jsonDecode(request.body)['trail_id'] as int;
      final status = await onToggle?.call(id) ?? toggleStatus;
      if (status != 200) return http.Response('{}', status);
      toggled.add(id);
      final before = favorites.length;
      favorites = [...favorites.where((t) => t['id'] != id)];
      final favorite = favorites.length == before;
      return http.Response('{"is_favorite": $favorite}', 200);
    }
    // Read before the wait: the reply may be older than a later change.
    final body = listBody ?? jsonEncode(favorites);
    await holdList?.future;
    return http.Response(body, listStatus);
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

Widget app(Widget home, Locale locale) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => AuthProvider()),
    ChangeNotifierProvider(create: (_) => LocaleProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

Future<void> withApi(FakeApi api, Future<void> Function() action) =>
    http.runWithClient(action, () => MockClient(api.handle));

Future<void> open(
  WidgetTester tester, {
  bool visible = true,
  Locale locale = const Locale('en'),
}) async {
  await tester.pumpWidget(app(FavoritesScreen(visible: visible), locale));
  await settle(tester);
}

/// Leaves the tab and comes back to it.
Future<void> reopen(WidgetTester tester) async {
  await open(tester, visible: false);
  await open(tester);
}

/// Lets requests move on while some are still held, so the spinner of a first
/// reading can't be waited for.
Future<void> flush(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Comes back to the tab without waiting for the reading to end.
Future<void> startReload(WidgetTester tester) async {
  for (final visible in [false, true]) {
    await tester.pumpWidget(
      app(FavoritesScreen(visible: visible), const Locale('en')),
    );
  }
  await flush(tester);
}

Future<void> queueRemoval(int id) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    'pending_favorites',
    '[{"trail_id": $id, "favorite": false, "user_id": 7}]',
  );
}

Future<void> removeFirst(WidgetTester tester) async {
  await tester.tap(find.byTooltip(en.favorite_remove).first);
  await settle(tester);
}

List<int> shownIds(WidgetTester tester) => [
  for (final card in tester.widgetList<TrailCardWidget>(
    find.byType(TrailCardWidget, skipOffstage: false),
  ))
    card.trail['id'] as int,
];

Future<String?> saved() async => (await SharedPreferences.getInstance())
    .getString(FavoriteTrailsStore.cacheKey);

void main() {
  late FakeApi api;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': validToken,
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connect(true);
    api = FakeApi([trail(2, 'Ria Formosa'), trail(1, 'Rota Vicentina')]);
  });

  testWidgets('lists the favorites in the order the API sends them', (
    tester,
  ) async {
    await withApi(api, () => open(tester));

    expect(api.requests, contains('GET /api/user/favorites/'));
    expect(find.text('Ria Formosa'), findsOneWidget);
    expect(shownIds(tester).first, 2);
    expect(find.byIcon(Icons.favorite), findsWidgets);
  });

  testWidgets('a favorite with an active problem shows the warning', (
    tester,
  ) async {
    final muddy = trail(2, 'Ria Formosa');
    (muddy['properties'] as Map)['active_condition'] = {
      'id': 1,
      'tag': 'muddy',
    };
    api = FakeApi([muddy]);

    await withApi(api, () => open(tester));

    expect(find.text(en.condition_muddy), findsOneWidget);
  });

  testWidgets('reads nothing until shown, then again on each return', (
    tester,
  ) async {
    await withApi(api, () async {
      await open(tester, visible: false);
      expect(api.requests, isEmpty);

      await open(tester);
      expect(find.text('Ria Formosa'), findsOneWidget);

      api.favorites = [trail(3, 'Serra do Caldeirão')];
      await reopen(tester);
    });

    expect(find.text('Serra do Caldeirão'), findsOneWidget);
    expect(find.text('Ria Formosa'), findsNothing);
  });

  testWidgets('shows placeholders while the first reading is out', (tester) async {
    api.holdList = Completer<void>();
    await withApi(api, () async {
      await tester.pumpWidget(
        app(const FavoritesScreen(), const Locale('en')),
      );
      await tester.pump();

      expect(find.byType(ListSkeletonWidget), findsOneWidget);
      api.holdList!.complete();
      await settle(tester);
    });
  });

  for (final (locale, strings) in [('en', en), ('pt', pt)]) {
    testWidgets('says when there are no favorites ($locale)', (tester) async {
      api.favorites = [];
      await withApi(api, () => open(tester, locale: Locale(locale)));

      expect(find.text(strings.favorites_empty), findsOneWidget);
    });
  }

  for (final (name, status, body) in [
    ('a server error', 500, null),
    ('a reply that is not a list', 200, '<html>sign in</html>'),
  ]) {
    testWidgets('offers to retry after $name', (tester) async {
      api.listStatus = status;
      api.listBody = body;
      await withApi(api, () async {
        await open(tester);
        expect(find.text(en.favorites_error), findsOneWidget);

        api
          ..listStatus = 200
          ..listBody = null;
        await tester.tap(find.text(en.retry));
        await settle(tester);
      });

      expect(find.text('Ria Formosa'), findsOneWidget);
    });
  }

  testWidgets('an expired session says so, without a retry', (tester) async {
    api.listStatus = 401;
    await withApi(api, () => open(tester));

    expect(find.text(en.session_expired), findsOneWidget);
    expect(find.text(en.retry), findsNothing);
  });

  testWidgets('a 401 is retried once with a renewed token', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('refresh_token', 'refresh');
    final tokens = <String?>[];
    await http.runWithClient(
      () => open(tester),
      () => MockClient((request) async {
        if (request.url.path.endsWith('/token/refresh/')) {
          return http.Response('{"access": "renewed"}', 200);
        }
        tokens.add(request.headers['Authorization']);
        return request.headers['Authorization'] == 'Bearer renewed'
            ? http.Response(jsonEncode([trail(1, 'Rota Vicentina')]), 200)
            : http.Response('{}', 401);
      }),
    );

    expect(tokens, ['Bearer $validToken', 'Bearer renewed']);
    expect(find.text('Rota Vicentina'), findsOneWidget);
  });

  testWidgets('un-favoriting removes the card and tells the API', (
    tester,
  ) async {
    await withApi(api, () async {
      await open(tester);
      await removeFirst(tester);
    });

    expect(api.toggled, [2]);
    expect(find.text('Ria Formosa'), findsNothing);
    expect(find.text('Rota Vicentina'), findsOneWidget);
    expect(find.text(en.favorite_removed), findsOneWidget);
    expect(await saved(), isNot(contains('Ria Formosa')));
  });

  testWidgets('removing the last favorite shows the empty state', (
    tester,
  ) async {
    api.favorites = [trail(1, 'Rota Vicentina')];
    await withApi(api, () async {
      await open(tester);
      await removeFirst(tester);
    });

    expect(find.text(en.favorites_empty), findsOneWidget);
  });

  testWidgets('a rejected un-favorite puts the card back where it was', (
    tester,
  ) async {
    final answer = Completer<int>();
    api.onToggle = (_) => answer.future;
    await withApi(api, () async {
      await open(tester);
      await removeFirst(tester);
      expect(shownIds(tester), [1]);

      answer.complete(400);
      await settle(tester);
    });

    expect(api.requests, contains('POST /api/trails/'));
    expect(shownIds(tester).first, 2);
    expect(find.byIcon(Icons.favorite), findsWidgets);
    expect(await saved(), contains('Ria Formosa'));
  });

  testWidgets('a rejection during a reload still puts the card back', (
    tester,
  ) async {
    final older = Completer<int>();
    final tapped = Completer<int>();
    api.onToggle = (id) => id == 5 ? older.future : tapped.future;
    await withApi(api, () async {
      await open(tester);
      await queueRemoval(5);
      await startReload(tester);

      await tester.tap(find.byTooltip(en.favorite_remove).first);
      await flush(tester);
      final reply = api.holdList = Completer<void>();
      older.complete(503);
      await flush(tester);
      api.holdList = null;
      tapped.complete(404);
      await flush(tester);
      reply.complete();
      await settle(tester);
    });

    expect(shownIds(tester).first, 2);
    expect(await saved(), contains('Ria Formosa'));
  });

  testWidgets('a reply older than the removal does not bring the card back', (
    tester,
  ) async {
    await withApi(api, () async {
      await open(tester);
      final reply = api.holdList = Completer<void>();
      await startReload(tester);

      await tester.tap(find.byTooltip(en.favorite_remove).first);
      await flush(tester);
      reply.complete();
      await settle(tester);
    });

    expect(find.text('Ria Formosa'), findsNothing);
    expect(await saved(), isNot(contains('Ria Formosa')));
  });

  testWidgets('a change confirmed while the list is out stays applied', (
    tester,
  ) async {
    await queueRemoval(2);
    api.toggleStatus = 503;
    final reply = api.holdList = Completer<void>();
    await withApi(api, () async {
      await tester.pumpWidget(
        app(const FavoritesScreen(), const Locale('en')),
      );
      await flush(tester);

      api.toggleStatus = 200;
      unawaited(FavoritesStore(refreshToken: () async => false).sync());
      await flush(tester);
      reply.complete();
      await settle(tester);
    });

    expect(api.toggled, [2]);
    expect(shownIds(tester), [1]);
  });

  testWidgets('only the latest of two readings counts', (tester) async {
    await withApi(api, () async {
      await open(tester);
      final first = api.holdList = Completer<void>();
      await startReload(tester);

      api
        ..holdList = null
        ..favorites = [trail(3, 'Serra do Caldeirão')];
      await startReload(tester);
      first.complete();
      await settle(tester);
    });

    expect(shownIds(tester), [3]);
  });

  testWidgets('a removal made on another screen stays removed offline', (
    tester,
  ) async {
    await withApi(api, () async {
      await open(tester);
      await FavoritesStore(
        refreshToken: () async => false,
      ).setFavorite(2, false);

      connect(false);
      await reopen(tester);
    });

    expect(shownIds(tester), [1]);
  });

  testWidgets('an empty saved list still says it is not current', (
    tester,
  ) async {
    api.favorites = [];
    await withApi(api, () async {
      await open(tester);
      api.listStatus = 500;
      await reopen(tester);
    });

    expect(find.text(en.favorites_empty), findsOneWidget);
    expect(find.text(en.favorites_refresh_failed), findsOneWidget);
  });

  testWidgets('an unreadable saved list counts as none', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(FavoriteTrailsStore.cacheKey, 'not json');
    connect(false);
    await withApi(api, () => open(tester));

    expect(find.text(en.favorites_offline_empty), findsOneWidget);
  });

  testWidgets('offline shows the last loaded list', (tester) async {
    await withApi(api, () async {
      await open(tester);
      connect(false);
      await reopen(tester);
    });

    expect(find.text('Ria Formosa'), findsOneWidget);
    expect(find.text(en.offline_saved_data), findsOneWidget);
  });

  testWidgets('a failed reload shows the saved list with a notice', (
    tester,
  ) async {
    await withApi(api, () async {
      await open(tester);
      api.listStatus = 500;
      await reopen(tester);
    });

    expect(find.text('Ria Formosa'), findsOneWidget);
    expect(find.text(en.favorites_refresh_failed), findsOneWidget);
  });

  testWidgets('offline with nothing saved says so', (tester) async {
    connect(false);
    await withApi(api, () => open(tester));

    expect(find.text(en.favorites_offline_empty), findsOneWidget);
    expect(find.text(en.retry), findsOneWidget);
  });

  testWidgets('another account\'s saved list is not shown', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      FavoriteTrailsStore.cacheKey,
      jsonEncode({
        'user_id': 8,
        'trails': [trail(9, 'Not mine')],
      }),
    );
    connect(false);
    await withApi(api, () => open(tester));

    expect(find.text('Not mine'), findsNothing);
    expect(find.text(en.favorites_offline_empty), findsOneWidget);
  });

  testWidgets('an offline un-favorite does not reappear', (tester) async {
    await withApi(api, () async {
      await open(tester);
      connect(false);
      await removeFirst(tester);
      expect(find.text(en.favorite_removed_offline), findsOneWidget);

      await reopen(tester);
      expect(find.text('Ria Formosa'), findsNothing);

      // Back online, the change is sent before the list is read.
      api.requests.clear();
      connect(true);
      await reopen(tester);
    });

    expect(api.requests.indexOf('POST /api/trails/'), isNonNegative);
    expect(
      api.requests.indexOf('POST /api/trails/'),
      lessThan(api.requests.indexOf('GET /api/user/favorites/')),
    );
    expect(find.text('Ria Formosa'), findsNothing);
  });

  testWidgets('a change still waiting is applied over the reply', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'pending_favorites',
      '[{"trail_id": 2, "favorite": false, "user_id": 7}]',
    );
    api.toggleStatus = 503;
    await withApi(api, () => open(tester));

    expect(find.text('Ria Formosa'), findsNothing);
    expect(find.text('Rota Vicentina'), findsOneWidget);
  });

  testWidgets('signing out clears the saved list', (tester) async {
    await withApi(api, () => open(tester));
    expect(await saved(), isNotNull);

    await AuthProvider().logout();

    expect(await saved(), isNull);
  });
}
