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
import 'package:walk_algarve_app/views/helpers/review_store.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_reviews/trail_reviews_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'fake_reviews_api.dart';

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
  Future<http.Response> Function(http.Request)? api,
  Map<String, dynamic>? trail,
}) async {
  final requests = <http.Request>[];
  final handle = api ?? FakeReviewsApi().handle;
  await http.runWithClient(
    () async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: MaterialApp(
            theme: AppTheme.light,
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SizedBox(),
          ),
        ),
      );
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute(
              builder: (_) => TrailCompletionScreen(
                trail:
                    trail ??
                    {
                      'id': 6,
                      'properties': <String, dynamic>{'name': 'Seven Valleys'},
                    },
                walk: walk,
                walks: WalkStore(refreshToken: () async => false),
              ),
            ),
          );
      await settle(tester);
      await act();
      await settle(tester);
    },
    () => MockClient((request) {
      requests.add(request);
      return handle(request);
    }),
  );
  return requests;
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

/// The requests that change something.
Iterable<http.Request> sent(List<http.Request> requests) =>
    requests.where((r) => r.method != 'GET');

Future<void> publish(WidgetTester tester, {int stars = 4}) async {
  await press(tester, find.byTooltip(en.star_count(stars)));
  await tester.pump();
  await press(tester, find.text(en.review_publish));
  await settle(tester);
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

      expect(find.text(en.review_publish).hitTestable(), findsOneWidget);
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

  testWidgets('shows the notice above the keyboard', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 667);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);

    await open(tester, () async {
      expect(
        find.text(en.review_visibility_notice).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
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

  testWidgets('says the review is public before it can be published', (
    tester,
  ) async {
    final requests = await open(tester, () async {
      expect(
        find.text(en.review_visibility_notice).hitTestable(),
        findsOneWidget,
      );
      expect(
        tester.getBottomLeft(find.text(en.review_visibility_notice)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text(en.review_publish)).dy),
      );
    });

    expect(sent(requests), isEmpty);
  });

  testWidgets('publishing needs a star', (tester) async {
    final requests = await open(tester, () async {
      await tester.enterText(find.byType(TextField), 'Great views');
      await press(tester, find.text(en.review_publish));
    });

    expect(sent(requests), isEmpty);
    expect(find.byType(TrailCompletionScreen), findsOneWidget);
  });

  testWidgets('publishes the review and keeps it on the walk', (tester) async {
    final requests = await open(tester, () async {
      await tester.enterText(find.byType(TextField), '  Great views  ');
      await publish(tester);

      expect(find.text(en.review_published_title), findsOneWidget);
      expect(find.text(en.review_view_reviews), findsOneWidget);
      expect(find.text(en.review_view_history), findsOneWidget);
    });

    final bodies = {
      for (final request in sent(requests))
        request.url.path: jsonDecode(request.body) as Map<String, dynamic>,
    };
    expect(bodies['/api/trails/6/reviews/'], {
      'rating': 4,
      'comment': 'Great views',
    });
    final saved = bodies['/api/users/7/history/']!;
    expect(saved['client_uuid'], walk.clientUuid);
    expect(saved['rating'], 4);
    expect(saved['notes'], 'Great views');
  });

  testWidgets('the published review is listed from the confirmation', (
    tester,
  ) async {
    await open(tester, () async {
      await tester.enterText(find.byType(TextField), 'Great views');
      await publish(tester);
      await press(tester, find.text(en.review_view_reviews));
      await settle(tester);

      expect(find.byType(TrailReviewsScreen), findsOneWidget);
      expect(find.text('Great views'), findsOneWidget);
    });
  });

  testWidgets('a comment is cut at 500 characters', (tester) async {
    final requests = await open(tester, () async {
      await tester.enterText(find.byType(TextField), 'a' * 600);
      await publish(tester);
    });

    final review = sent(
      requests,
    ).singleWhere((r) => r.url.path.endsWith('/reviews/'));
    expect(jsonDecode(review.body)['comment'], 'a' * 500);
  });

  testWidgets('an offline review is kept to be published later', (
    tester,
  ) async {
    connectivity('none');

    await open(tester, () async {
      await publish(tester);

      expect(find.text(en.review_waiting_title), findsOneWidget);
      expect(find.text(en.review_view_reviews), findsNothing);
      await press(tester, find.text(en.close));
    }, api: unreachable);

    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString(ReviewStore.queueKey)!), hasLength(1));
    expect(find.byType(TrailCompletionScreen), findsNothing);
  });

  testWidgets('a refused review leaves the form with an error', (tester) async {
    await open(
      tester,
      () async {
        await publish(tester);

        expect(find.text(en.review_publish_failed), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.text(en.not_now), findsOneWidget);
      },
      api: (request) async =>
          request.method == 'POST' && request.url.path.endsWith('/reviews/')
          ? reply({'detail': 'no'}, 400)
          : FakeReviewsApi().handle(request),
    );
  });

  /// Refuses the review with [status] and answers the rest as usual.
  Future<http.Response> Function(http.Request) turningDown(
    int status,
    Map<String, dynamic> body,
  ) {
    final api = FakeReviewsApi();
    return (request) async =>
        request.method == 'POST' && request.url.path.endsWith('/reviews/')
        ? reply(body, status)
        : api.handle(request);
  }

  Future<void> expectWalkUntouched(List<http.Request> requests) async {
    expect(sent(requests).map((r) => r.url.path), ['/api/trails/6/reviews/']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pending_walks'), isNull);
  }

  testWidgets('a refused review then "not now" leaves nothing on the walk', (
    tester,
  ) async {
    final requests = await open(tester, () async {
      await tester.enterText(find.byType(TextField), 'Muddy');
      await publish(tester);
      await press(tester, find.text(en.not_now));
    }, api: turningDown(400, {'detail': 'no'}));

    expect(find.byType(TrailCompletionScreen), findsNothing);
    await expectWalkUntouched(requests);
  });

  testWidgets('publishing over an earlier review says so', (tester) async {
    final requests = await open(tester, () async {
      await tester.enterText(find.byType(TextField), 'A new text');
      await publish(tester);

      expect(find.text(en.review_already), findsOneWidget);
      expect(find.text(en.review_published_title), findsNothing);
      expect(find.byType(TextField), findsNothing);
      await press(tester, find.text(en.close));
    }, api: turningDown(409, {'code': 'already_reviewed'}));

    await expectWalkUntouched(requests);
  });

  testWidgets('the screen stays while publishing', (tester) async {
    final answer = Completer<void>();
    final api = FakeReviewsApi();

    await open(
      tester,
      () async {
        await press(tester, find.byTooltip(en.star_count(4)));
        await tester.pump();
        await tester.tap(find.text(en.review_publish));
        await tester.pump();
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(TrailCompletionScreen), findsOneWidget);

        answer.complete();
        await settle(tester);
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(find.byType(TrailCompletionScreen), findsNothing);
      },
      api: (request) async {
        if (request.method == 'POST') await answer.future;
        return api.handle(request);
      },
    );
  });

  testWidgets('a screen closed while publishing still rates the walk', (
    tester,
  ) async {
    final answer = Completer<void>();
    final api = FakeReviewsApi();

    await open(
      tester,
      () async {
        await press(tester, find.byTooltip(en.star_count(4)));
        await tester.pump();
        await tester.tap(find.text(en.review_publish));
        await tester.pump();
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        expect(find.byType(TrailCompletionScreen), findsNothing);

        answer.complete();
        await settle(tester);
      },
      api: (request) async {
        if (request.method == 'POST') await answer.future;
        return api.handle(request);
      },
    );

    expect(api.walks.single['rating'], 4);
  });

  testWidgets('history opens once the rated walk is sent', (tester) async {
    final answer = Completer<void>();
    final api = FakeReviewsApi();

    await open(
      tester,
      () async {
        await tester.enterText(find.byType(TextField), 'Great views');
        await publish(tester);
        await tester.tap(find.text(en.review_view_history));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(TrailHistoryScreen), findsNothing);

        answer.complete();
        await settle(tester);
        await settle(tester);
        expect(find.byType(TrailHistoryScreen), findsOneWidget);
        expect(find.text('Great views'), findsOneWidget);
      },
      api: (request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/history/')) {
          await answer.future;
        }
        return api.handle(request);
      },
    );
  });

  testWidgets('history opens even if the walk takes long', (tester) async {
    final api = FakeReviewsApi();
    final never = Completer<http.Response>();

    await open(
      tester,
      () async {
        await publish(tester);
        await tester.tap(find.text(en.review_view_history));
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        expect(find.byType(TrailHistoryScreen), findsOneWidget);

        // Lets the walk's own time limit end it.
        await tester.pump(const Duration(seconds: 30));
      },
      api: (request) =>
          request.method == 'POST' && request.url.path.endsWith('/history/')
          ? never.future
          : api.handle(request),
    );
  });

  testWidgets('publishing adds the rating to the trail summary', (
    tester,
  ) async {
    final properties = <String, dynamic>{
      'name': 'Seven Valleys',
      'average_rating': 5.0,
      'review_count': 1,
    };

    await open(
      tester,
      () => publish(tester),
      trail: {'id': 6, 'properties': properties},
    );

    expect(properties['review_count'], 2);
    expect(properties['average_rating'], 4.5);
  });

  testWidgets('a user who reviewed the trail is not asked again', (
    tester,
  ) async {
    final requests = await open(tester, () async {
      expect(find.text(en.review_already), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text(en.review_publish), findsNothing);
      await press(tester, find.text(en.close));
    }, api: (_) async => reply([review(1, own: true)]));

    expect(sent(requests), isEmpty);
    expect(find.byType(TrailCompletionScreen), findsNothing);
  });

  testWidgets('a review waiting on the phone is not asked again', (
    tester,
  ) async {
    connectivity('none');
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      ReviewStore.queueKey: '[{"user_id": 7, "trail": 6, "rating": 3}]',
    });

    await open(tester, () async {
      expect(find.text(en.review_already), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    }, api: unreachable);
  });

  testWidgets('"not now" publishes and saves nothing', (tester) async {
    final requests = await open(tester, () async {
      await press(tester, find.byTooltip(en.star_count(1)));
      await tester.enterText(find.byType(TextField), 'Muddy');
      await press(tester, find.text(en.not_now));
    });

    expect(sent(requests), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ReviewStore.queueKey), isNull);
    expect(prefs.getString('pending_walks'), isNull);
    expect(find.byType(TrailCompletionScreen), findsNothing);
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
        expect(
          find.text(translations.review_visibility_notice).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await press(tester, find.byTooltip(translations.star_count(5)));
        await press(tester, find.text(translations.not_now));
      }, locale: Locale(language));
    });
  }
}
