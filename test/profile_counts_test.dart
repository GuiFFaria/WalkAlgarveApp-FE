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
import 'package:walk_algarve_app/views/helpers/profile_stats.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// What the fake API holds; any of it can be made to fail.
class Api {
  List<bool> trails = [];
  List<int> zones = [];
  List<int> completed = [];
  bool trailsDown = false;
  bool zonesDown = false;

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/trails/')) {
      if (trailsDown) return http.Response('{}', 500);
      return http.Response(
        jsonEncode([
          for (final (i, favorite) in trails.indexed)
            {
              'id': i + 1,
              'properties': {'is_favorite': favorite},
            },
        ]),
        200,
      );
    }
    if (path.endsWith('/user/zones/')) {
      if (zonesDown) return http.Response('{}', 500);
      return http.Response(jsonEncode({'zones_owned': zones}), 200);
    }
    return http.Response(
      jsonEncode([
        for (final id in completed)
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

/// A token that has not expired, so no renewal is needed.
final freshToken = 'header.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
          1000,
    })))}.signature';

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
  Future<void> Function()? act,
}) => http.runWithClient(() async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(),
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

/// The value shown above [label] in its stats card.
String shownFor(WidgetTester tester, String label) {
  final stat = find.ancestor(
    of: find.text(label),
    matching: find.byType(Column),
  );
  final texts = tester.widgetList<Text>(
    find.descendant(of: stat.first, matching: find.byType(Text)),
  );
  return texts.first.data!;
}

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
        ProfileStats.changes.value++;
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
        ProfileStats.changes.value++;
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
        'cached_user_zones': '[1, 2]',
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
}
