import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/profile_changes.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'stat_finders.dart';

/// What the fake API holds; any of it can be made to fail.
class Api {
  List<bool> trails = [];
  List<int> zones = [];
  List<int> completed = [];
  bool trailsDown = false;
  bool zonesDown = false;

  /// Zones and walks that differ by account; the rest use the lists above.
  final zonesByToken = <String, List<int>>{};
  final completedByUser = <String, List<int>>{};
  final trailsByToken = <String, List<bool>>{};

  /// Zone requests made with a token wait here until the gate opens.
  final zonesGates = <String, Completer<void>>{};
  final requests = <String>[];

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    requests.add(path);
    final token =
        request.headers['Authorization']?.replaceFirst('Bearer ', '') ?? '';
    if (path.endsWith('/trails/')) {
      if (trailsDown) return http.Response('{}', 500);
      return http.Response(
        jsonEncode([
          for (final (i, favorite) in (trailsByToken[token] ?? trails).indexed)
            {
              'id': i + 1,
              'properties': {'is_favorite': favorite},
            },
        ]),
        200,
      );
    }
    if (path.endsWith('/user/zones/')) {
      await zonesGates[token]?.future;
      if (zonesDown) return http.Response('{}', 500);
      return http.Response(
        jsonEncode({'zones_owned': zonesByToken[token] ?? zones}),
        200,
      );
    }
    final user = path.split('/').reversed.skip(2).first;
    return http.Response(
      jsonEncode([
        for (final id in completedByUser[user] ?? completed)
          {
            'client_uuid': 'walk-$id',
            'distance_actual_km': 1.0,
            'duration_actual_min': 10,
            'completed': true,
          },
      ]),
      200,
    );
  }
}

/// A token that has not expired, so no renewal is needed. Each [hours] makes
/// another token.
String jwt(int hours) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(Duration(hours: hours)).millisecondsSinceEpoch ~/ 1000})))}.signature';

final freshToken = jwt(1);

void signIn({int userId = 7, Map<String, Object> extra = const {}}) {
  SharedPreferences.setMockInitialValues({
    'auth_token': freshToken,
    'user': '{"id": $userId, "username": "hiker", "email": "h@example.com"}',
    ...extra,
  });
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

Future<void> open(
  WidgetTester tester,
  Api api, {
  ValueNotifier<bool>? visible,
  AuthProvider? auth,
  Future<void> Function()? act,
}) => http.runWithClient(() async {
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: auth ?? AuthProvider(),
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ValueListenableBuilder(
          valueListenable: visible ?? ValueNotifier(true),
          builder: (_, shown, __) => ProfileScreen(visible: shown),
        ),
      ),
    ),
  );
  await settle(tester);
  await act?.call();
  await settle(tester);
}, () => MockClient(api.handle));

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() {
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
  });

  testWidgets('shows the counts of the account', (tester) async {
    signIn();
    final api = Api()
      ..trails = [true, false, true]
      ..zones = [1, 2, 3, 4]
      ..completed = [1, 2];

    await open(tester, api);

    expect(shownFor(tester, en.favorites), '2');
    expect(shownFor(tester, en.completed), '2');
    expect(shownFor(tester, en.zones), '4');
  });

  testWidgets('shows zeros for a new user', (tester) async {
    signIn();

    await open(tester, Api());

    expect(shownFor(tester, en.favorites), '0');
    expect(shownFor(tester, en.completed), '0');
    expect(shownFor(tester, en.zones), '0');
  });

  testWidgets('shows dashes, not zeros, when the counts cannot be read', (
    tester,
  ) async {
    signIn();
    final api = Api()
      ..trailsDown = true
      ..zonesDown = true;

    await open(tester, api);

    expect(shownFor(tester, en.favorites), '–');
    expect(shownFor(tester, en.zones), '–');
  });

  testWidgets('shows dashes until the counts are read', (tester) async {
    signIn();
    final api = Api()..trails = [true];

    await http.runWithClient(() async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ProfileScreen(),
          ),
        ),
      );
      expect(shownFor(tester, en.favorites), '–');
      expect(shownFor(tester, en.completed), '–');
      expect(shownFor(tester, en.zones), '–');
      await settle(tester);
    }, () => MockClient(api.handle));

    expect(shownFor(tester, en.favorites), '1');
  });

  testWidgets('counts the favorites changed since the last reading', (
    tester,
  ) async {
    signIn();
    final api = Api()..trails = [false, false];

    await open(
      tester,
      api,
      act: () async {
        expect(shownFor(tester, en.favorites), '0');
        api.trails = [true, false];
        profileChanges.value++;
      },
    );

    expect(shownFor(tester, en.favorites), '1');
  });

  testWidgets('counts the zones bought since the last reading', (tester) async {
    signIn();
    final api = Api()..zones = [1];

    await open(
      tester,
      api,
      act: () async {
        api.zones = [1, 2];
        profileChanges.value++;
      },
    );

    expect(shownFor(tester, en.zones), '2');
  });

  testWidgets('reads the counts again when the tab is opened', (tester) async {
    signIn();
    final visible = ValueNotifier(false);
    final api = Api()..zones = [1];

    await open(
      tester,
      api,
      visible: visible,
      act: () async {
        api.zones = [1, 2, 3];
        visible.value = true;
      },
    );

    expect(shownFor(tester, en.zones), '3');
  });

  testWidgets('shows the last counts when the API cannot be reached', (
    tester,
  ) async {
    signIn(
      extra: {
        'cached_user_zones': jsonEncode({
          'user_id': 7,
          'zones': [1, 2],
        }),
        'cached_favorite_trails': jsonEncode({
          'user_id': 7,
          'ids': [1],
        }),
      },
    );
    final api = Api()
      ..trailsDown = true
      ..zonesDown = true;

    await open(tester, api);

    expect(shownFor(tester, en.favorites), '1');
    expect(shownFor(tester, en.zones), '2');
  });

  testWidgets('does not show another account\'s favorites', (tester) async {
    signIn(
      userId: 8,
      extra: {
        'cached_favorite_trails': jsonEncode({
          'user_id': 7,
          'ids': [1, 2, 3],
        }),
      },
    );
    final api = Api()..trailsDown = true;

    await open(tester, api);

    expect(shownFor(tester, en.favorites), '–');
  });

  Future<void> switchTo(AuthProvider auth, int userId, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'user',
      '{"id": $userId, "username": "u$userId", "email": "u$userId@example.com"}',
    );
    await auth.setToken(token);
  }

  testWidgets('a second account never sees the first one\'s zones', (
    tester,
  ) async {
    signIn();
    final api = Api()..zones = [1, 2, 3];

    await open(
      tester,
      api,
      act: () async {
        expect(shownFor(tester, en.zones), '3');
        final prefs = await SharedPreferences.getInstance();
        // Another account without a logout in between.
        await prefs.setString('user', '{"id": 8}');
        api.zonesDown = true;
        profileChanges.value++;
      },
    );

    expect(shownFor(tester, en.zones), '–');
  });

  testWidgets('a reply for an account that signed out is dropped', (
    tester,
  ) async {
    final tokenA = jwt(1);
    final tokenB = jwt(2);
    signIn(extra: {'auth_token': tokenA});
    final auth = AuthProvider();
    final api = Api()
      ..zonesByToken[tokenA] = [1, 2, 3]
      ..zonesByToken[tokenB] = [9]
      ..zonesGates[tokenA] = Completer<void>();

    await open(
      tester,
      api,
      auth: auth,
      act: () async {
        // A's zones are still on their way when A signs out and B signs in.
        await auth.logout();
        await switchTo(auth, 8, tokenB);
        await settle(tester);
        expect(shownFor(tester, en.zones), '1');

        api.zonesGates[tokenA]!.complete();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      },
    );

    expect(shownFor(tester, en.zones), '1');
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('cached_user_zones')!), {
      'user_id': 8,
      'zones': [9],
    });
  });

  testWidgets('a screen kept alive shows no counts of the previous account', (
    tester,
  ) async {
    final tokenA = jwt(1);
    final tokenB = jwt(2);
    signIn(extra: {'auth_token': tokenA});
    final auth = AuthProvider();
    final api = Api()
      ..trailsByToken[tokenA] = [true, true]
      ..zonesByToken[tokenA] = [1, 2, 3]
      ..completedByUser['7'] = [1, 2]
      ..trailsByToken[tokenB] = [true]
      ..zonesByToken[tokenB] = [9, 10]
      ..completedByUser['8'] = [1];

    await open(
      tester,
      api,
      auth: auth,
      act: () async {
        expect(shownFor(tester, en.favorites), '2');
        expect(shownFor(tester, en.completed), '2');
        expect(shownFor(tester, en.zones), '3');

        // B's replies are held back until the first reading is checked.
        api.zonesGates[tokenB] = Completer<void>();
        await auth.logout();
        await switchTo(auth, 8, tokenB);
        await settle(tester);

        expect(shownFor(tester, en.zones), '–');
        expect(shownFor(tester, en.completed), isNot('2'));
        expect(shownFor(tester, en.favorites), isNot('2'));

        api.zonesGates[tokenB]!.complete();
      },
    );

    expect(shownFor(tester, en.zones), '2');
    expect(shownFor(tester, en.favorites), '1');
    expect(shownFor(tester, en.completed), '1');
  });

  testWidgets('a hidden tab waits to read the counts until it is shown', (
    tester,
  ) async {
    signIn();
    final visible = ValueNotifier(false);
    final api = Api()..trails = [false];
    var trailRequests = 0;

    await open(
      tester,
      api,
      visible: visible,
      act: () async {
        trailRequests = api.requests
            .where((p) => p.endsWith('/trails/'))
            .length;
        api.trails = [true];
        profileChanges.value++;
        await settle(tester);
        expect(
          api.requests.where((p) => p.endsWith('/trails/')).length,
          trailRequests,
        );

        visible.value = true;
      },
    );

    expect(shownFor(tester, en.favorites), '1');
  });

  testWidgets('one count failing leaves the other shown', (tester) async {
    signIn();
    final api = Api()
      ..trailsDown = true
      ..zones = [1, 2];

    await open(tester, api);

    expect(shownFor(tester, en.favorites), '–');
    expect(shownFor(tester, en.zones), '2');
  });
}
