import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/models/achievements.dart';
import 'package:walk_algarve_app/views/screens/achievements/achievements_screen.dart';
import 'package:walk_algarve_app/views/screens/achievements/components/badge_celebration.dart';
import 'package:walk_algarve_app/views/screens/points_history/points_history_screen.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';

import 'achievements_support.dart';

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

Map<String, dynamic> newUser() {
  final reply = fixture('achievements_response');
  return {
    ...reply,
    'balance': 0,
    'today': {'earned': 0, 'cap': 300},
    'passport': [],
    'badges': [
      for (final b in reply['badges'] as List)
        {...(b as Map), 'unlocked_at': null, 'progress': 0.0},
    ],
  };
}

Future<AchievementsProvider> open(
  WidgetTester tester,
  Handler handler, {
  Locale locale = const Locale('en'),
  Widget screen = const AchievementsScreen(),
}) => http.runWithClient(() async {
  // Tall enough to build the whole list, and a clean tree for a second visit.
  tester.view
    ..physicalSize = const Size(800, 3000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  final provider = await pumpScreen(tester, screen, locale: locale);
  await settle(tester);
  return provider;
}, () => MockClient(handler));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user': '{"id": 7}',
      'auth_token': 'token',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connect(true);
  });

  group('AchievementsScreen', () {
    testWidgets('shows the points, badge progress and passport in English', (
      tester,
    ) async {
      await open(tester, api());

      expect(find.text(en.achievements_screen_title), findsOneWidget);
      expect(find.text(en.points_total(145)), findsOneWidget);
      expect(find.text(en.points_today(45, 300)), findsOneWidget);
      expect(find.text('Distance · Bronze'), findsOneWidget);
      expect(find.text('12.5 / 50 km to silver'), findsOneWidget);
      expect(find.text('Trails · Bronze'), findsOneWidget);
      expect(find.text('2 / 5 to silver'), findsOneWidget);
      expect(find.text('Reporter'), findsOneWidget);
      expect(find.text('0 / 1 confirmed reports'), findsOneWidget);
      expect(find.text('Vicentine Route'), findsOneWidget);
      expect(find.text('Ponta da Piedade'), findsOneWidget);
      expect(find.text(en.achievements_how_title), findsNothing);
      expect(find.textContaining(en.achievements_rewards_note), findsOneWidget);
      expect(find.textContaining(en.points_see_history), findsOneWidget);
    });

    testWidgets('opens the points history from the points card', (
      tester,
    ) async {
      await open(tester, api());

      await http.runWithClient(() async {
        await tester.tap(find.textContaining(en.points_see_history));
        await settle(tester);
      }, () => MockClient(api()));

      expect(find.byType(PointsHistoryScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text(en.points_total(145)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows the same in Portuguese', (tester) async {
      await open(tester, api(), locale: const Locale('pt'));

      expect(find.text('Conquistas'), findsOneWidget);
      expect(find.text('145 pontos'), findsOneWidget);
      expect(find.text(pt.points_today(45, 300)), findsOneWidget);
      expect(find.text('Distância · Bronze'), findsOneWidget);
      expect(find.text('12,5 / 50 km para prata'), findsOneWidget);
      expect(find.text('0 / 1 relatos confirmados'), findsOneWidget);
      expect(find.text('Rota Vicentina'), findsOneWidget);
      expect(find.textContaining(pt.achievements_rewards_note), findsOneWidget);
    });

    testWidgets('says every level is unlocked when a track is complete', (
      tester,
    ) async {
      var reply = fixture('achievements_response');
      for (final tier in ['silver', 'gold']) {
        reply = withUnlocked(reply, 'distance', tier);
      }
      await open(tester, api(achievements: reply));

      expect(find.text(en.badge_all_unlocked), findsOneWidget);
      expect(find.text('Distance · Gold'), findsOneWidget);
    });

    testWidgets('explains how to earn points to a new user', (tester) async {
      await open(tester, api(achievements: newUser()));

      expect(find.text(en.points_total(0)), findsOneWidget);
      expect(find.text(en.achievements_how_title), findsOneWidget);
      expect(find.text(en.achievements_how_body(300)), findsOneWidget);
      expect(find.text(en.passport_empty), findsOneWidget);
      expect(find.text('Distance'), findsOneWidget);
    });

    testWidgets('explains it in Portuguese too', (tester) async {
      await open(
        tester,
        api(achievements: newUser()),
        locale: const Locale('pt'),
      );

      expect(find.text(pt.achievements_how_body(300)), findsOneWidget);
      expect(find.text(pt.passport_empty), findsOneWidget);
    });

    testWidgets('shows the saved values with a note when offline', (
      tester,
    ) async {
      await open(tester, api());
      connect(false);
      await open(tester, api());

      expect(find.byType(OfflineBannerWidget), findsOneWidget);
      expect(find.text(en.offline_saved_data), findsOneWidget);
      expect(find.text(en.points_total(145)), findsOneWidget);
    });

    testWidgets('says nothing is saved when offline on the first visit', (
      tester,
    ) async {
      connect(false);
      await open(tester, api());

      expect(find.text(en.achievements_offline_empty), findsOneWidget);
    });

    testWidgets('offers a retry after a failure, which reads again', (
      tester,
    ) async {
      var healthy = false;
      await http.runWithClient(() async {
        await pumpScreen(tester, const AchievementsScreen());
        await settle(tester);
        expect(find.text(en.achievements_error), findsOneWidget);

        healthy = true;
        await tester.tap(find.text(en.retry));
        await settle(tester);
      }, () => MockClient((r) => (healthy ? api() : api(status: 500))(r)));

      expect(find.text(en.points_total(145)), findsOneWidget);
    });

    testWidgets('shows the session message when the session has ended', (
      tester,
    ) async {
      await open(tester, api(status: 401));

      expect(find.text(en.session_expired), findsOneWidget);
      expect(find.text(en.retry), findsNothing);
    });

    testWidgets('shows a retryable failure on 403 without saved data', (
      tester,
    ) async {
      await open(tester, api(status: 403));

      expect(find.text(en.session_expired), findsNothing);
      expect(find.text(en.achievements_error), findsOneWidget);
      expect(find.text(en.retry), findsOneWidget);
    });

    testWidgets('keeps the saved values with a note on 403', (tester) async {
      await open(tester, api());
      await open(tester, api(status: 403));

      expect(find.text(en.session_expired), findsNothing);
      expect(find.text(en.achievements_refresh_failed), findsOneWidget);
      expect(find.text(en.points_total(145)), findsOneWidget);
    });

    testWidgets('shows a note and the saved values when a reload fails', (
      tester,
    ) async {
      await open(tester, api());
      await open(tester, api(status: 500));

      expect(find.text(en.achievements_refresh_failed), findsOneWidget);
      expect(find.text(en.points_total(145)), findsOneWidget);
    });
  });

  group('badge celebration', () {
    testWidgets('does not celebrate badges already held on the first visit', (
      tester,
    ) async {
      await open(tester, api());

      expect(find.text(en.badge_celebration_title), findsNothing);
    });

    for (final (locale, t) in [
      (const Locale('en'), en),
      (const Locale('pt'), pt),
    ]) {
      testWidgets('celebrates a new unlock once in ${locale.languageCode}', (
        tester,
      ) async {
        var current = api();
        await http.runWithClient(() async {
          final provider = await pumpScreen(
            tester,
            const AchievementsScreen(),
            locale: locale,
          );
          await settle(tester);
          expect(find.text(t.badge_celebration_title), findsNothing);

          current = api(
            achievements: withUnlocked(
              fixture('achievements_response'),
              'trails',
              'silver',
            ),
          );
          await tester.runAsync(provider.refresh);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text(t.badge_celebration_title), findsOneWidget);
          expect(find.byType(BadgeCelebration), findsOneWidget);
          expect(
            find.text(
              t.badge_celebration_line(
                t.badge_track_trails,
                t.badge_tier_silver,
                t.badge_achievement_trails(5),
              ),
            ),
            findsOneWidget,
          );

          await tester.tap(find.text(t.badge_celebration_view));
          await settle(tester);
          expect(find.text(t.badge_celebration_title), findsNothing);
          expect(provider.pending, isEmpty);

          await tester.runAsync(provider.refresh);
          await settle(tester);
          expect(find.text(t.badge_celebration_title), findsNothing);
        }, () => MockClient((r) => current(r)));
      });
    }

    testWidgets('celebrates several unlocks one after the other', (
      tester,
    ) async {
      var current = api();
      await http.runWithClient(() async {
        final provider = await pumpScreen(tester, const AchievementsScreen());
        await settle(tester);

        var reply = withUnlocked(
          fixture('achievements_response'),
          'trails',
          'silver',
        );
        reply = withUnlocked(reply, 'reports', 'bronze');
        current = api(achievements: reply);
        await tester.runAsync(provider.refresh);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(en.badge_celebration_title), findsOneWidget);

        await tester.tap(find.text(en.badge_celebration_view));
        await settle(tester);
        expect(find.text(en.badge_celebration_title), findsOneWidget);

        await tester.tap(find.text(en.badge_celebration_view));
        await settle(tester);
        expect(find.text(en.badge_celebration_title), findsNothing);
        expect(provider.pending, isEmpty);
      }, () => MockClient((r) => current(r)));
    });

    testWidgets('celebrates a badge unlocked since the last visit on opening', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user': '{"id": 7}',
        'auth_token': 'token',
        'seen_badges_7': ['distance:bronze', 'trails:bronze'],
      });
      await open(
        tester,
        api(
          achievements: withUnlocked(
            fixture('achievements_response'),
            'trails',
            'silver',
          ),
        ),
      );

      expect(find.text(en.badge_celebration_title), findsOneWidget);
    });
  });

  group('BadgeCelebration page', () {
    final badge = BadgeStatus(
      track: BadgeTrack.distance,
      tier: BadgeTier.bronze,
      goal: 10,
      progress: 10,
      unlockedAt: DateTime.utc(2026, 3, 1),
    );

    Future<void> pump(
      WidgetTester tester,
      Locale locale, {
      VoidCallback? onView,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BadgeCelebration(badge: badge, onViewAchievements: onView),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('names the badge and what earned it in English', (
      tester,
    ) async {
      await pump(tester, const Locale('en'));

      expect(find.text('Badge unlocked'), findsOneWidget);
      expect(find.text('Distance · Bronze: walked 10 km.'), findsOneWidget);
      expect(find.text('See achievements'), findsOneWidget);
    });

    testWidgets('names the badge and what earned it in Portuguese', (
      tester,
    ) async {
      await pump(tester, const Locale('pt'));

      expect(find.text('Medalha desbloqueada'), findsOneWidget);
      expect(find.text('Distância · Bronze: caminhou 10 km.'), findsOneWidget);
      expect(find.text('Ver conquistas'), findsOneWidget);
    });

    testWidgets('opens the achievements when the caller says how', (
      tester,
    ) async {
      var opened = false;
      await pump(tester, const Locale('en'), onView: () => opened = true);

      await tester.tap(find.text('See achievements'));

      expect(opened, isTrue);
    });
  });

  group('PointsHistoryScreen', () {
    Map<String, dynamic> olderPage() => {
      'results': [
        {
          'id': 5,
          'kind': 'poi_first_visit',
          'points': 10,
          'earned_at': '2026-02-01T10:00:00Z',
          'trail_id': 1,
          'trail_name': 'Older trail',
        },
      ],
      'next_before': null,
    };

    testWidgets('lists the entries with their kind, trail and points', (
      tester,
    ) async {
      await open(tester, api(), screen: const PointsHistoryScreen());

      expect(find.text(en.points_kind_trail_completion), findsOneWidget);
      expect(find.text(en.points_kind_poi_first_visit), findsOneWidget);
      expect(find.text(en.points_kind_report_confirmed), findsOneWidget);
      expect(find.text(en.points_amount(100)), findsOneWidget);
      expect(find.text(en.points_screen_title), findsOneWidget);
      expect(find.text(en.points_footer_note), findsOneWidget);
      expect(find.textContaining('Ponta da Piedade'), findsNWidgets(2));
    });

    testWidgets('lists them in Portuguese', (tester) async {
      await open(
        tester,
        api(),
        locale: const Locale('pt'),
        screen: const PointsHistoryScreen(),
      );

      expect(find.text(pt.points_kind_trail_completion), findsOneWidget);
      expect(find.text(pt.points_load_more), findsOneWidget);
    });

    testWidgets('loads the next page from the cursor and then stops', (
      tester,
    ) async {
      final requests = <http.Request>[];
      await open(
        tester,
        api(
          requests: requests,
          pages: {null: fixture('points_response'), 12: olderPage()},
        ),
        screen: const PointsHistoryScreen(),
      );

      await http.runWithClient(() async {
        await tester.tap(find.text(en.points_load_more));
        await settle(tester);
      }, () => MockClient(api(requests: requests, pages: {12: olderPage()})));

      expect(
        find.text('Older trail · ${_date('2026-02-01T10:00:00Z')}'),
        findsOneWidget,
      );
      expect(find.text(en.points_load_more), findsNothing);
      expect(requests.last.url.queryParameters['before'], '12');
    });

    testWidgets('keeps the entries and says so when more fail to load', (
      tester,
    ) async {
      await open(tester, api(), screen: const PointsHistoryScreen());

      await http.runWithClient(() async {
        await tester.tap(find.text(en.points_load_more));
        await settle(tester);
      }, () => MockClient(api(status: 500)));

      expect(find.text(en.points_load_more_failed), findsOneWidget);
      expect(find.text(en.points_load_more), findsOneWidget);
      expect(find.text(en.points_kind_trail_completion), findsOneWidget);
    });

    testWidgets('shows an empty state for a user without points', (
      tester,
    ) async {
      await open(
        tester,
        api(
          pages: {
            null: {'results': [], 'next_before': null},
          },
        ),
        screen: const PointsHistoryScreen(),
      );

      expect(find.text(en.points_history_empty), findsOneWidget);
      expect(find.text(en.points_load_more), findsNothing);
    });

    testWidgets('shows the saved first page with a note when offline', (
      tester,
    ) async {
      await open(tester, api(), screen: const PointsHistoryScreen());
      connect(false);
      await open(tester, api(), screen: const PointsHistoryScreen());

      expect(find.text(en.offline_saved_data), findsOneWidget);
      expect(find.text(en.points_kind_trail_completion), findsOneWidget);
    });

    testWidgets('says nothing is saved when offline on the first visit', (
      tester,
    ) async {
      connect(false);
      await open(tester, api(), screen: const PointsHistoryScreen());

      expect(find.text(en.points_history_offline_empty), findsOneWidget);
    });

    testWidgets('shows an error with a retry when the API fails', (
      tester,
    ) async {
      await open(tester, api(status: 500), screen: const PointsHistoryScreen());

      expect(find.text(en.points_history_error), findsOneWidget);
      expect(find.text(en.retry), findsOneWidget);
    });
  });

  group('profile', () {
    testWidgets('opens the passport and points screen from the profile', (
      tester,
    ) async {
      await open(
        tester,
        (request) async => request.url.path.endsWith('/user/achievements/')
            ? api()(request)
            : http.Response('[]', 200),
        screen: const ProfileScreen(),
      );

      await tester.ensureVisible(find.text(en.achievements_title));
      await tester.tap(find.text(en.achievements_title));
      await http.runWithClient(() => settle(tester), () => MockClient(api()));

      expect(find.byType(AchievementsScreen), findsOneWidget);
    });
  });
}

String _date(String iso) =>
    DateFormat.yMMMd('en').format(DateTime.parse(iso).toLocal());
