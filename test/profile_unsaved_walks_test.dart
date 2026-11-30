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
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

Map<String, dynamic> queued({String id = 'a', bool refused = true}) => {
  'trail': 6,
  'client_uuid': id,
  'user_id': 7,
  'visited_at': '2026-07-01T10:00:00.000Z',
  'ended_at': '2026-07-01T10:30:00.000Z',
  'duration_actual_min': 30,
  'distance_actual_km': 2.34,
  'pois_visited': <int>[],
  'completed': false,
  if (refused) 'refused': true,
};

Future<List<dynamic>> queue() async {
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString('pending_walks')!);
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await settle(tester);
}

/// Opens Profile with [walks] queued. Returns the walks the API was sent.
Future<List<http.Request>> open(
  WidgetTester tester, {
  required List<Map<String, dynamic>> walks,
  Future<void> Function()? act,
  bool online = true,
  Locale locale = const Locale('en'),
}) async {
  SharedPreferences.setMockInitialValues({
    'auth_token': 'token',
    'user': '{"id": 7, "username": "hiker", "email": "h@example.com"}',
    'pending_walks': jsonEncode(walks),
  });
  final sent = <http.Request>[];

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
            home: const ProfileScreen(visible: true),
          ),
        ),
      );
      await settle(tester);
      await act?.call();
    },
    () => MockClient((request) async {
      if (!online) throw http.ClientException('offline');
      if (request.method == 'GET') return http.Response('[]', 200);
      sent.add(request);
      final body = jsonDecode(request.body);
      return http.Response(
        jsonEncode({'id': 31, 'client_uuid': body['client_uuid']}),
        201,
      );
    }),
  );
  return sent;
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  setUp(() => dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api'));

  testWidgets('shows a refused walk with its date and distance', (
    tester,
  ) async {
    await open(tester, walks: [queued()]);

    expect(find.text(en.unsaved_walk_title), findsOneWidget);
    expect(find.textContaining('Jul 1'), findsOneWidget);
    expect(find.textContaining('2.3 km'), findsOneWidget);
  });

  testWidgets('says nothing about a walk still waiting to be sent', (
    tester,
  ) async {
    await open(tester, walks: [queued(refused: false)], online: false);

    expect(find.text(en.unsaved_walk_title), findsNothing);
  });

  testWidgets('retrying saves the walk once and removes the notice', (
    tester,
  ) async {
    final sent = await open(
      tester,
      walks: [queued()],
      act: () => tap(tester, en.retry),
    );

    expect(sent, hasLength(1));
    expect(find.text(en.unsaved_walk_title), findsNothing);
    expect(find.text(en.walk_saved), findsOneWidget);
    expect(await queue(), isEmpty);
  });

  testWidgets('retrying offline keeps the walk to send later, in Portuguese', (
    tester,
  ) async {
    await open(
      tester,
      walks: [queued()],
      online: false,
      locale: const Locale('pt'),
      act: () => tap(tester, pt.retry),
    );

    expect(find.text(pt.walk_waiting), findsOneWidget);
    expect(find.text(pt.unsaved_walk_title), findsNothing);
    expect(await queue(), hasLength(1));
  });

  testWidgets('discarding asks first', (tester) async {
    await open(
      tester,
      walks: [queued()],
      act: () async {
        await tap(tester, en.discard);
        expect(find.text(en.discard_walk_title), findsOneWidget);
        await tap(tester, en.cancel);
      },
    );

    expect(find.text(en.unsaved_walk_title), findsOneWidget);
    expect(await queue(), hasLength(1));
  });

  testWidgets('confirming the discard deletes the walk', (tester) async {
    final sent = await open(
      tester,
      walks: [queued()],
      act: () async {
        await tap(tester, en.discard);
        await tester.tap(find.widgetWithText(FilledButton, en.discard));
        await settle(tester);
      },
    );

    expect(sent, isEmpty);
    expect(find.text(en.unsaved_walk_title), findsNothing);
    expect(await queue(), isEmpty);
  });

  testWidgets('shows a walk refused while Profile is open', (tester) async {
    await open(
      tester,
      walks: [],
      act: () async {
        final store = WalkStore(refreshToken: () async => false);
        await http.runWithClient(() async {
          await store.add(
            Walk(
              trailId: 6,
              startedAt: DateTime(2026, 7, 1, 11),
              endedAt: DateTime(2026, 7, 1, 12),
              distanceKm: 1,
              visitedPoiIds: [],
              completed: false,
            ),
          );
          await store.sync();
        }, () => MockClient((_) async => http.Response('{}', 400)));
        await settle(tester);
      },
    );

    expect(find.text(en.unsaved_walk_title), findsOneWidget);
  });
}
