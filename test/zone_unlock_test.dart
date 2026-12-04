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
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/helpers/profile_changes.dart';
import 'package:walk_algarve_app/views/helpers/profile_stats.dart';
import 'package:walk_algarve_app/views/helpers/zone_unlock.dart';
import 'package:walk_algarve_app/views/screens/zone_details/zone_details_screen.dart';
import 'package:walk_algarve_app/views/screens/zones_list/zones_list_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

const unlockPath = '/api/zones/1/unlock/';

final ludo = <String, dynamic>{
  'id': 1,
  'name': 'Ludo',
  'thumbnail_url': '',
  'translations': <String, dynamic>{},
};

/// A token as the app reads it: only the expiry matters.
final valid = () {
  final expiry = DateTime.now()
          .add(const Duration(hours: 1))
          .millisecondsSinceEpoch ~/
      1000;
  return 'header.${base64Url.encode(utf8.encode('{"exp": $expiry}'))}.sig';
}();

String savedZones(List<int> zones) =>
    jsonEncode({'user_id': 7, 'zones': zones});

http.Response unlocked([int status = 201]) => http.Response(
      jsonEncode({'zone': 1, 'owned': true, 'already_owned': status == 200}),
      status,
    );

Widget app(Widget screen, {String language = 'en'}) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(
          create: (_) => LocaleProvider()..setLocale(Locale(language)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    );

/// Runs [body] against an API whose unlock endpoint is [unlock]. Returns the
/// unlock requests it received.
Future<List<http.Request>> withApi(
  Future<void> Function() body, {
  required Future<http.Response> Function(http.Request) unlock,
  Future<http.Response> Function()? renewal,
}) async {
  final requests = <http.Request>[];
  await http.runWithClient(
    body,
    () => MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/unlock/')) {
        requests.add(request);
        return unlock(request);
      }
      if (path.endsWith('/auth/token/refresh/')) return renewal!();
      return http.Response(
        jsonEncode(path.endsWith('/user/zones/')
            ? {'zones_owned': <int>[]}
            : [ludo]),
        200,
      );
    }),
  );
  return requests;
}

Future<void> openDetails(WidgetTester tester, {String language = 'en'}) async {
  await tester.pumpWidget(
    app(ZoneDetailsScreen(zone: ludo), language: language),
  );
  await tester.pumpAndSettle();
}

/// The button in the confirmation sheet, over the one that opened it.
Finder confirmButton(AppLocalizations t) =>
    find.widgetWithText(FilledButton, t.unlockZone).last;

Future<void> askToUnlock(WidgetTester tester) async {
  await tester.tap(find.text(en.unlockZone));
  await tester.pumpAndSettle();
}

Future<void> confirm(WidgetTester tester) async {
  await tester.tap(confirmButton(en));
  await tester.pumpAndSettle();
}

/// Confirms while the reply is still out, when the spinner never settles.
Future<void> confirmAndWait(WidgetTester tester) async {
  await tester.tap(confirmButton(en));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<String?> saved() async =>
    (await SharedPreferences.getInstance()).getString('cached_user_zones');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': valid,
      'refresh_token': 'refresh',
      'cached_user_zones': savedZones([2]),
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => ['wifi'],
        );
  });

  for (final (name, status) in [('a new unlock', 201), ('an owned zone', 200)]) {
    testWidgets('$name offers the trails and saves the zone', (tester) async {
      final before = profileChanges.value;

      final requests = await withApi(() async {
        await openDetails(tester);
        await askToUnlock(tester);
        expect(find.text(en.unlock_zone_title('Ludo')), findsOneWidget);
        expect(find.text(en.unlock_zone_body), findsOneWidget);
        await confirm(tester);
      }, unlock: (_) async => unlocked(status));

      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, unlockPath);
      expect(requests.single.headers['Authorization'], 'Bearer $valid');
      expect(find.text(en.viewTrails), findsOneWidget);
      expect(find.text(en.unlockZone), findsNothing);
      expect(find.text(en.zone_unlocked), findsOneWidget);
      expect(find.text(en.zone_locked), findsNothing);
      expect(await saved(), savedZones([2, 1]));
      expect(profileChanges.value, before + 1);
    });
  }

  testWidgets('cancelling sends nothing', (tester) async {
    final requests = await withApi(() async {
      await openDetails(tester);
      await askToUnlock(tester);
      await tester.tap(find.text(en.cancel));
      await tester.pumpAndSettle();
    }, unlock: (_) async => unlocked());

    expect(requests, isEmpty);
    expect(find.text(en.unlockZone), findsOneWidget);
    expect(find.text(en.unlock_zone_body), findsNothing);
  });

  for (final (name, failure) in <(String, Future<http.Response> Function())>[
    ('a server error', () async => http.Response('oops', 500)),
    ('being offline', () async => throw http.ClientException('offline')),
    ('an unreadable reply', () async => http.Response('<html>', 200)),
    ('a reply without ownership', () async => http.Response('{}', 200)),
  ]) {
    testWidgets('$name shows an error, and retrying unlocks', (tester) async {
      final before = profileChanges.value;
      var fail = true;

      final requests = await withApi(() async {
        await openDetails(tester);
        await askToUnlock(tester);
        await confirm(tester);

        expect(find.text(en.unlock_zone_failed), findsOneWidget);
        expect(find.text(en.viewTrails), findsNothing);
        expect(await saved(), savedZones([2]));
        expect(profileChanges.value, before);

        fail = false;
        await tester.tap(find.text(en.retry));
        await tester.pumpAndSettle();
      }, unlock: (_) async => fail ? failure() : unlocked());

      expect(requests, hasLength(2));
      expect(find.text(en.viewTrails), findsOneWidget);
      expect(find.text(en.unlock_zone_failed), findsNothing);
    });
  }

  testWidgets('an expired token is renewed and the unlock sent again',
      (tester) async {
    final requests = await withApi(
      () async {
        await openDetails(tester);
        await askToUnlock(tester);
        await confirm(tester);
      },
      unlock: (request) async =>
          request.headers['Authorization'] == 'Bearer renewed'
              ? unlocked()
              : http.Response('{}', 401),
      renewal: () async => http.Response('{"access": "renewed"}', 200),
    );

    expect(requests, hasLength(2));
    expect(find.text(en.viewTrails), findsOneWidget);
  });

  testWidgets('an expired session says so, without a retry', (tester) async {
    await withApi(
      () async {
        await openDetails(tester);
        await askToUnlock(tester);
        await confirm(tester);
      },
      unlock: (_) async => http.Response('{}', 401),
      renewal: () async => http.Response('{}', 401),
    );

    expect(find.text(en.session_expired), findsOneWidget);
    expect(find.text(en.retry), findsNothing);
    expect(find.text(en.unlockZone), findsNothing);
    expect(find.text(en.viewTrails), findsNothing);
    expect(await saved(), savedZones([2]));
  });

  testWidgets('tapping twice sends one request and shows progress',
      (tester) async {
    final reply = Completer<http.Response>();

    final requests = await withApi(() async {
      await openDetails(tester);
      await tester.tap(find.text(en.unlockZone));
      await tester.tap(find.text(en.unlockZone), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text(en.unlock_zone_body), findsOneWidget);

      await tester.tap(confirmButton(en));
      await tester.tap(confirmButton(en), warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text(en.unlockZone));
      await tester.pump();
      expect(find.text(en.unlock_zone_body), findsNothing);

      reply.complete(unlocked());
      await tester.pumpAndSettle();
    }, unlock: (_) => reply.future);

    expect(requests, hasLength(1));
    expect(find.byType(ZoneDetailsScreen), findsOneWidget);
    expect(find.text(en.viewTrails), findsOneWidget);
  });

  for (final (name, user) in <(String, String?)>[
    ('signing out', null),
    ('switching account', '{"id": 8}'),
  ]) {
    testWidgets('a reply after $name saves nothing', (tester) async {
      final reply = Completer<http.Response>();
      final before = profileChanges.value;

      await withApi(() async {
        await openDetails(tester);
        await askToUnlock(tester);
        await confirmAndWait(tester);

        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('cached_user_zones');
        user == null
            ? await prefs.remove('user')
            : await prefs.setString('user', user);
        reply.complete(unlocked());
        await tester.pumpAndSettle();
      }, unlock: (_) => reply.future);

      expect(await saved(), isNull);
      expect(profileChanges.value, before);
      expect(find.text(en.viewTrails), findsNothing);
    });
  }

  Future<void> openFromList(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const ZonesListScreen()));
    await tester.pumpAndSettle();
    expect(find.text(en.your_zones), findsNothing);
    await tester.tap(find.text('Ludo'));
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  void expectListedAsOwned() {
    expect(find.byType(ZoneDetailsScreen), findsNothing);
    expect(find.text(en.your_zones), findsOneWidget);
    expect(find.text(en.other_zones), findsNothing);
    expect(find.text(en.zone_unlocked), findsOneWidget);
  }

  testWidgets('the list shows the zone as owned on return', (tester) async {
    await withApi(() async {
      await openFromList(tester);
      await askToUnlock(tester);
      await confirm(tester);
      await goBack(tester);

      expectListedAsOwned();
      await tester.tap(find.text('Ludo'));
      await tester.pumpAndSettle();
      expect(find.text(en.viewTrails), findsOneWidget);
    }, unlock: (_) async => unlocked());
  });

  testWidgets('a reply after leaving the screen still updates the list',
      (tester) async {
    final reply = Completer<http.Response>();

    await withApi(() async {
      await openFromList(tester);
      await askToUnlock(tester);
      await confirmAndWait(tester);
      await goBack(tester);
      reply.complete(unlocked());
      await tester.pumpAndSettle();
    }, unlock: (_) => reply.future);

    expect(tester.takeException(), isNull);
    expectListedAsOwned();
    expect(await saved(), savedZones([1]));
  });

  testWidgets('a list never read stays unknown after an unlock',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cached_user_zones');

    await withApi(() async {
      await openDetails(tester);
      await askToUnlock(tester);
      await confirm(tester);
    }, unlock: (_) async => unlocked());

    expect(find.text(en.viewTrails), findsOneWidget);
    expect(await saved(), isNull);

    // Started offline, the count is unknown rather than one.
    final offline = ProfileStats(
      ensureFreshToken: () async => false,
      refreshToken: () async => false,
    );
    expect(await offline.zones(), isNull);

    await prefs.setString('cached_zones', jsonEncode([ludo]));
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => ['none'],
        );
    await tester.pumpWidget(app(const SizedBox()));
    await tester.pumpWidget(app(const ZonesListScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Ludo'), findsOneWidget);
    expect(find.text(en.offline_zones), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an older owned zones reply does not undo an unlock',
      (tester) async {
    final unlockReply = Completer<http.Response>();
    final olderReply = Completer<http.Response>();
    var reads = 0;

    await http.runWithClient(() async {
      await openFromList(tester);
      await askToUnlock(tester);
      await confirmAndWait(tester);
      await goBack(tester);
      await tester.fling(find.byType(ListView), const Offset(0, 500), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(reads, 2);

      unlockReply.complete(unlocked());
      await tester.pump();
      olderReply.complete(http.Response('{"zones_owned": []}', 200));
      await tester.pumpAndSettle();

      expectListedAsOwned();
      expect(await saved(), savedZones([1]));
    }, () => MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/unlock/')) return unlockReply.future;
          if (!path.endsWith('/user/zones/')) {
            return http.Response(jsonEncode([ludo]), 200);
          }
          return ++reads == 1
              ? http.Response('{"zones_owned": []}', 200)
              : olderReply.future;
        }));
  });

  /// Reads the owned zones count, with [meanwhile] run while the request is out.
  Future<int?> countDuring(Future<void> Function() meanwhile) {
    final reply = Completer<http.Response>();
    final sent = Completer<void>();
    return http.runWithClient(() async {
      final count = ProfileStats(
        ensureFreshToken: () async => true,
        refreshToken: () async => false,
      ).zones();
      await sent.future;
      await meanwhile();
      reply.complete(http.Response('{"zones_owned": []}', 200));
      return count;
    }, () => MockClient((request) async {
          if (request.url.path.endsWith('/unlock/')) return unlocked();
          sent.complete();
          return reply.future;
        }));
  }

  Future<void> unlockLudo() async => expect(
        await unlockZone(1, refreshToken: () async => false),
        UnlockOutcome.unlocked,
      );

  test('an older count reply does not undo an unlock', () async {
    expect(await countDuring(unlockLudo), 1);
    expect(await saved(), savedZones([1]));
  });

  test('a reply requested after an unlock is taken as it is', () async {
    await http.runWithClient(
      unlockLudo,
      () => MockClient((_) async => unlocked()),
    );

    expect(await countDuring(() async {}), 0);
    expect(await saved(), savedZones([]));
  });

  test('an unlock is not added to another account', () async {
    final mark = ProfileStats.unlockMark;
    await http.runWithClient(
      unlockLudo,
      () => MockClient((_) async => unlocked()),
    );

    expect(ProfileStats.withUnlocksSince(mark, 7, []), [1]);
    expect(ProfileStats.withUnlocksSince(mark, 8, []), isEmpty);
  });

  testWidgets('the flow is in Portuguese when the app is', (tester) async {
    await withApi(() async {
      await openDetails(tester, language: 'pt');
      await tester.tap(find.text('Desbloquear zona'));
      await tester.pumpAndSettle();

      expect(find.text(pt.unlock_zone_title('Ludo')), findsOneWidget);
      expect(find.text(pt.unlock_zone_body), findsOneWidget);
      expect(find.text(pt.cancel), findsOneWidget);
      await tester.tap(confirmButton(pt));
      await tester.pumpAndSettle();

      expect(find.text(pt.unlock_zone_failed), findsOneWidget);
      expect(find.text(pt.retry), findsOneWidget);
    }, unlock: (_) async => http.Response('{}', 500));
  });

  testWidgets('the error fits a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await withApi(() async {
      await openDetails(tester);
      await askToUnlock(tester);
      await tester.ensureVisible(confirmButton(en));
      await confirm(tester);
    }, unlock: (_) async => http.Response('{}', 500));

    expect(find.text(en.unlock_zone_failed), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
