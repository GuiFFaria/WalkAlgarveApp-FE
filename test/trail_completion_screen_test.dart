import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

final en = lookupAppLocalizations(const Locale('en'));

final walk = Walk(
  trailId: 6,
  startedAt: DateTime(2026, 7, 1, 9),
  endedAt: DateTime(2026, 7, 1, 14, 40),
  distanceKm: 11.84,
  visitedPoiIds: [11, 12],
  completed: true,
);

void connectivity(String result) {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [result],
      );
}

/// Opens the screen above a first one and returns the requests the API got.
Future<List<http.Request>> open(
  WidgetTester tester,
  Future<void> Function() act, {
  Locale locale = const Locale('en'),
}) async {
  final requests = <http.Request>[];
  await http.runWithClient(
    () async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SizedBox(),
        ),
      );
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute(
              builder: (_) => TrailCompletionScreen(
                trail: const {
                  'id': 6,
                  'properties': {'name': 'Seven Valleys'},
                },
                walk: walk,
                walks: WalkStore(refreshToken: () async => false),
              ),
            ),
          );
      await tester.pumpAndSettle();
      await act();
      await tester.pump();
      // Parts of an HTTP reply complete outside the test's fake clock.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    },
    () => MockClient((request) async {
      requests.add(request);
      final sent = jsonDecode(request.body);
      return http.Response(
        jsonEncode({'id': 31, 'client_uuid': sent['client_uuid']}),
        201,
      );
    }),
  );
  return requests;
}

Future<void> press(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'token',
      'user': '{"id": 7}',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connectivity('wifi');
  });

  testWidgets('a message leaves the buttons within reach', (tester) async {
    await open(tester, () async {
      final screen = tester.element(find.byType(TrailCompletionScreen));
      ScaffoldMessenger.of(
        screen,
      ).showSnackBar(const SnackBar(content: Text('Walk not saved')));
      await tester.pumpAndSettle();

      expect(find.text(en.save).hitTestable(), findsOneWidget);
      expect(find.text(en.not_now).hitTestable(), findsOneWidget);
    });
  });

  testWidgets('keeps the buttons above the keyboard', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);

    await open(tester, () async {
      expect(
        tester.getBottomLeft(find.byType(TextButton)).dy,
        lessThanOrEqualTo(500),
      );
    });
  });

  testWidgets('sums up the walk', (tester) async {
    await open(tester, () async {
      expect(find.text(en.trail_completed_title), findsOneWidget);
      expect(find.text('Seven Valleys'), findsOneWidget);
      expect(find.text('11.8 km'), findsOneWidget);
      expect(find.text('5 h 40 min'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text(en.completion_offline), findsNothing);
    });
  });

  testWidgets('says the walk will be sent later when offline', (tester) async {
    connectivity('none');

    await open(tester, () async {
      expect(find.text(en.completion_offline), findsOneWidget);
    });
  });

  testWidgets('saves the rating and the note with the walk', (tester) async {
    final requests = await open(tester, () async {
      await press(tester, find.byTooltip(en.star_count(4)));
      await tester.pump();
      expect(find.byIcon(Icons.star), findsNWidgets(4));
      await tester.enterText(find.byType(TextField), '  Great views  ');
      await press(tester, find.text(en.save));
    });

    final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
    expect(body['client_uuid'], walk.clientUuid);
    expect(body['completed'], isTrue);
    expect(body['rating'], 4);
    expect(body['notes'], 'Great views');
    expect(find.byType(TrailCompletionScreen), findsNothing);
  });

  for (final button in ['save', 'not now']) {
    testWidgets('"$button" with nothing filled in only closes', (tester) async {
      final requests = await open(tester, () async {
        await press(tester, find.text(button == 'save' ? en.save : en.not_now));
      });

      expect(requests, isEmpty);
      expect(find.byType(TrailCompletionScreen), findsNothing);
    });
  }

  testWidgets('"not now" discards what was filled in', (tester) async {
    final requests = await open(tester, () async {
      await press(tester, find.byTooltip(en.star_count(1)));
      await press(tester, find.text(en.not_now));
    });

    expect(requests, isEmpty);
  });

  for (final language in ['en', 'pt']) {
    testWidgets('fits a small screen with large text ($language)', (
      tester,
    ) async {
      connectivity('none');
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final translations = lookupAppLocalizations(Locale(language));

      await open(tester, () async {
        expect(find.text(translations.trail_completed_title), findsOneWidget);
        expect(tester.takeException(), isNull);
        await press(tester, find.byTooltip(translations.star_count(5)));
        await press(tester, find.text(translations.not_now));
      }, locale: Locale(language));
    });
  }
}
