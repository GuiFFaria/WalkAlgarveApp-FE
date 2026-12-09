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
import 'package:walk_algarve_app/views/components/trail_card/trail_card_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/helpers/condition_store.dart';
import 'package:walk_algarve_app/views/helpers/trail_helper.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/report_condition_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_conditions/trail_conditions_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_details/trail_details_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'fake_reviews_api.dart' show reply, unreachable;

final en = lookupAppLocalizations(const Locale('en'));
final pt = lookupAppLocalizations(const Locale('pt'));

Map<String, dynamic> trail([String? problem]) => {
  'id': 6,
  'properties': <String, dynamic>{
    'name': 'Seven Valleys',
    'thumbnail_url': '',
    'active_condition': problem == null ? null : {'id': 1, 'tag': problem},
  },
};

Map<String, dynamic> report(
  int id, {
  String tag = 'obstacle',
  bool own = false,
  String? vote,
  bool flagged = false,
  int stillThere = 0,
}) => {
  'id': id,
  'tag': tag,
  'note': 'Fallen tree $id',
  'author': 'maria',
  'created_at': DateTime.now().toIso8601String(),
  'is_own': own,
  'still_there_count': stillThere,
  'resolved_count': 0,
  'my_vote': vote,
  'flagged': flagged,
};

class FakeApi {
  FakeApi([List<Map<String, dynamic>>? reports]) : reports = reports ?? [];

  final List<Map<String, dynamic>> reports;
  final posts = <http.Request>[];

  /// Replied to every POST when set.
  http.Response? refusal;

  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'GET') return reply(reports);
    posts.add(request);
    if (refusal != null) return refusal!;
    final path = request.url.path;
    final body = jsonDecode(request.body) as Map;
    if (path.endsWith('/vote/')) {
      reports.first['my_vote'] = body['answer'];
    } else if (path.endsWith('/flag/')) {
      reports.first['flagged'] = true;
    } else {
      reports.insert(0, report(99, tag: body['tag'], own: true));
    }
    return reply(reports.first, 201);
  }
}

void connectivity(String result) {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [result],
      );
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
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
}, () => MockClient(api ?? FakeApi().handle));

ConditionStore store() => ConditionStore(refreshToken: () async => false);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'user': '{"id": 7}'});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    connectivity('wifi');
  });

  group('ConditionStore', () {
    Future<T> against<T>(
      Future<http.Response> Function(http.Request) api,
      Future<T> Function() body,
    ) => http.runWithClient(body, () => MockClient(api));

    test('keeps the reports for when there is no connection', () async {
      await against(FakeApi([report(1)]).handle, () => store().load(6));

      final result = await against(unreachable, () => store().load(6));

      expect(result.status, ConditionsStatus.offline);
      expect(result.reports!.single.note, 'Fallen tree 1');
    });

    test('has nothing to show offline for a trail never read', () async {
      final result = await against(unreachable, () => store().load(6));

      expect(result.reports, isNull);
    });

    test('forgets the saved reports with the account', () async {
      await against(FakeApi([report(1)]).handle, () => store().load(6));

      await ConditionStore.clear();

      final result = await against(unreachable, () => store().load(6));
      expect(result.reports, isNull);
    });

    test('reads an unknown tag as a problem', () {
      final read = ConditionReport.fromJson(report(1, tag: 'flooded'));

      expect(read.tag, ConditionTag.other);
    });

    for (final (status, code, outcome) in [
      (401, null, ConditionOutcome.signedOut),
      (403, 'no_recent_walk', ConditionOutcome.noRecentWalk),
      (403, 'report_flagged', ConditionOutcome.reportFlagged),
      (403, 'own_report', ConditionOutcome.ownReport),
      (404, null, ConditionOutcome.gone),
      (409, 'already_voted', ConditionOutcome.alreadyVoted),
      (409, 'already_flagged', ConditionOutcome.alreadyFlagged),
      (429, null, ConditionOutcome.rateLimited),
      (500, null, ConditionOutcome.failed),
      (201, null, ConditionOutcome.failed),
    ]) {
      test('reads a $status $code reply as ${outcome.name}', () async {
        final result = await against(
          (_) async => reply({'code': ?code}, status),
          () => store().flag(1),
        );

        expect(result, outcome);
      });
    }

    test('reads the reports of a trail without a session', () async {
      SharedPreferences.setMockInitialValues({
        'auth_token': 'ended',
        'user': '{"id": 7}',
      });
      final api = FakeApi([report(1)]);

      final result = await against(
        (request) async => request.headers.containsKey('Authorization')
            ? reply({'detail': 'expired'}, 401)
            : api.handle(request),
        () => store().load(6),
      );

      expect(result.status, ConditionsStatus.loaded);
      expect(result.reports!.single.id, 1);
    });

    for (final (stillThere, answer) in [
      (true, 'still_there'),
      (false, 'resolved'),
    ]) {
      test('sends the answer $answer to the report', () async {
        final api = FakeApi([report(4)]);

        final result = await against(
          api.handle,
          () => store().vote(4, stillThere: stillThere),
        );

        expect(result, ConditionOutcome.done);
        expect(api.posts.single.url.path, endsWith('/conditions/4/vote/'));
        expect(jsonDecode(api.posts.single.body), {'answer': answer});
      });
    }

    test('sends the walks waiting before the report', () async {
      final posted = <String>[];
      Future<http.Response> api(http.Request request) async {
        posted.add(request.url.path);
        return request.url.path.endsWith('/history/')
            ? reply({'id': 31}, 201)
            : reply({'id': 99}, 201);
      }

      await against(api, () async {
        await WalkStore(refreshToken: () async => false).add(
          Walk(
            trailId: 6,
            startedAt: DateTime(2026, 7, 1, 11),
            endedAt: DateTime(2026, 7, 1, 12),
            distanceKm: 5,
            visitedPoiIds: [],
            completed: true,
          ),
        );
        await store().publish(6, tag: ConditionTag.muddy, note: '');
      });

      expect(posted, hasLength(2));
      expect(posted.first, endsWith('/history/'));
      expect(posted.last, endsWith('/conditions/'));
    });

    test('sends nothing without a connection', () async {
      connectivity('none');
      final api = FakeApi();

      final result = await against(
        api.handle,
        () => store().publish(6, tag: ConditionTag.muddy, note: ''),
      );

      expect(result, ConditionOutcome.offline);
      expect(api.posts, isEmpty);
    });
  });

  test('a good report does not count as the active problem', () {
    final subject = trail('muddy');

    TrailHelper.setActiveCondition(subject, [
      ConditionReport.fromJson(report(1, tag: 'good')),
    ]);

    expect(TrailHelper.activeCondition(subject), isNull);
  });

  for (final (language, t) in [('en', en), ('pt', pt)]) {
    testWidgets('details show the latest report ($language)', (tester) async {
      await show(
        tester,
        TrailDetailsScreen(trail: trail()),
        language: language,
        api: FakeApi([report(1, stillThere: 3), report(2)]).handle,
      );

      expect(find.text('Fallen tree 1'), findsOneWidget);
      expect(find.text('Fallen tree 2'), findsNothing);
      expect(find.textContaining(t.condition_confirmations(3)), findsOneWidget);
      expect(find.textContaining(t.condition_see_all(2)), findsOneWidget);
    });

    testWidgets('a card warns of a problem ($language)', (tester) async {
      await show(
        tester,
        Scaffold(body: TrailCardWidget(trail('muddy'))),
        language: language,
      );

      expect(find.text(t.condition_muddy), findsOneWidget);
    });
  }

  testWidgets('a card without a problem has no warning', (tester) async {
    await show(tester, Scaffold(body: TrailCardWidget(trail())));

    expect(find.byIcon(Icons.warning_amber), findsNothing);
  });

  testWidgets('an answer updates the list in place', (tester) async {
    final api = FakeApi([report(1)]);

    await show(
      tester,
      TrailConditionsScreen(trail: trail()),
      api: api.handle,
      then: () async {
        await tap(tester, find.text(en.condition_resolved));

        expect(jsonDecode(api.posts.single.body), {'answer': 'resolved'});
        final chip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, en.condition_resolved),
        );
        expect(chip.selected, isTrue);
        expect(find.text(en.condition_answer_sent), findsOneWidget);
      },
    );
  });

  testWidgets('flagging asks first, then marks the report', (tester) async {
    final api = FakeApi([report(1)]);

    await show(
      tester,
      TrailConditionsScreen(trail: trail()),
      api: api.handle,
      then: () async {
        await tap(tester, find.text(en.condition_flag));
        expect(api.posts, isEmpty);

        await tap(tester, find.text(en.condition_flag_action));

        expect(api.posts.single.url.path, endsWith('/conditions/1/flag/'));
        expect(find.text(en.condition_flagged), findsOneWidget);
      },
    );
  });

  testWidgets('your own report cannot be answered or flagged', (tester) async {
    await show(
      tester,
      TrailConditionsScreen(trail: trail()),
      api: FakeApi([report(1, own: true)]).handle,
    );

    expect(find.textContaining(en.condition_yours), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text(en.condition_flag), findsNothing);
  });

  testWidgets('saved reports are shown offline, without actions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'cached_conditions_6': jsonEncode([report(1)]),
    });
    connectivity('none');

    await show(tester, TrailConditionsScreen(trail: trail()));

    expect(find.text('Fallen tree 1'), findsOneWidget);
    expect(find.text(en.condition_offline), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, en.condition_resolved),
    );
    expect(chip.onSelected, isNull);
  });

  testWidgets('a published report is seen at once', (tester) async {
    final api = FakeApi();
    final subject = trail();

    await show(
      tester,
      TrailDetailsScreen(trail: subject),
      api: api.handle,
      then: () async {
        await tap(tester, find.text(en.condition_report));
        await tap(tester, find.text(en.condition_muddy));
        await tap(tester, find.text(en.condition_publish));

        expect(find.byType(ReportConditionScreen), findsNothing);
        expect(find.text('Fallen tree 99'), findsOneWidget);
        expect(TrailHelper.activeCondition(subject), ConditionTag.muddy);
      },
    );
  });

  for (final (language, t) in [('en', en), ('pt', pt)]) {
    for (final (status, code, message) in [
      (403, 'no_recent_walk', t.condition_no_recent_walk),
      (429, null, t.rate_limited),
      (404, null, t.condition_gone),
    ]) {
      testWidgets('a $status refusal says why and keeps what was typed '
          '($language)', (tester) async {
        final api = FakeApi()..refusal = reply({'code': ?code}, status);

        await show(
          tester,
          ReportConditionScreen(trail: trail()),
          language: language,
          api: api.handle,
          then: () async {
            await tap(tester, find.text(t.condition_obstacle));
            await tester.enterText(find.byType(TextField), 'Rocks on the path');
            await tap(tester, find.text(t.condition_publish));

            expect(find.text(message), findsOneWidget);
            expect(find.text('Rocks on the path'), findsOneWidget);
          },
        );
      });
    }

    testWidgets('the list shows the reports ($language)', (tester) async {
      await show(
        tester,
        TrailConditionsScreen(trail: trail()),
        language: language,
        api: FakeApi([report(1, stillThere: 2), report(2, own: true)]).handle,
      );

      expect(find.text('Fallen tree 1'), findsOneWidget);
      expect(find.text('Fallen tree 2'), findsOneWidget);
      expect(find.text(t.condition_still_there), findsOneWidget);
      expect(find.text(t.condition_resolved), findsOneWidget);
    });
  }

  testWidgets('a note is cut at the limit', (tester) async {
    await show(
      tester,
      ReportConditionScreen(trail: trail()),
      then: () async {
        await tester.enterText(
          find.byType(TextField),
          'a' * (ConditionStore.maxNoteLength + 50),
        );
        await tester.pump();

        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.controller!.text.length, ConditionStore.maxNoteLength);
      },
    );
  });
}
