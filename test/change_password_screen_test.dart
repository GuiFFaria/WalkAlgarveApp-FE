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
import 'package:walk_algarve_app/views/screens/profile/profile_screen.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  // Parts of an HTTP reply complete outside the test's fake clock.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

bool isChange(http.Request r) => r.url.path.endsWith('/auth/change-password/');

/// Opens Profile and runs [body] with the API answering through [reply].
/// Returns the change-password requests the API was sent.
Future<List<http.Request>> run(
  WidgetTester tester,
  Future<http.Response> Function(http.Request request) reply,
  Future<void> Function() body, {
  Locale locale = const Locale('en'),
  String connection = 'wifi',
}) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [connection],
      );
  SharedPreferences.setMockInitialValues({
    'auth_token': 'token',
    'refresh_token': 'refresh',
    'user': '{"id": 7, "username": "hiker", "email": "h@example.com"}',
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
      await body();
    },
    () => MockClient((request) async {
      if (isChange(request)) sent.add(request);
      return reply(request);
    }),
  );
  return sent;
}

Future<http.Response> ok(http.Request r) async {
  if (r.method == 'GET') return http.Response('[]', 200);
  if (isChange(r)) return http.Response('{"detail": "Password updated."}', 200);
  return http.Response('{}', 404);
}

Future<void> openForm(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await settle(tester);
}

Future<void> fill(
  WidgetTester tester, {
  String current = '',
  String next = '',
  String confirm = '',
}) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), current);
  await tester.enterText(fields.at(1), next);
  await tester.enterText(fields.at(2), confirm);
}

Future<void> submit(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await settle(tester);
}

Future<void> fillAndSubmit(
  WidgetTester tester,
  AppLocalizations t, {
  String current = 'old-pass',
  String next = 'new-pass-1',
  String? confirm,
}) async {
  await openForm(tester, t.change_password);
  await fill(tester, current: current, next: next, confirm: confirm ?? next);
  await submit(tester, t.change_password);
}

Future<String?> storedToken() async =>
    (await SharedPreferences.getInstance()).getString('auth_token');

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final pt = lookupAppLocalizations(const Locale('pt'));

  setUp(() => dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api'));

  testWidgets('tapping Change password on Profile opens the form', (
    tester,
  ) async {
    await run(tester, ok, () async {
      await openForm(tester, en.change_password);

      expect(find.byType(TextField), findsNWidgets(3));
      expect(find.text(en.current_password_label), findsOneWidget);
      expect(find.text(en.new_password_label), findsOneWidget);
      expect(find.text(en.confirm_password), findsOneWidget);
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .every((f) => f.obscureText),
        isTrue,
      );
    });
  });

  testWidgets('empty fields send nothing and ask to fill them', (tester) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en, current: '', next: '', confirm: '');
      expect(find.text(en.fill_all_fields), findsOneWidget);
    });

    expect(sent, isEmpty);
  });

  testWidgets('one empty field sends nothing', (tester) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en, current: '');
      expect(find.text(en.fill_all_fields), findsOneWidget);
    });

    expect(sent, isEmpty);
  });

  testWidgets('a mismatched confirmation sends nothing', (tester) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en, confirm: 'other-pass-2');
      expect(find.text(en.passwords_no_match), findsOneWidget);
    });

    expect(sent, isEmpty);
  });

  testWidgets('a new password equal to the current one sends nothing', (
    tester,
  ) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en, current: 'same-pass', next: 'same-pass');
      expect(find.text(en.change_password_same_as_current), findsOneWidget);
    });

    expect(sent, isEmpty);
  });

  testWidgets('a valid submit posts the passwords, confirms and returns', (
    tester,
  ) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en);

      expect(find.text(en.change_password_success), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(await storedToken(), 'token');
    });

    expect(sent, hasLength(1));
    final request = sent.single;
    expect(request.method, 'POST');
    expect(request.url.toString(), 'http://api.test/api/auth/change-password/');
    expect(request.headers['Authorization'], 'Bearer token');
    expect(jsonDecode(request.body), {
      'current_password': 'old-pass',
      'new_password': 'new-pass-1',
    });
  });

  testWidgets('the current password is sent exactly as typed', (tester) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en, current: '  old pass ');
    });

    expect(jsonDecode(sent.single.body)['current_password'], '  old pass ');
  });

  testWidgets('the new password is sent trimmed and the current one is not', (
    tester,
  ) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(
        tester,
        en,
        current: ' old pass ',
        next: '  new-pass-1 ',
      );
    });

    expect(jsonDecode(sent.single.body), {
      'current_password': ' old pass ',
      'new_password': 'new-pass-1',
    });
  });

  testWidgets('new and confirm that match only after trimming are accepted', (
    tester,
  ) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(
        tester,
        en,
        next: 'new-pass-1 ',
        confirm: ' new-pass-1',
      );

      expect(find.text(en.passwords_no_match), findsNothing);
      expect(find.text(en.change_password_success), findsOneWidget);
    });

    expect(jsonDecode(sent.single.body)['new_password'], 'new-pass-1');
  });

  testWidgets('a whitespace-only new password sends nothing', (tester) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en, next: '   ', confirm: '   ');

      expect(find.text(en.fill_all_fields), findsOneWidget);
    });

    expect(sent, isEmpty);
  });

  testWidgets(
    'a new password equal to the current one after trimming sends nothing',
    (tester) async {
      final sent = await run(tester, ok, () async {
        await fillAndSubmit(
          tester,
          en,
          current: 'same-pass',
          next: ' same-pass ',
        );

        expect(find.text(en.change_password_same_as_current), findsOneWidget);
      });

      expect(sent, isEmpty);
    },
  );

  testWidgets('a wrong current password is explained and keeps the fields', (
    tester,
  ) async {
    await run(
      tester,
      (r) async =>
          http.Response('{"detail": "Current password is incorrect."}', 400),
      () async {
        await fillAndSubmit(tester, en);

        expect(find.text(en.change_password_wrong_current), findsOneWidget);
        expect(find.text('old-pass'), findsOneWidget);
        expect(find.text(en.change_password_success), findsNothing);
      },
    );
  });

  testWidgets(
    'a same-password rejection from the API is explained in Portuguese',
    (tester) async {
      await run(
        tester,
        (r) async => http.Response(
          '{"detail": "New password must be different from the current password."}',
          400,
        ),
        () async {
          await fillAndSubmit(tester, pt);

          expect(find.text(pt.change_password_same_as_current), findsOneWidget);
        },
        locale: const Locale('pt'),
      );
    },
  );

  testWidgets('a validator message from the API gets the generic error', (
    tester,
  ) async {
    await run(
      tester,
      (r) async =>
          http.Response('{"detail": "This password is too common."}', 400),
      () async {
        await fillAndSubmit(tester, en);

        expect(find.text(en.change_password_failed), findsOneWidget);
        expect(find.textContaining('too common'), findsNothing);
        expect(find.text('new-pass-1'), findsNWidgets(2));
      },
    );
  });

  testWidgets('a body that is not JSON gets the generic error', (tester) async {
    await run(tester, (r) async => http.Response('<html>', 400), () async {
      await fillAndSubmit(tester, en);

      expect(find.text(en.change_password_failed), findsOneWidget);
    });
  });

  for (final status in [403, 429]) {
    testWidgets(
      'a $status rate-limit refusal gets its own message and keeps the session',
      (tester) async {
        await run(tester, (r) async => http.Response('{}', status), () async {
          await fillAndSubmit(tester, en);

          expect(find.text(en.change_password_rate_limited), findsOneWidget);
          expect(find.text(en.change_password_failed), findsNothing);
          expect(find.byType(TextField), findsNWidgets(3));
          expect(find.text('old-pass'), findsOneWidget);
          expect(await storedToken(), 'token');
        });
      },
    );
  }

  testWidgets('the rate-limit message is shown in Portuguese', (tester) async {
    await run(tester, (r) async => http.Response('{}', 403), () async {
      await fillAndSubmit(tester, pt);

      expect(find.text(pt.change_password_rate_limited), findsOneWidget);
    }, locale: const Locale('pt'));
  });

  testWidgets('offline sends nothing, says so and keeps the fields', (
    tester,
  ) async {
    final sent = await run(tester, ok, () async {
      await fillAndSubmit(tester, en);

      expect(find.text(en.change_password_offline), findsOneWidget);
      expect(find.text(en.change_password_failed), findsNothing);
      expect(find.text('old-pass'), findsOneWidget);
      expect(find.text('new-pass-1'), findsNWidgets(2));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(await storedToken(), 'token');
    }, connection: 'none');

    expect(sent, isEmpty);
  });

  testWidgets('the offline message is shown in Portuguese', (tester) async {
    await run(
      tester,
      ok,
      () async {
        await fillAndSubmit(tester, pt);

        expect(find.text(pt.change_password_offline), findsOneWidget);
      },
      locale: const Locale('pt'),
      connection: 'none',
    );
  });

  testWidgets('a network error gets the generic error and keeps the session', (
    tester,
  ) async {
    await run(
      tester,
      (r) async => throw http.ClientException('offline'),
      () async {
        await fillAndSubmit(tester, en);

        expect(find.text(en.change_password_failed), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(3));
        expect(await storedToken(), 'token');
      },
    );
  });

  testWidgets('a timeout gets the generic error and re-enables the button', (
    tester,
  ) async {
    await run(tester, (r) async => throw TimeoutException('slow'), () async {
      await fillAndSubmit(tester, en);

      expect(find.text(en.change_password_failed), findsOneWidget);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNotNull);
    });
  });

  testWidgets('a 401 renews the token and sends the request again', (
    tester,
  ) async {
    final sent = await run(
      tester,
      (r) async {
        if (r.url.path.endsWith('/auth/token/refresh/')) {
          return http.Response('{"access": "fresh"}', 200);
        }
        if (isChange(r)) {
          return r.headers['Authorization'] == 'Bearer fresh'
              ? http.Response('{"detail": "Password updated."}', 200)
              : http.Response('{}', 401);
        }
        return http.Response('[]', 200);
      },
      () async {
        await fillAndSubmit(tester, en);

        expect(find.text(en.change_password_success), findsOneWidget);
      },
    );

    expect(sent.last.headers['Authorization'], 'Bearer fresh');
  });

  testWidgets('a 401 that cannot be renewed says so without signing out', (
    tester,
  ) async {
    await run(
      tester,
      (r) async {
        if (r.url.path.endsWith('/auth/token/refresh/')) {
          return http.Response('{}', 500);
        }
        return isChange(r)
            ? http.Response('{}', 401)
            : http.Response('[]', 200);
      },
      () async {
        await fillAndSubmit(tester, en);

        expect(find.text(en.session_expired), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(3));
        expect(await storedToken(), 'token');
      },
    );
  });

  testWidgets('the button is disabled while the request is in flight', (
    tester,
  ) async {
    final reply = Completer<http.Response>();
    final sent = await run(
      tester,
      (r) => isChange(r) ? reply.future : ok(r),
      () async {
        await openForm(tester, en.change_password);
        await fill(
          tester,
          current: 'old-pass',
          next: 'new-pass-1',
          confirm: 'new-pass-1',
        );
        await tester.tap(find.widgetWithText(FilledButton, en.change_password));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();

        final button = tester.widget<FilledButton>(find.byType(FilledButton));
        expect(button.onPressed, isNull);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        reply.complete(http.Response('{"detail": "Password updated."}', 200));
        await settle(tester);
        expect(find.text(en.change_password_success), findsOneWidget);
      },
    );

    expect(sent, hasLength(1));
  });

  testWidgets('renders its labels in Portuguese', (tester) async {
    await run(tester, ok, () async {
      await openForm(tester, pt.change_password);

      expect(find.text(pt.current_password_label), findsOneWidget);
      expect(find.text(pt.new_password_label), findsOneWidget);
      expect(find.text(pt.confirm_password), findsOneWidget);
    }, locale: const Locale('pt'));
  });
}
