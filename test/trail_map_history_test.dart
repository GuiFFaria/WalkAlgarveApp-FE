import 'dart:convert';

import 'package:flutter/foundation.dart';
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
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

// A blank 1x1 PNG, served for map tiles.
final tile = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

// Shaped like the API response: ids sit beside `properties`, not inside it.
final trail = jsonDecode('''
{
  "id": 6,
  "type": "Feature",
  "geometry": {"type": "LineString", "coordinates": [[-8.41, 37.09], [-8.42, 37.09]]},
  "properties": {
    "name": "Test trail",
    "distance_km": 1.0,
    "duration_min": 1,
    "trail_type": "LINEAR",
    "difficulty": "Easy",
    "pois": {"features": [
      {"id": 11, "geometry": {"type": "Point", "coordinates": [-8.41, 37.09]}, "properties": {"name": "A"}},
      {"id": 12, "geometry": {"type": "Point", "coordinates": [-8.42, 37.09]}, "properties": {"name": "B"}}
    ]}
  }
}
''');

/// Times the map has started listening for positions.
int listens = 0;

/// Calls the map made to the permission plugin.
final permissionCalls = <String>[];

/// Sends positions to the map opened by the latest call of [walkThen].
late MockStreamHandlerEventSink location;

/// Opens the map over a first screen, starts the trail, passes its first point
/// and asks to finish. Returns the requests the API received.
Future<List<http.Request>> walkThen(
  WidgetTester tester,
  Future<void> Function(Future<void> Function() settle) act, {
  List<double> walkedTo = const [-8.415],
  Map<String, dynamic>? of,
  bool askToFinish = true,
  bool start = true,
  bool sendFixes = true,
  bool notificationsAllowed = true,
  Future<void>? permissionGate,
  Future<http.Response> Function(http.Request)? api,
}) async {
  listens = 0;
  permissionCalls.clear();
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('flutter.baseflow.com/geolocator'),
    (call) async => switch (call.method) {
      'isLocationServiceEnabled' => true,
      'checkPermission' => await (permissionGate?.then((_) => 2) ?? Future.value(2)), // while in use
      _ => null,
    },
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('flutter.baseflow.com/permissions/methods'),
    (call) async {
      permissionCalls.add(call.method);
      final status = notificationsAllowed ? 1 : 0;
      return call.method == 'requestPermissions' ? {15: status} : status;
    },
  );
  messenger.setMockStreamHandler(
    const EventChannel('flutter.baseflow.com/geolocator_updates'),
    MockStreamHandler.inline(
      onListen: (_, sink) {
        listens++;
        location = sink;
      },
      onCancel: (_) {},
    ),
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (_) async => ['wifi'],
  );
  SharedPreferences.setMockInitialValues({
    'auth_token': 'access',
    'user': '{"id": 7}',
  });
  dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
  final requests = <http.Request>[];
  final client = MockClient((request) async {
    if (request.url.host != 'api.test') {
      return http.Response.bytes(tile, 200);
    }
    // The completion screen asks about an earlier review.
    if (request.method == 'GET' && request.url.path.endsWith('/reviews/')) {
      return http.Response('[]', 200);
    }
    requests.add(request);
    return (api ?? confirm)(request);
  });
  final translations = lookupAppLocalizations(const Locale('en'));

  await http.runWithClient(() async {
    Future<void> settle() => tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(
          // The app's theme is built once, so it keeps the first platform.
          theme: AppTheme.light.copyWith(platform: defaultTargetPlatform),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // Stands for the screen the map is opened from.
          home: const Scaffold(),
        ),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute(builder: (_) => TrailMapScreen(trail: of ?? trail)),
        );
    await settle();
    await settle();
    await tester.tap(find.text(start ? translations.start : translations.back));
    await settle();

    // At the first point, then onwards along the route.
    for (final longitude in [
      if (start && sendFixes) ...[-8.41, ...walkedTo],
    ]) {
      location.success({'latitude': 37.09, 'longitude': longitude});
      await settle();
    }

    if (askToFinish) {
      await tester.tap(find.text(translations.finish_trail_button));
      await settle();
      // The sheet needs a second frame to slide in.
      await settle();
    }
    await act(settle);
  }, () => client);

  return requests;
}

Future<http.Response> confirm(http.Request request) async {
  final sent = jsonDecode(request.body);
  return http.Response(
    jsonEncode({'id': 31, 'client_uuid': sent['client_uuid']}),
    201,
  );
}

Future<http.Response> offline(http.Request _) async =>
    throw http.ClientException('offline');

Future<http.Response> refuse(http.Request _) async =>
    http.Response('{"trail": ["Invalid pk"]}', 400);

/// Answers the first request with [first] and the others with a confirmation.
Future<http.Response> Function(http.Request) onceThenConfirm(
  Future<http.Response> Function(http.Request) first,
) {
  var calls = 0;
  return (request) => calls++ == 0 ? first(request) : confirm(request);
}

/// Presses the phone's back button.
Future<void> systemBack(
  WidgetTester tester,
  Future<void> Function() settle,
) async {
  await tester.binding.handlePopRoute();
  await settle();
  await settle();
}

/// Taps the back button over the map.
Future<void> mapBack(
  WidgetTester tester,
  Future<void> Function() settle,
) async {
  await tester.tap(find.byTooltip('Back'));
  await settle();
  await settle();
}

/// Swipes in from the left edge, as on an iPhone.
Future<void> swipeBack(
  WidgetTester tester,
  Future<void> Function() settle,
) async {
  await tester.dragFrom(const Offset(5, 300), const Offset(600, 0));
  await settle();
  await settle();
}

/// Taps a button of the sheet and waits for the screens to follow.
Future<void> choose(
  WidgetTester tester,
  Future<void> Function() settle,
  String button,
) async {
  await tester.tap(find.text(button));
  await settle();
  // Cancelling a stream completes outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await settle();
  await settle();
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  testWidgets('a walk stopped early is saved as not completed', (tester) async {
    final requests = await walkThen(
      tester,
      (settle) => choose(tester, settle, en.finish),
    );

    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/users/7/history/',
    ]);
    final saved = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(saved['trail'], 6);
    expect(saved['completed'], isFalse);
    expect(saved.keys, isNot(contains('rating')));
    expect(saved.keys, isNot(contains('notes')));
    expect(saved['pois_visited'], [11]);
    expect(saved['distance_actual_km'], closeTo(0.44, 0.02));
    expect(
      DateTime.parse(
        saved['ended_at'],
      ).isBefore(DateTime.parse(saved['visited_at'])),
      isFalse,
    );
    expect(find.byType(TrailMapScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  // Steps of 135 m or less along the rest of the route.
  const toTheEnd = [-8.4115, -8.413, -8.4145, -8.416, -8.4175, -8.419, -8.42];

  /// Lets the saving and the change of screens finish.
  Future<void> arrive(
    WidgetTester tester,
    Future<void> Function() settle,
  ) async {
    for (var i = 0; i < 2; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await settle();
    }
    await settle();
  }

  testWidgets('reaching the end saves the walk and shows it once', (
    tester,
  ) async {
    final requests = await walkThen(
      tester,
      (settle) => arrive(tester, settle),
      walkedTo: toTheEnd,
      askToFinish: false,
    );

    final saved = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(saved['completed'], isTrue);
    expect(saved['pois_visited'], [11, 12]);
    expect(saved['distance_actual_km'], closeTo(0.89, 0.02));
    expect(find.byType(TrailCompletionScreen), findsOneWidget);
    expect(find.byType(TrailMapScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('arriving closes an open question and completes the walk', (
    tester,
  ) async {
    final requests = await walkThen(tester, (settle) async {
      expect(find.text(en.finish_trail_title), findsOneWidget);
      for (final longitude in toTheEnd) {
        location.success({'latitude': 37.09, 'longitude': longitude});
        await settle();
      }
      await arrive(tester, settle);
    });

    expect(jsonDecode(requests.single.body)['completed'], isTrue);
    expect(find.text(en.finish_trail_title), findsNothing);
    expect(find.byType(TrailCompletionScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a trail without points of interest is tracked too', (
    tester,
  ) async {
    final bare = jsonDecode(jsonEncode(trail)) as Map<String, dynamic>;
    bare['properties'].remove('pois');

    final requests = await walkThen(
      tester,
      (settle) => arrive(tester, settle),
      of: bare,
      walkedTo: toTheEnd,
      askToFinish: false,
    );

    expect(jsonDecode(requests.single.body)['completed'], isTrue);
    expect(find.byType(TrailCompletionScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('going back from the question keeps the walk running', (
    tester,
  ) async {
    final requests = await walkThen(
      tester,
      (settle) => choose(tester, settle, en.back),
    );

    expect(requests, isEmpty);
    expect(find.text(en.finish_trail_title), findsNothing);
    expect(find.text(en.finish_trail_button), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  for (final (way, leave) in [
    ('the phone back button', systemBack),
    ('the back button on the map', mapBack),
  ]) {
    testWidgets('leaving with $way asks before ending the walk', (
      tester,
    ) async {
      final requests = await walkThen(
        tester,
        (settle) => leave(tester, settle),
        askToFinish: false,
      );

      expect(find.text(en.finish_trail_title), findsOneWidget);
      expect(find.byType(TrailMapScreen), findsOneWidget);
      expect(requests, isEmpty);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('confirming after $way saves the walk and leaves', (
      tester,
    ) async {
      final requests = await walkThen(tester, (settle) async {
        await leave(tester, settle);
        await choose(tester, settle, en.finish);
      }, askToFinish: false);

      final saved = jsonDecode(requests.single.body) as Map<String, dynamic>;
      expect(saved['completed'], isFalse);
      expect(saved['pois_visited'], [11]);
      expect(saved['distance_actual_km'], closeTo(0.44, 0.02));
      expect(saved.keys, containsAll(['ended_at', 'duration_actual_min']));
      expect(find.byType(TrailMapScreen), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('cancelling the leave question keeps the walk running', (
    tester,
  ) async {
    final requests = await walkThen(tester, (settle) async {
      await systemBack(tester, settle);
      await choose(tester, settle, en.back);
      for (final longitude in toTheEnd) {
        location.success({'latitude': 37.09, 'longitude': longitude});
        await settle();
      }
      await arrive(tester, settle);
    }, askToFinish: false);

    expect(jsonDecode(requests.single.body)['completed'], isTrue);
    expect(find.byType(TrailCompletionScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('pressing back on the question keeps walking', (tester) async {
    final requests = await walkThen(tester, (settle) async {
      await systemBack(tester, settle);
      await systemBack(tester, settle);
    }, askToFinish: false);

    expect(requests, isEmpty);
    expect(find.text(en.finish_trail_title), findsNothing);
    expect(find.byType(TrailMapScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a back swipe does not leave a walk', (tester) async {
    final requests = await walkThen(
      tester,
      (settle) => swipeBack(tester, settle),
      askToFinish: false,
    );

    expect(requests, isEmpty);
    expect(find.byType(TrailMapScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a back swipe leaves the map before the start', (tester) async {
    await walkThen(
      tester,
      (settle) => swipeBack(tester, settle),
      start: false,
      askToFinish: false,
    );

    expect(find.byType(TrailMapScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('leaving before the start asks nothing', (tester) async {
    final requests = await walkThen(
      tester,
      (settle) => mapBack(tester, settle),
      start: false,
      askToFinish: false,
    );

    expect(requests, isEmpty);
    expect(find.text(en.finish_trail_title), findsNothing);
    expect(find.byType(TrailMapScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  /// Finishes the walk against [api], then does [then].
  Future<List<http.Request>> finishThen(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) api, [
    Future<void> Function(Future<void> Function() settle)? then,
  ]) => walkThen(tester, api: api, (settle) async {
    await choose(tester, settle, en.finish);
    // Sending the walk takes a few more turns than leaving the map.
    await arrive(tester, settle);
    await then?.call(settle);
  });

  /// Taps Retry on the message and waits for the walk to be sent.
  Future<void> retry(
    WidgetTester tester,
    Future<void> Function() settle,
  ) async {
    await choose(tester, settle, en.retry);
    await arrive(tester, settle);
  }

  testWidgets('a saved walk shows no message', (tester) async {
    await finishThen(tester, confirm);

    expect(find.byType(SnackBar), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an unsent walk is reported with a retry, then fades', (
    tester,
  ) async {
    await finishThen(tester, offline, (settle) async {
      expect(find.text(en.walk_waiting), findsOneWidget);
      expect(find.text(en.retry), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    expect(find.byType(SnackBar), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  for (final (problem, first, message) in [
    ('unsent', offline, en.walk_waiting),
    ('refused', refuse, en.walk_refused),
  ]) {
    testWidgets('retrying an $problem walk saves it once', (tester) async {
      final requests = await finishThen(tester, onceThenConfirm(first), (
        settle,
      ) async {
        expect(find.text(message), findsOneWidget);
        await retry(tester, settle);
      });

      expect(requests.map((r) => r.method), ['POST', 'POST']);
      expect(requests.map((r) => jsonDecode(r.body)['client_uuid']).toSet(), {
        jsonDecode(requests.first.body)['client_uuid'],
      });
      expect(find.text(en.walk_saved), findsOneWidget);
      expect(find.text(message), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('retrying while still offline reports it again', (tester) async {
    final requests = await finishThen(tester, offline, (settle) async {
      await retry(tester, settle);
    });

    expect(requests, hasLength(2));
    expect(find.text(en.walk_waiting), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the message about a refused walk stays until closed', (
    tester,
  ) async {
    await finishThen(tester, refuse, (settle) async {
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text(en.walk_refused), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
    });

    expect(find.byType(SnackBar), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a walk that could not be stored can be retried', (tester) async {
    final requests = await walkThen(tester, (settle) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user');
      await choose(tester, settle, en.finish);
      await arrive(tester, settle);
      expect(find.text(en.walk_not_stored), findsOneWidget);
      expect(find.byType(TrailMapScreen), findsNothing);

      await prefs.setString('user', '{"id": 7}');
      await retry(tester, settle);
    });

    expect(requests.single.method, 'POST');
    expect(find.text(en.walk_saved), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an unsent walk is reported on the completion screen', (
    tester,
  ) async {
    await walkThen(
      tester,
      (settle) => arrive(tester, settle),
      api: offline,
      walkedTo: toTheEnd,
      askToFinish: false,
    );

    expect(find.byType(TrailCompletionScreen), findsOneWidget);
    expect(find.text(en.walk_waiting), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('saving a rating clears the message about the walk', (
    tester,
  ) async {
    final requests = await walkThen(
      tester,
      (settle) async {
        await arrive(tester, settle);
        expect(find.text(en.walk_refused), findsOneWidget);
        await tester.tap(find.byTooltip(en.star_count(4)));
        await settle();
        await settle();
        await tester.tap(find.text(en.review_publish));
        await arrive(tester, settle);
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
      },
      api: onceThenConfirm(refuse),
      walkedTo: toTheEnd,
      askToFinish: false,
    );

    final walk = requests.lastWhere(
      (r) => r.url.path.endsWith('/history/') && r.method == 'POST',
    );
    expect(jsonDecode(walk.body)['rating'], 4);
    expect(find.byType(SnackBar), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
