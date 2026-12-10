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
import 'package:walk_algarve_app/data/stores/profile_stats.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/zone_card/zone_card_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/data/stores/profile_changes.dart';
import 'package:walk_algarve_app/views/screens/zone_details/zone_details_screen.dart';
import 'package:walk_algarve_app/views/screens/zones_list/zones_list_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

final en = lookupAppLocalizations(const Locale('en'));

Map<String, dynamic> zone(int id, String name, String municipality) => {
      'id': id,
      'name': name,
      'thumbnail_url': '',
      'municipality': {'id': id, 'name': municipality},
      'translations': {
        'en': {'name': name, 'description': 'About $name'},
      },
    };

final ludo = zone(1, 'Ludo', 'Faro');
final benagil = zone(2, 'Benagil', 'Lagoa');

/// A token as the app reads it: only the expiry matters.
String token(Duration expiresIn) {
  final expiry = DateTime.now().add(expiresIn).millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url.encode(utf8.encode('{"exp": $expiry}'));
  return 'header.$payload.signature';
}

String cachedZones(List<int> zones) =>
    jsonEncode({'user_id': 7, 'zones': zones});

final valid = token(const Duration(hours: 1));
final expired = token(const Duration(hours: -1));

/// The API: every zone, and the ids of the ones the user owns.
MockClient api(List<Map<String, dynamic>> zones, List<int> owned) =>
    MockClient((request) async => http.Response(
          jsonEncode(request.url.path.endsWith('/user/zones/')
              ? {'zones_owned': owned}
              : zones),
          200,
        ));

void connectivity(String result) {
  TestWidgetsFlutterBinding.ensureInitialized()
      .defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [result],
      );
}

Widget app(Widget screen) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(
          create: (_) => LocaleProvider()..setLocale(const Locale('en')),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    );

Future<void> show(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(app(screen));
  await tester.pumpAndSettle();
}

void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> openZones(
  WidgetTester tester,
  List<Map<String, dynamic>> zones, {
  List<int> owned = const [],
  required Future<void> Function() then,
}) async {
  tallScreen(tester);
  await http.runWithClient(() async {
    await show(tester, const ZonesListScreen());
    await then();
  }, () => api(zones, owned));
}

/// Opens the list against an API that, like `/user/zones/`, answers 401 to any
/// token but [accepted]. Returns the requests it received.
Future<List<http.Request>> openSignedIn(
  WidgetTester tester, {
  required String accepted,
  List<int> owned = const [],
  Future<http.Response> Function()? renewal,
  int userZonesStatus = 200,
}) async {
  final requests = <http.Request>[];
  tallScreen(tester);

  await http.runWithClient(
    () => show(tester, const ZonesListScreen()),
    () => MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/token/refresh/')) {
        return renewal!();
      }
      if (!request.url.path.endsWith('/user/zones/')) {
        return http.Response(jsonEncode([ludo, benagil]), 200);
      }
      if (request.headers['Authorization'] != 'Bearer $accepted') {
        return http.Response('{"code": "token_not_valid"}', 401);
      }
      return http.Response(
        jsonEncode({'zones_owned': owned}),
        userZonesStatus,
      );
    }),
  );
  return requests;
}

Iterable<String> paths(List<http.Request> requests) =>
    requests.map((request) => request.url.path);

void expectOwnedOnly(WidgetTester tester) {
  expect(find.text(en.your_zones), findsOneWidget);
  expect(find.text(en.other_zones), findsNothing);
}

void expectOwned(WidgetTester tester, String name) {
  expect(find.text(en.your_zones), findsOneWidget);
  expect(top(tester, name), lessThan(top(tester, en.other_zones)));
}

double top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

Future<void> filterBy(WidgetTester tester, String option) async {
  await tester.tap(find.byTooltip(en.select_municipality));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, option));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': valid,
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connectivity('wifi');
  });

  testWidgets('owned zones come first, under their own heading',
      (tester) async {
    await openZones(tester, [ludo, benagil], owned: [2], then: () async {
      expect(top(tester, en.your_zones), lessThan(top(tester, 'Benagil')));
      expect(top(tester, 'Benagil'), lessThan(top(tester, en.other_zones)));
      expect(top(tester, en.other_zones), lessThan(top(tester, 'Ludo')));
      expect(find.text(en.zone_unlocked), findsOneWidget);
      expect(find.text(en.zone_locked), findsOneWidget);
      expect(find.byType(OfflineBannerWidget), findsNothing);
    });
  });

  testWidgets('a group without zones has no heading', (tester) async {
    await openZones(tester, [ludo], then: () async {
      expect(find.text(en.your_zones), findsNothing);
      expect(find.text(en.other_zones), findsOneWidget);
    });
  });

  testWidgets('the municipality filter narrows the list and can be cleared',
      (tester) async {
    await openZones(tester, [ludo, benagil], then: () async {
      await filterBy(tester, 'Lagoa');
      expect(find.byType(ZoneCardWidget), findsOneWidget);
      expect(find.text('Benagil'), findsOneWidget);

      await tester.tap(find.byTooltip(en.select_municipality));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Lagoa'),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(en.close));
      await tester.pumpAndSettle();
      expect(find.byType(ZoneCardWidget), findsOneWidget);

      await filterBy(tester, en.show_all);
      expect(find.byType(ZoneCardWidget), findsNWidgets(2));
    });
  });

  testWidgets('pull to refresh keeps the filter', (tester) async {
    var requests = 0;
    final server = api([ludo, benagil], []);
    tallScreen(tester);

    await http.runWithClient(() async {
      await show(tester, const ZonesListScreen());
      await filterBy(tester, 'Lagoa');
      final before = requests;

      await tester.fling(find.byType(ListView), const Offset(0, 600), 1000);
      await tester.pumpAndSettle();

      expect(requests, greaterThan(before));
      expect(find.byType(ZoneCardWidget), findsOneWidget);
      expect(find.text('Benagil'), findsOneWidget);
    },
        () => MockClient((request) async {
              requests++;
              return http.Response.fromStream(await server.send(
                http.Request(request.method, request.url),
              ));
            }));
  });

  testWidgets('saved zones are shown offline, with a banner', (tester) async {
    connectivity('none');
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'cached_zones': jsonEncode([ludo]),
      'cached_user_zones': cachedZones([1]),
    });

    await openZones(tester, [], then: () async {
      expect(find.text(en.offline_zones), findsOneWidget);
      expect(find.text('Ludo'), findsOneWidget);
      expect(find.text(en.your_zones), findsOneWidget);
    });
  });

  testWidgets('saved zones are shown when the zones request fails',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': valid,
      'cached_zones': jsonEncode([ludo]),
    });
    tallScreen(tester);

    await http.runWithClient(() async {
      await show(tester, const ZonesListScreen());
      expect(find.text(en.offline_zones), findsOneWidget);
      expect(find.text('Ludo'), findsOneWidget);
      expect(find.text(en.your_zones), findsOneWidget);
    },
        () => MockClient((request) async =>
            request.url.path.endsWith('/user/zones/')
                ? http.Response('{"zones_owned": [1]}', 200)
                : http.Response('{}', 500)));
  });

  testWidgets('a failed zones request with nothing saved shows the banner',
      (tester) async {
    await http.runWithClient(() async {
      await show(tester, const ZonesListScreen());
      expect(find.text(en.offline_zones), findsOneWidget);
      expect(find.text(en.no_zones_available), findsOneWidget);
    }, () => MockClient((_) async => http.Response('{}', 500)));
  });

  testWidgets('an empty list says there are no zones', (tester) async {
    await openZones(tester, [], then: () async {
      expect(find.text(en.no_zones_available), findsOneWidget);
    });
  });

  testWidgets('a zone without a translation shows its own name',
      (tester) async {
    final untranslated = {...ludo, 'translations': <String, dynamic>{}};

    await openZones(tester, [untranslated], then: () async {
      expect(find.text('Ludo'), findsOneWidget);
    });
  });

  testWidgets('the placeholder shows a lock only on a locked zone',
      (tester) async {
    await openZones(tester, [ludo, benagil], owned: [2], then: () async {
      Finder inCard(String name, IconData icon) => find.descendant(
            of: find.widgetWithText(ZoneCardWidget, name),
            matching: find.byIcon(icon),
          );

      expect(inCard('Benagil', Icons.image_outlined), findsOneWidget);
      // The placeholder and the locked tag.
      expect(inCard('Ludo', Icons.lock_outline), findsNWidgets(2));
      expect(inCard('Benagil', Icons.lock_outline), findsNothing);
    });
  });

  testWidgets('tapping a card opens the zone and back returns', (tester) async {
    await openZones(tester, [benagil], owned: [2], then: () async {
      await tester.tap(find.text('Benagil'));
      await tester.pumpAndSettle();

      expect(find.byType(ZoneDetailsScreen), findsOneWidget);
      expect(find.text('About Benagil'), findsOneWidget);
      expect(find.text(en.viewTrails), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      expect(find.byType(ZoneDetailsScreen), findsNothing);
    });
  });

  testWidgets('an expired token is renewed before owned zones are requested',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': expired,
      'refresh_token': 'refresh',
    });
    final renewed = token(const Duration(hours: 2));

    await openSignedIn(
      tester,
      accepted: renewed,
      owned: [2],
      renewal: () async => http.Response('{"access": "$renewed"}', 200),
    );

    expectOwned(tester, 'Benagil');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cached_user_zones'), cachedZones([2]));
  });

  for (final (name, renewal) in <(String, Future<http.Response> Function())>[
    ('is rejected', () async => http.Response('{}', 401)),
    ('gets a server error', () async => http.Response('{}', 503)),
    ('cannot reach the API', () async => throw http.ClientException('down')),
  ]) {
    testWidgets('saved zones stay owned when the renewal $name',
        (tester) async {
      SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
        'auth_token': expired,
        'refresh_token': 'refresh',
        'cached_user_zones': cachedZones([1]),
      });

      await openSignedIn(tester, accepted: valid, renewal: renewal);

      expectOwned(tester, 'Ludo');
      expect(find.byType(OfflineBannerWidget), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cached_user_zones'), cachedZones([1]));
      expect(prefs.getString('refresh_token'), 'refresh');
    });
  }

  testWidgets('reading the owned zones tells the profile they may have moved',
      (tester) async {
    final before = profileChanges.value;

    await openSignedIn(tester, accepted: valid, owned: [2]);

    expect(profileChanges.value, before + 1);
  });

  testWidgets('owned zones that could not be read leave the profile alone',
      (tester) async {
    final before = profileChanges.value;

    await openSignedIn(tester, accepted: valid, userZonesStatus: 500);

    expect(profileChanges.value, before);
  });

  testWidgets('a valid token is used as it is', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': valid,
      'refresh_token': 'refresh',
      'cached_user_zones': cachedZones([1]),
    });

    final requests =
        await openSignedIn(tester, accepted: valid, owned: [2]);

    expectOwned(tester, 'Benagil');
    expect(paths(requests), isNot(contains('/api/auth/token/refresh/')));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cached_user_zones'), cachedZones([2]));
  });

  testWidgets('saved zones stay owned when their request fails',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': valid,
      'cached_user_zones': cachedZones([1]),
    });

    await openSignedIn(tester, accepted: valid, userZonesStatus: 500);

    expectOwned(tester, 'Ludo');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cached_user_zones'), cachedZones([1]));
  });

  testWidgets('closing the list during a renewal is harmless', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': expired,
      'refresh_token': 'refresh',
    });
    final renewal = Completer<http.Response>();

    await http.runWithClient(
      () async {
        await tester.pumpWidget(app(const ZonesListScreen()));
        await tester.pump();
        await tester.pumpWidget(app(const SizedBox()));
        renewal.complete(http.Response('{}', 503));
        await tester.pumpAndSettle();
      },
      () => MockClient((request) async =>
          request.url.path.endsWith('/auth/token/refresh/')
              ? renewal.future
              : request.url.path.endsWith('/user/zones/')
                  ? renewal.future.then((_) => http.Response('{}', 401))
                  : http.Response('[]', 200)),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('a locked zone offers to unlock it', (tester) async {
    await show(tester, ZoneDetailsScreen(zone: ludo));

    expect(find.text(en.viewTrails), findsNothing);
    expect(find.text(en.unlockZone), findsOneWidget);
  });

  testWidgets('long names fit a small screen with large text', (tester) async {
    final long = zone(
      3,
      'Parque Natural da Ria Formosa e Ilhas Barreira',
      'Vila Real de Santo António',
    );
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await http.runWithClient(() async {
      await show(tester, const ZonesListScreen());
      expect(tester.takeException(), isNull);

      await filterBy(tester, 'Vila Real de Santo António');
      expect(tester.takeException(), isNull);

      await show(tester, ZoneDetailsScreen(zone: long));
      expect(tester.takeException(), isNull);
    }, () => api([long], []));
  });

  testWidgets('offline with nothing saved says there are no zones',
      (tester) async {
    connectivity('none');

    await openZones(tester, [], then: () async {
      expect(find.text(en.no_zones_available), findsOneWidget);
      expect(find.text(en.offline_zones), findsOneWidget);
    });
  });

  /// Opens the list with the owned zones held back until [reply] completes.
  Future<void> openWhileAwaiting(
    WidgetTester tester,
    Completer<void> reply, {
    required Future<void> Function() then,
    int status = 200,
  }) async {
    tallScreen(tester);
    await http.runWithClient(() async {
      await show(tester, const ZonesListScreen());
      await then();
    },
        () => MockClient((request) async {
              if (!request.url.path.endsWith('/user/zones/')) {
                return http.Response(jsonEncode([ludo, benagil]), 200);
              }
              await reply.future;
              return http.Response('{"zones_owned": [1]}', status);
            }));
  }

  void saveZones({List<int>? owned}) => SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        'auth_token': valid,
        'cached_zones': jsonEncode([ludo]),
        if (owned != null) 'cached_user_zones': cachedZones(owned),
      });

  testWidgets('saved zones show while the reply is awaited, then update',
      (tester) async {
    saveZones(owned: [1]);
    final reply = Completer<void>();

    await openWhileAwaiting(tester, reply, then: () async {
      expectOwnedOnly(tester);
      expect(find.byType(ListSkeletonWidget), findsNothing);
      expect(find.byType(OfflineBannerWidget), findsNothing);
      expect(find.text('Benagil'), findsNothing);

      reply.complete();
      await tester.pumpAndSettle();

      expect(find.text('Benagil'), findsOneWidget);
    });
  });

  testWidgets('saved zones stay, with the banner, when the refresh fails',
      (tester) async {
    saveZones(owned: [1]);
    final reply = Completer<void>();

    await openWhileAwaiting(tester, reply, then: () async {
      reply.completeError(http.ClientException('down'));
      await tester.pumpAndSettle();

      expect(find.text('Ludo'), findsOneWidget);
      expect(find.byType(OfflineBannerWidget), findsOneWidget);
    });
  });

  testWidgets('saved zones wait for the reply when ownership is unknown',
      (tester) async {
    saveZones();
    final reply = Completer<void>();

    await openWhileAwaiting(tester, reply, then: () async {
      expect(find.byType(ListSkeletonWidget), findsOneWidget);
      expect(find.byType(ZoneCardWidget), findsNothing);

      reply.complete();
      await tester.pumpAndSettle();

      expect(find.byType(ZoneCardWidget), findsNWidgets(2));
    });
  });

  testWidgets('a zone unlocked during a refresh stays unlocked',
      (tester) async {
    saveZones(owned: [1]);
    final first = Completer<void>()..complete();
    var reply = first;
    var ownedRequests = 0;

    tallScreen(tester);
    await http.runWithClient(() async {
      await show(tester, const ZonesListScreen());

      reply = Completer<void>();
      await tester.fling(find.byType(ListView), const Offset(0, 600), 1000);
      // The request starts once the indicator has settled.
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(ownedRequests, 2);
      expect(find.byType(ZoneCardWidget), findsNWidgets(2));
      expect(find.byType(ListSkeletonWidget), findsNothing);

      // What the zone's details do once the unlock is confirmed.
      ProfileStats.recordUnlock(7, 2);
      tester
          .widget<ZoneCardWidget>(find.widgetWithText(ZoneCardWidget, 'Benagil'))
          .onUnlocked!();
      reply.complete();
      await tester.pumpAndSettle();

      expect(find.text(en.your_zones), findsOneWidget);
      expect(find.text(en.other_zones), findsNothing);
    },
        () => MockClient((request) async {
              if (!request.url.path.endsWith('/user/zones/')) {
                return http.Response(jsonEncode([ludo, benagil]), 200);
              }
              ownedRequests++;
              await reply.future;
              return http.Response('{"zones_owned": [1]}', 200);
            }));
  });

  testWidgets('an older reply arriving last is ignored', (tester) async {
    saveZones(owned: [1]);
    final older = Completer<http.Response>();
    var requests = 0;

    tallScreen(tester);
    await http.runWithClient(() async {
      await show(tester, const ZonesListScreen());
      await tester.fling(find.byType(ListView), const Offset(0, 600), 1000);
      await tester.pumpAndSettle();
      older.complete(http.Response(jsonEncode([ludo]), 200));
      await tester.pumpAndSettle();

      expect(find.text('Benagil'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cached_zones'), jsonEncode([ludo, benagil]));
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/user/zones/')) {
                return http.Response('{"zones_owned": [1]}', 200);
              }
              return ++requests == 1
                  ? await older.future
                  : http.Response(jsonEncode([ludo, benagil]), 200);
            }));
  });

  for (final (name, saved) in [
    ('are cut short', '[{'),
    ('are not a list', '{}'),
    ('hold something else', '[1]'),
  ]) {
    testWidgets('zones are still asked for when the saved ones $name',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        'auth_token': valid,
        'cached_zones': saved,
        'cached_user_zones': cachedZones([1]),
      });

      await openZones(tester, [ludo, benagil], then: () async {
        expect(find.byType(ZoneCardWidget), findsNWidgets(2));
      });
    });
  }
}
