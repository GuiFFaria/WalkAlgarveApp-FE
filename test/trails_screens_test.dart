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
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/trail_details/trail_details_screen.dart';
import 'package:walk_algarve_app/views/screens/trails_list/trails_list_screen.dart';
import 'package:walk_algarve_app/views/screens/zone_details/zone_details_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

const zone = {'id': 3, 'name': 'Faro'};

/// A token as the app reads it: only the expiry matters.
String token(Duration expiresIn) {
  final expiry = DateTime.now().add(expiresIn).millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url.encode(utf8.encode('{"exp": $expiry}'));
  return 'header.$payload.signature';
}

final valid = token(const Duration(hours: 1));

Map<String, dynamic> trail({
  int id = 1,
  String name = 'Seven Valleys',
  Map<String, dynamic> facts = const {
    'distance_km': 12.0,
    'duration_min': 6,
    'trail_type': 'LINEAR',
    'difficulty': 'Moderate',
    'is_bike_friendly': true,
  },
  bool favorite = false,
}) =>
    {
      'id': id,
      'properties': {
        'name': name,
        'description': 'A walk along the cliffs.',
        'thumbnail_url': '',
        'translations': <dynamic>[],
        'is_favorite': favorite,
        ...facts,
      },
    };

void connectivity(String result) {
  TestWidgetsFlutterBinding.ensureInitialized()
      .defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [result],
      );
}

Future<void> show(
  WidgetTester tester,
  Widget screen, {
  String language = 'en',
}) async {
  await tester.pumpWidget(MultiProvider(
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
  ));
  await tester.pumpAndSettle();
}

/// Opens the trail list against a fake API and returns what it received.
Future<List<http.Request>> openList(
  WidgetTester tester,
  List<Map<String, dynamic>> trails, {
  required Future<void> Function() then,
  int postStatus = 201,
  Future<http.Response> Function(http.Request)? api,
}) async {
  final requests = <http.Request>[];
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await http.runWithClient(() async {
    await show(tester, const TrailsListScreen(zone: zone));
    await then();
  },
      () => MockClient((request) async {
            requests.add(request);
            if (api != null) return api(request);
            return request.method == 'POST'
                ? http.Response('{"is_favorite": true}', postStatus)
                : http.Response(jsonEncode(trails), 200, headers: {
                    'content-type': 'application/json; charset=utf-8',
                  });
          }));
  return requests;
}

List<Map<String, dynamic>> twoTrails() => [
      trail(),
      trail(id: 2, name: 'São Brás Loop', facts: {
        'distance_km': 4.0,
        'duration_min': 2,
        'trail_type': 'CIRCULAR',
        'difficulty': 'Easy',
        'is_bike_friendly': false,
      }),
    ];

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the sheet, taps the options and applies them.
Future<void> choose(WidgetTester tester, List<String> options) async {
  await tap(tester, find.byTooltip(en.filters));
  for (final option in options) {
    await tap(tester, find.widgetWithText(ChoiceChip, option));
  }
  await tap(tester, find.byType(FilledButton));
}

Finder chip(String label) => find.widgetWithText(InputChip, label);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'auth_token': valid});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connectivity('wifi');
  });

  testWidgets('the list names the zone and shows each trail\'s facts',
      (tester) async {
    await openList(tester, [trail()], then: () async {
      expect(find.text(en.zone_subtitle('Faro')), findsOneWidget);
      for (final fact in ['Seven Valleys', '12 km', '6 h', 'Linear']) {
        expect(find.text(fact), findsOneWidget);
      }
      expect(find.text(en.difficulty_moderate), findsOneWidget);
      expect(find.text(en.trail_photo), findsOneWidget);
      expect(find.byType(OfflineBannerWidget), findsNothing);
    });
  });

  testWidgets('facts follow the language', (tester) async {
    final halfway = trail(facts: {'distance_km': 7.5, 'difficulty': 'Hard'});

    await show(tester, TrailDetailsScreen(trail: halfway), language: 'pt');

    expect(find.text('7,5 km'), findsOneWidget);
    expect(find.text(pt.difficulty_hard), findsOneWidget);
  });

  testWidgets('an unknown difficulty is shown as sent', (tester) async {
    final odd = trail(facts: {'difficulty': 'Expert'});

    await show(tester, TrailDetailsScreen(trail: odd), language: 'pt');

    expect(find.text('Expert'), findsOneWidget);
  });

  testWidgets('details show the facts, bikes and the whole description',
      (tester) async {
    await show(tester, TrailDetailsScreen(trail: trail()));

    for (final fact in ['12 km', '6 h', 'Linear', en.difficulty_moderate]) {
      expect(find.text(fact), findsOneWidget);
    }
    expect(find.byIcon(Icons.arrow_forward), findsOneWidget);
    expect(find.text(en.bike_friendly), findsOneWidget);
    expect(find.text('A walk along the cliffs.'), findsOneWidget);
    expect(find.text(en.view_map), findsOneWidget);
  });

  testWidgets('a circular trail has a loop icon and says no bikes',
      (tester) async {
    final loop = trail(
      facts: {'trail_type': 'CIRCULAR', 'is_bike_friendly': false},
    );

    await show(tester, TrailDetailsScreen(trail: loop));

    expect(find.byIcon(Icons.loop), findsOneWidget);
    expect(find.text('Circular'), findsOneWidget);
    expect(find.text(en.no_bikes), findsOneWidget);
  });

  testWidgets('missing facts and bike information are left out',
      (tester) async {
    await show(tester, TrailDetailsScreen(trail: trail(facts: {})));

    expect(tester.takeException(), isNull);
    expect(find.textContaining(' km'), findsNothing);
    expect(find.textContaining(' h'), findsNothing);
    expect(find.text(en.bike_friendly), findsNothing);
    expect(find.text(en.no_bikes), findsNothing);
  });

  testWidgets('tapping a card opens the trail and back returns',
      (tester) async {
    await openList(tester, [trail()], then: () async {
      await tester.tap(find.text('Seven Valleys'));
      await tester.pumpAndSettle();
      expect(find.byType(TrailDetailsScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(TrailDetailsScreen), findsNothing);
    });
  });

  testWidgets('the heart saves a favorite online', (tester) async {
    final requests = await openList(tester, [trail()], then: () async {
      await tester.tap(find.byTooltip(en.favorite_add));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.text(en.favorite_added), findsOneWidget);
      expect(find.byType(TrailDetailsScreen), findsNothing);
    });

    final saved = requests.singleWhere((r) => r.method == 'POST');
    expect(jsonDecode(saved.body), {'trail_id': 1});
    expect(saved.headers['Authorization'], 'Bearer $valid');
  });

  testWidgets('a favorite changed offline is queued', (tester) async {
    connectivity('none');
    SharedPreferences.setMockInitialValues({
      'auth_token': valid,
      'cached_trails_zone_3': jsonEncode([trail(favorite: true)]),
    });

    final requests = await openList(tester, [], then: () async {
      expect(find.text(en.offline_saved_data), findsOneWidget);

      await tester.tap(find.byTooltip(en.favorite_remove));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(find.text(en.favorite_removed_offline), findsOneWidget);
    });

    final prefs = await SharedPreferences.getInstance();
    final queued = jsonDecode(prefs.getString('pending_favorites')!);
    expect(queued.single['trail_id'], 1);
    expect(queued.single['favorite'], false);
    expect(requests, isEmpty);
  });

  testWidgets('a favorite changed offline survives reopening the list',
      (tester) async {
    connectivity('none');
    SharedPreferences.setMockInitialValues({
      'auth_token': valid,
      'cached_trails_zone_3': jsonEncode([trail()]),
    });

    await openList(tester, [], then: () async {
      await tester.tap(find.byTooltip(en.favorite_add));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await show(tester, const TrailsListScreen(zone: zone));

      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });
  });

  testWidgets('waiting changes are sent before the list is fetched',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': valid,
      'pending_favorites': jsonEncode([
        {'trail_id': 1, 'favorite': true},
      ]),
    });

    final requests =
        await openList(tester, [trail(favorite: true)], then: () async {});

    expect(requests.map((r) => r.method), ['POST', 'GET']);
  });

  testWidgets('a change still waiting shows on the fetched list',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': valid,
      'pending_favorites': jsonEncode([
        {'trail_id': 1, 'favorite': true},
      ]),
    });

    await openList(tester, [trail()], postStatus: 500, then: () async {
      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('cached_trails_zone_3')!);
    expect(saved.single['properties']['is_favorite'], true);
  });

  testWidgets('a favorite the API refuses is undone', (tester) async {
    await openList(tester, [trail()], postStatus: 404, then: () async {
      await tester.tap(find.byTooltip(en.favorite_add));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('cached_trails_zone_3')!);
    expect(saved.single['properties']['is_favorite'], false);
  });

  group('with a token that needs renewing', () {
    /// Answers like the real API, which shows no favorites to an expired token.
    Future<http.Response> Function(http.Request) api({int renewal = 200}) =>
        (request) async {
          if (request.url.path.endsWith('/auth/token/refresh/')) {
            return http.Response('{"access": "renewed"}', renewal);
          }
          if (request.method == 'POST') return http.Response('', 401);
          final signedIn =
              request.headers['Authorization'] == 'Bearer renewed';
          return http.Response(
              jsonEncode([trail(favorite: signedIn)]), 200);
        };

    void signIn({
      Duration expiresIn = const Duration(hours: -1),
      bool savedFavorite = true,
      List<Map<String, dynamic>> waiting = const [],
    }) {
      SharedPreferences.setMockInitialValues({
        'auth_token': token(expiresIn),
        'refresh_token': 'refresh',
        'cached_trails_zone_3':
            jsonEncode([trail(favorite: savedFavorite)]),
        if (waiting.isNotEmpty) 'pending_favorites': jsonEncode(waiting),
      });
    }

    Future<bool> savedHeart() async {
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('cached_trails_zone_3')!);
      return saved.single['properties']['is_favorite'];
    }

    for (final (name, expiresIn) in [
      ('an expired token', const Duration(hours: -1)),
      ('a token about to expire', const Duration(seconds: 20)),
    ]) {
      testWidgets('$name is renewed before the trails are asked for',
          (tester) async {
        signIn(expiresIn: expiresIn, savedFavorite: false);

        final requests = await openList(tester, [], api: api(),
            then: () async {
          expect(find.byIcon(Icons.favorite), findsOneWidget);
        });

        expect(requests.map((r) => r.url.path),
            ['/api/auth/token/refresh/', '/api/trails/']);
      });
    }

    for (final (name, status) in [
      ('fails', 500),
      ('is refused', 401),
    ]) {
      testWidgets('the saved hearts stay when the renewal $name',
          (tester) async {
        signIn();

        await openList(tester, [], api: api(renewal: status), then: () async {
          expect(find.byIcon(Icons.favorite), findsOneWidget);
          expect(find.byType(SnackBar), findsNothing);
        });

        expect(await savedHeart(), isTrue);
      });
    }

    testWidgets('a waiting change still wins over the saved heart',
        (tester) async {
      signIn(waiting: [
        {'trail_id': 1, 'favorite': false},
      ]);

      final requests = await openList(tester, [], api: api(renewal: 500),
          then: () async {
        expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      });

      // Nothing can be sent without a token, so it isn't tried.
      expect(requests.where((r) => r.url.path == '/api/trails/'),
          hasLength(1));
    });

    testWidgets('a valid token is used as it is', (tester) async {
      signIn(expiresIn: const Duration(hours: 1));

      final requests = await openList(tester, [trail()], then: () async {
        expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      });

      expect(requests.map((r) => r.method), ['GET']);
    });
  });

  testWidgets('an empty list says there are no trails', (tester) async {
    await openList(tester, [], then: () async {
      expect(find.text(en.no_trails_available), findsOneWidget);
    });
  });

  testWidgets('pull to refresh asks for the trails again', (tester) async {
    final requests = await openList(tester, [trail()], then: () async {
      await tester.fling(find.byType(CustomScrollView), const Offset(0, 500), 1000);
      await tester.pumpAndSettle();
    });

    expect(requests.where((r) => r.method == 'GET'), hasLength(2));
  });

  testWidgets('a long description scrolls below the photo', (tester) async {
    final wordy = trail(facts: {'description': 'Cliffs and coves. ' * 200});

    for (final screen in <Widget>[
      TrailDetailsScreen(trail: wordy),
      ZoneDetailsScreen(zone: {
        'id': 3,
        'translations': {
          'en': {'description': 'Cliffs and coves. ' * 200},
        },
      }),
    ]) {
      await show(tester, screen);
      final text = find.textContaining('Cliffs and coves.');
      final before = tester.getTopLeft(text).dy;

      await tester.drag(
          find.byType(SingleChildScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(text).dy, lessThan(before));
      // The scrolling area, which clips its text, starts below the photo.
      expect(
        tester.getTopLeft(find.byType(SingleChildScrollView)).dy,
        greaterThanOrEqualTo(270),
      );
    }
  });

  testWidgets('long names fit a small screen with large text', (tester) async {
    final long = trail(
      name: 'Percurso Pedestre das Falésias e Lagoas do Barlavento Algarvio',
    );
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await http.runWithClient(() async {
      await show(tester, const TrailsListScreen(zone: zone), language: 'pt');
      expect(tester.takeException(), isNull);

      await show(tester, TrailDetailsScreen(trail: long), language: 'pt');
      expect(tester.takeException(), isNull);
    }, () => MockClient((_) async => http.Response(jsonEncode([long]), 200)));
  });

  group('the saved trail list', () {
    void saveTrails() => SharedPreferences.setMockInitialValues({
          'auth_token': valid,
          'cached_trails_zone_3': jsonEncode([trail()]),
        });

    testWidgets('is written after a successful reading', (tester) async {
      await openList(tester, [trail()], then: () async {});

      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('cached_trails_zone_3')!), [trail()]);
    });

    final failures = <String, Future<http.Response> Function(http.Request)>{
      'the server fails': (_) async => http.Response('', 500),
      'the connection drops': (_) async =>
          throw http.ClientException('lost'),
      'the reply is not a list': (_) async => http.Response('{}', 200),
    };
    failures.forEach((situation, api) {
      testWidgets('is shown when $situation', (tester) async {
        saveTrails();

        await openList(tester, [], api: api, then: () async {
          expect(find.text('Seven Valleys'), findsOneWidget);
          expect(find.text(en.offline_saved_data), findsOneWidget);
        });
      });
    });

    testWidgets('offline with nothing saved says there are no trails',
        (tester) async {
      connectivity('none');

      final requests = await openList(tester, [], then: () async {
        expect(find.text(en.no_trails_available), findsOneWidget);
        expect(find.text(en.offline_saved_data), findsOneWidget);
      });

      expect(requests, isEmpty);
    });
  });

  group('searching and filtering', () {
    testWidgets('typing a name narrows the list without accents',
        (tester) async {
      await openList(tester, twoTrails(), then: () async {
        await tester.enterText(find.byType(TextField), 'sao bras');
        await tester.pumpAndSettle();

        expect(find.text('São Brás Loop'), findsOneWidget);
        expect(find.text('Seven Valleys'), findsNothing);

        await tap(tester, find.byTooltip(en.clear_search));
        expect(find.text('Seven Valleys'), findsOneWidget);
      });
    });

    testWidgets('trails start sorted by distance', (tester) async {
      await openList(tester, twoTrails(), then: () async {
        expect(find.text(en.trails_sorted_by(2, 'distance')), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('São Brás Loop')).dy,
          lessThan(tester.getTopLeft(find.text('Seven Valleys')).dy),
        );
      });
    });

    testWidgets('filters show as chips, are counted and can be removed',
        (tester) async {
      await openList(tester, twoTrails(), then: () async {
        await choose(tester, [en.difficulty_easy, en.filter_circular]);

        expect(find.text('Seven Valleys'), findsNothing);
        expect(chip(en.difficulty_easy), findsOneWidget);
        expect(chip(en.filter_circular), findsOneWidget);
        expect(find.descendant(
            of: find.byType(Badge), matching: find.text('2')), findsOneWidget);

        tester.widget<InputChip>(chip(en.difficulty_easy)).onDeleted!();
        await tester.pumpAndSettle();
        tester.widget<InputChip>(chip(en.filter_circular)).onDeleted!();
        await tester.pumpAndSettle();

        expect(find.text('Seven Valleys'), findsOneWidget);
        expect(find.byType(InputChip), findsNothing);
      });
    });

    testWidgets('the sheet applies only on its button and can clear all',
        (tester) async {
      await openList(tester, twoTrails(), then: () async {
        await tap(tester, find.byTooltip(en.filters));
        await tap(tester,
            find.widgetWithText(ChoiceChip, en.filter_bikes_only));
        expect(find.text(en.show_trails(1)), findsOneWidget);

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.byType(InputChip), findsNothing);

        await choose(tester, [en.filter_bikes_only, en.difficulty_moderate]);
        expect(find.byType(InputChip), findsNWidgets(2));

        await tap(tester, find.byTooltip(en.filters));
        await tap(tester, find.text(en.clear_filters));
        await tap(tester, find.byType(FilledButton));
        expect(find.byType(InputChip), findsNothing);
        expect(find.text('São Brás Loop'), findsOneWidget);
      });
    });

    testWidgets('a slider sets a maximum distance', (tester) async {
      await openList(tester, twoTrails(), then: () async {
        await tap(tester, find.byTooltip(en.filters));
        final distance = find.byType(Slider).first;
        tester.widget<Slider>(distance).onChanged!(5);
        await tester.pumpAndSettle();
        await tap(tester, find.byType(FilledButton));

        expect(chip(en.filter_up_to('5 km')), findsOneWidget);
        expect(find.text('Seven Valleys'), findsNothing);
      });
    });

    testWidgets('no match offers to clear the search and filters',
        (tester) async {
      await openList(tester, twoTrails(), then: () async {
        await choose(tester, [en.filter_circular]);
        await tester.enterText(find.byType(TextField), 'valleys');
        await tester.pumpAndSettle();
        expect(find.text(en.no_trails_found), findsOneWidget);

        await tap(tester, find.text(en.clear_search_and_filters));

        expect(find.text('Seven Valleys'), findsOneWidget);
        expect(find.text('São Brás Loop'), findsOneWidget);
        expect(find.byType(InputChip), findsNothing);
        expect(find.text('valleys'), findsNothing);
      });
    });

    testWidgets('pulling to refresh keeps the search and filters',
        (tester) async {
      final requests = await openList(tester, twoTrails(), then: () async {
        await choose(tester, [en.filter_circular]);
        await tester.enterText(find.byType(TextField), 'loop');
        await tester.pumpAndSettle();

        await tester.fling(
            find.text('São Brás Loop'), const Offset(0, 500), 1000);
        await tester.pumpAndSettle();

        expect(chip(en.filter_circular), findsOneWidget);
        expect(find.text('loop'), findsOneWidget);
        expect(find.text('Seven Valleys'), findsNothing);
      });

      expect(requests.where((r) => r.method == 'GET'), hasLength(2));
    });

    testWidgets('a favorite changed while filtered keeps the hidden trails',
        (tester) async {
      connectivity('none');
      SharedPreferences.setMockInitialValues({
        'auth_token': valid,
        'cached_trails_zone_3': jsonEncode(twoTrails()),
      });

      await openList(tester, [], then: () async {
        await choose(tester, [en.filter_circular]);
        expect(find.text('Seven Valleys'), findsNothing);

        await tap(tester, find.byTooltip(en.favorite_add));
      });

      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('cached_trails_zone_3')!);
      expect((saved as List).map((t) => t['id']), [1, 2]);
    });

    testWidgets('the sheet is in Portuguese on a short screen',
        (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await http.runWithClient(() async {
        await show(tester, const TrailsListScreen(zone: zone), language: 'pt');
        await tap(tester, find.byTooltip(pt.filters));

        expect(find.text(pt.filter_route_type), findsOneWidget);
        expect(find.text(pt.show_trails(2)), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, () => MockClient((_) async =>
          http.Response.bytes(utf8.encode(jsonEncode(twoTrails())), 200,
              headers: {'content-type': 'application/json; charset=utf-8'})));
    });

    testWidgets('many filters and the keyboard fit a small screen',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      connectivity('none');
      SharedPreferences.setMockInitialValues({
        'auth_token': valid,
        'cached_trails_zone_3': jsonEncode(twoTrails()),
      });

      await http.runWithClient(() async {
        await show(tester, const TrailsListScreen(zone: zone), language: 'pt');
        await tap(tester, find.byTooltip(pt.filters));
        for (final option in [
          pt.difficulty_easy,
          pt.difficulty_moderate,
          pt.difficulty_hard,
          pt.filter_circular,
          pt.filter_bikes_only,
        ]) {
          await tap(tester, find.widgetWithText(ChoiceChip, option));
        }
        await tap(tester, find.byType(FilledButton));
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // Below the chips, so it has to be scrolled to.
        await tester.drag(
            find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pumpAndSettle();
        await tap(tester, find.text(pt.clear_search_and_filters));
        expect(find.byType(InputChip), findsNothing);
      }, () => MockClient((_) async => http.Response('[]', 200)));
    });
  });

  http.Response listOf(List<Map<String, dynamic>> trails) =>
      http.Response(jsonEncode(trails), 200);

  void saveTrails(List<Map<String, dynamic>> trails) =>
      SharedPreferences.setMockInitialValues({
        'auth_token': valid,
        'cached_trails_zone_3': jsonEncode(trails),
      });

  testWidgets('placeholders show while a first load is awaited',
      (tester) async {
    final reply = Completer<http.Response>();

    await openList(tester, [], api: (_) => reply.future, then: () async {
      expect(find.byType(ListSkeletonWidget), findsOneWidget);

      reply.complete(listOf([trail()]));
      await tester.pumpAndSettle();

      expect(find.byType(ListSkeletonWidget), findsNothing);
      expect(find.text('Seven Valleys'), findsOneWidget);
    });
  });

  testWidgets('saved trails show while the reply is awaited, then update',
      (tester) async {
    saveTrails([trail()]);
    final reply = Completer<http.Response>();

    await openList(tester, [], api: (_) => reply.future, then: () async {
      expect(find.text('Seven Valleys'), findsOneWidget);
      expect(find.byType(ListSkeletonWidget), findsNothing);
      expect(find.text(en.offline_saved_data), findsNothing);

      reply.complete(listOf([trail(name: 'Renamed')]));
      await tester.pumpAndSettle();

      expect(find.text('Renamed'), findsOneWidget);
    });
  });

  testWidgets('saved trails stay, with the banner, when the refresh fails',
      (tester) async {
    saveTrails([trail()]);

    await openList(
      tester,
      [],
      api: (_) async => http.Response('boom', 500),
      then: () async {
        expect(find.text('Seven Valleys'), findsOneWidget);
        expect(find.text(en.offline_saved_data), findsOneWidget);
      },
    );
  });

  for (final (name, status, icon) in [
    ('saved', 201, Icons.favorite),
    ('refused', 400, Icons.favorite_border),
  ]) {
    testWidgets('a heart $name during a refresh outlives its older reply',
        (tester) async {
      saveTrails([trail()]);
      final reply = Completer<http.Response>();

      await openList(
        tester,
        [],
        api: (request) async => request.method == 'POST'
            ? http.Response('{"is_favorite": true}', status)
            : await reply.future,
        then: () async {
          await tester.tap(find.byTooltip(en.favorite_add));
          await tester.pumpAndSettle();

          reply.complete(listOf([trail()]));
          await tester.pumpAndSettle();

          expect(find.byIcon(icon), findsOneWidget);
        },
      );
    });
  }

  testWidgets('an older reply arriving last is ignored', (tester) async {
    saveTrails([trail()]);
    final older = Completer<http.Response>();
    var requests = 0;

    await openList(
      tester,
      [],
      api: (_) async => ++requests == 1
          ? await older.future
          : listOf([trail(name: 'Newer')]),
      then: () async {
        await tester.fling(
          find.byType(CustomScrollView),
          const Offset(0, 600),
          1000,
        );
        await tester.pumpAndSettle();
        older.complete(listOf([trail(name: 'Older')]));
        await tester.pumpAndSettle();

        expect(find.text('Newer'), findsOneWidget);
        expect(find.text('Older'), findsNothing);
      },
    );
  });

  for (final (name, saved) in [
    ('are cut short', '[{'),
    ('are not a list', '{}'),
    ('hold something else', '[1]'),
  ]) {
    testWidgets('trails are still asked for when the saved ones $name',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'auth_token': valid,
        'cached_trails_zone_3': saved,
      });

      await openList(tester, [trail()], then: () async {
        expect(find.text('Seven Valleys'), findsOneWidget);
      });
    });
  }
}
