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
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

import 'stat_finders.dart';

Future<void> open(
  WidgetTester tester, {
  required ValueNotifier<bool> visible,
  required Future<void> Function() act,
  required List<(double, int)> Function() walks,
  bool online = true,
  Locale locale = const Locale('en'),
}) async {
  Future<void> settle() async {
    await tester.pump();
    // Parts of an HTTP reply complete outside the test's fake clock.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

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
            home: ValueListenableBuilder(
              valueListenable: visible,
              builder: (_, shown, __) => ProfileScreen(visible: shown),
            ),
          ),
        ),
      );
      await settle();
      await act();
      await settle();
    },
    () => MockClient((_) async {
      if (!online) throw http.ClientException('offline');
      return http.Response(
        jsonEncode([
          for (final (km, minutes) in walks())
            {
              'distance_actual_km': km,
              'duration_actual_min': minutes,
              'completed': true,
            },
        ]),
        200,
      );
    }),
  );
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'token',
      'user': '{"id": 7, "username": "hiker", "email": "h@example.com"}',
    });
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
  });

  testWidgets('shows the distance and time of the completed walks', (
    tester,
  ) async {
    await open(
      tester,
      visible: ValueNotifier(true),
      walks: () => [(5.5, 250), (6.3, 90)],
      act: () async {},
    );

    expect(find.text(en.total_distance), findsOneWidget);
    expect(find.text('11.8 km'), findsOneWidget);
    expect(find.text(en.total_time), findsOneWidget);
    expect(find.text('5 h 40 min'), findsOneWidget);
  });

  testWidgets('shows dashes when the history was never read', (tester) async {
    await open(
      tester,
      visible: ValueNotifier(true),
      online: false,
      walks: () => [],
      act: () async {},
    );

    for (final label in [
      en.favorites,
      en.completed,
      en.zones,
      en.total_distance,
      en.total_time,
    ]) {
      expect(shownFor(tester, label), '–', reason: label);
    }
  });

  testWidgets('reads the totals again when the tab is opened', (tester) async {
    final visible = ValueNotifier(false);
    var walks = [(1.0, 10)];

    await open(
      tester,
      visible: visible,
      walks: () => walks,
      act: () async {
        expect(find.text('1.0 km'), findsOneWidget);
        walks = [(1.0, 10), (2.0, 20)];
        visible.value = true;
      },
    );

    expect(find.text('3.0 km'), findsOneWidget);
    expect(find.text('30 min'), findsOneWidget);
  });

  for (final language in ['en', 'pt']) {
    testWidgets('long totals fit a small screen with large text ($language)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final translations = lookupAppLocalizations(Locale(language));

      await open(
        tester,
        visible: ValueNotifier(true),
        locale: Locale(language),
        walks: () => [(12345.6, 99999)],
        act: () async {},
      );

      expect(find.text(translations.total_time), findsOneWidget);
      expect(find.text('1666 h 39 min'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
