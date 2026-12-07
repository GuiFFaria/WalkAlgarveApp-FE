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
import 'package:walk_algarve_app/views/helpers/trail_helper.dart';
import 'package:walk_algarve_app/views/screens/trail_details/trail_details_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_reviews/trail_reviews_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'fake_reviews_api.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

Map<String, dynamic> trail({Object? average, int? count}) => {
  'id': 6,
  'properties': <String, dynamic>{
    'name': 'Seven Valleys',
    'thumbnail_url': '',
    'is_bike_friendly': true,
    'average_rating': average,
    if (count != null) 'review_count': count,
  },
};

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

Future<void> show(
  WidgetTester tester,
  Widget screen, {
  String language = 'en',
  Future<http.Response> Function(http.Request)? api,
  Future<void> Function()? then,
}) => http.runWithClient(() async {
  await tester.pumpWidget(
    MultiProvider(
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
    ),
  );
  await settle(tester);
  await then?.call();
}, () => MockClient(api ?? (_) async => reply([])));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'user': '{"id": 7}'});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (_) async => ['wifi'],
        );
  });

  for (final (language, label) in [
    ('en', '4.5 · 2 reviews'),
    ('pt', '4,5 · 2 avaliações'),
  ]) {
    testWidgets('details show the average and count ($language)', (
      tester,
    ) async {
      await show(
        tester,
        TrailDetailsScreen(trail: trail(average: 4.5, count: 2)),
        language: language,
      );

      expect(find.text(label), findsOneWidget);
    });
  }

  testWidgets('details say there are no reviews, and open an empty list', (
    tester,
  ) async {
    await show(
      tester,
      TrailDetailsScreen(trail: trail(count: 0)),
      then: () async {
        await tester.tap(find.text(en.reviews_none));
        await settle(tester);

        expect(find.byType(TrailReviewsScreen), findsOneWidget);
        expect(find.text(en.reviews_none), findsOneWidget);
        expect(find.text(en.reviews_empty_body), findsOneWidget);
      },
    );
  });

  testWidgets('a trail saved without a summary still leads to the reviews', (
    tester,
  ) async {
    await show(tester, TrailDetailsScreen(trail: trail()));

    expect(find.text(en.reviews), findsOneWidget);
  });

  testWidgets('details take over the summary of the list read', (tester) async {
    await show(
      tester,
      TrailDetailsScreen(trail: trail(count: 0)),
      api: (_) async => reply([review(1, rating: 4)]),
      then: () async {
        await tester.tap(find.text(en.reviews_none));
        await settle(tester);
        await tester.tap(find.byType(BackButton));
        await settle(tester);

        expect(find.text('4.0 · ${en.review_count(1)}'), findsOneWidget);
      },
    );
  });

  testWidgets('details are up to date on return from a screen above', (
    tester,
  ) async {
    final reviewed = trail(count: 0);

    await show(
      tester,
      TrailDetailsScreen(trail: reviewed),
      then: () async {
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.push(MaterialPageRoute(builder: (_) => const Scaffold()));
        await settle(tester);
        // As the completion screen does, which replaces the map.
        TrailHelper.addRating(reviewed, 5);
        navigator.pushReplacement(
          MaterialPageRoute(builder: (_) => const Scaffold()),
        );
        await settle(tester);
        navigator.pop();
        await settle(tester);

        expect(find.text('5.0 · ${en.review_count(1)}'), findsOneWidget);
      },
    );
  });

  testWidgets('lists the average, then the user\'s review and the others', (
    tester,
  ) async {
    await show(
      tester,
      TrailReviewsScreen(trail: trail(average: 2, count: 1)),
      api: (_) async => reply([
        review(2, author: 'maria', rating: 5, comment: 'Falésias incríveis'),
        review(1, author: 'me', rating: 4, comment: 'Muddy', own: true),
      ]),
    );

    expect(find.text('4.5'), findsOneWidget);
    expect(find.text(en.reviews_average(en.review_count(2))), findsOneWidget);
    expect(find.text(en.review_yours), findsOneWidget);
    expect(find.text('maria'), findsOneWidget);
    expect(find.text('me'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Muddy')).dy,
      lessThan(tester.getTopLeft(find.text('Falésias incríveis')).dy),
    );
  });

  for (final (language, name) in [('en', 'Hiker'), ('pt', 'Caminhante')]) {
    testWidgets('a hidden author is named in $language', (tester) async {
      await show(
        tester,
        TrailReviewsScreen(trail: trail()),
        language: language,
        api: (_) async => reply([
          {...review(1, author: 'Hidden'), 'author_hidden': true},
        ]),
      );

      expect(find.text(name), findsOneWidget);
      expect(find.text('Hidden'), findsNothing);
    });
  }

  testWidgets('a cut off list keeps the average of the trail', (tester) async {
    await show(
      tester,
      TrailReviewsScreen(trail: trail(average: 3.2, count: 250)),
      api: (_) async => reply([for (var i = 0; i < 100; i++) review(i)]),
    );

    expect(find.text('3.2'), findsOneWidget);
    expect(find.text(en.reviews_average(en.review_count(250))), findsOneWidget);
  });

  for (final (situation, api, message) in [
    ('offline', unreachable, pt.reviews_offline),
    (
      'failing',
      (http.Request _) async => http.Response('', 500),
      pt.reviews_error,
    ),
  ]) {
    testWidgets('a $situation reading can be tried again', (tester) async {
      var failing = true;

      await show(
        tester,
        TrailReviewsScreen(trail: trail()),
        language: 'pt',
        api: (request) => failing ? api(request) : Future.value(reply([])),
        then: () async {
          expect(find.text(message), findsOneWidget);
          failing = false;
          await tester.tap(find.text(pt.retry));
          await settle(tester);

          expect(find.text(pt.reviews_empty_body), findsOneWidget);
        },
      );
    });
  }

  for (final language in ['en', 'pt']) {
    testWidgets('both screens fit a small screen with large text ($language)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await show(
        tester,
        TrailDetailsScreen(trail: trail(average: 4.5, count: 128)),
        language: language,
      );
      expect(tester.takeException(), isNull);

      await show(
        tester,
        TrailReviewsScreen(trail: trail()),
        language: language,
        api: (_) async => reply([
          review(1, own: true),
          review(2, author: 'a' * 60, comment: 'Long ' * 100),
        ]),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
