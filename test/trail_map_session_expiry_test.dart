import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/screens/trail_completion/trail_completion_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.dart';

import 'trail_map_history_test.dart' show choose, walkThen;

final en = lookupAppLocalizations(const Locale('en'));

/// Has the API reject the session while [screen] is open.
Future<AuthProvider> expireOn(WidgetTester tester, Type screen) async {
  final auth = tester.element(find.byType(screen)).read<AuthProvider>();
  await auth.setToken('access', refreshToken: 'refresh');
  await http.runWithClient(
    auth.tryRefreshAccessToken,
    () => MockClient((_) async => http.Response('{}', 401)),
  );
  return auth;
}

void main() {
  testWidgets('a walk in progress is saved before the session is signed out', (
    tester,
  ) async {
    late AuthProvider auth;

    final requests = await walkThen(tester, askToFinish: false, (settle) async {
      auth = await expireOn(tester, TrailMapScreen);
      await settle();
      expect(auth.isLoggedIn, isTrue);

      await tester.tap(find.text(en.finish_trail_button));
      await settle();
      await settle();
      await choose(tester, settle, en.finish);
    });

    expect(requests.where((r) => r.method == 'POST'), hasLength(1));
    expect(auth.isLoggedIn, isFalse);
  });

  testWidgets('the completion screen keeps the session until it is left', (
    tester,
  ) async {
    await walkThen(
      tester,
      askToFinish: false,
      walkedTo: const [
        -8.4115, -8.413, -8.4145, -8.416, -8.4175, -8.419, -8.42, //
      ],
      (settle) async {
        // Cancelling a stream completes outside the test's fake clock.
        for (var i = 0; i < 2; i++) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await settle();
        }
        await settle();
        final auth = await expireOn(tester, TrailCompletionScreen);
        await settle();
        expect(auth.isLoggedIn, isTrue);

        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await settle();
        await settle();
        expect(auth.isLoggedIn, isFalse);
      },
    );
  });
}
