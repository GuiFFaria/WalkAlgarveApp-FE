import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/screens/register/register_screen.dart';
import 'package:walk_algarve_app/views/screens/trails_list/trails_list_screen.dart';

import 'auth_screens_test.dart' show connect, fillRegister, open, submit;

const secrets = [
  'ACCESS-MARK',
  'REFRESH-MARK',
  'hiker@example.com',
  'secret123',
];

const signedIn =
    '{"access": "ACCESS-MARK", "refresh": "REFRESH-MARK", '
    '"user": {"id": 7, "email": "hiker@example.com"}}';

/// A reply cut short, which a parser quotes in its error.
const malformed = '{"access": "ACCESS-MARK", "refresh": "REFRESH-MARK"';

/// Everything [body] writes to the log, through `print` or `debugPrint`.
Future<String> logged(Future<void> Function() body) async {
  final lines = <String>[];
  final original = debugPrint;
  debugPrint = (message, {wrapWidth}) => lines.add('$message');
  try {
    await runZoned(
      body,
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => lines.add(line),
      ),
    );
  } finally {
    debugPrint = original;
  }
  return lines.join('\n');
}

Future<void> answering(
  String reply,
  int status,
  Future<void> Function() body,
) async {
  var requests = 0;
  await http.runWithClient(
    body,
    () => MockClient((_) async {
      requests++;
      return http.Response(reply, status);
    }),
  );
  expect(requests, isPositive, reason: 'nothing was sent');
}

String expiredToken() {
  final payload = base64Url.encode(utf8.encode('{"exp": 1}'));
  return 'ACCESS-MARK.$payload.signature';
}

void expectNoSecrets(String log) {
  for (final secret in [...secrets, expiredToken().substring(0, 15)]) {
    expect(log, isNot(contains(secret)));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
  });

  for (final (name, reply, status) in [
    ('accepted', signedIn, 200),
    ('refused', signedIn, 400),
    ('malformed', malformed, 200),
  ]) {
    testWidgets('an $name sign in logs nothing private', (tester) async {
      connect(tester, online: true);

      final log = await logged(
        () => answering(reply, status, () async {
          await open(tester, const LoginScreen());
          await tester.enterText(
            find.byType(TextField).at(0),
            'hiker@example.com',
          );
          await tester.enterText(find.byType(TextField).at(1), 'secret123');
          await submit(tester);
        }),
      );

      expectNoSecrets(log);
    });
  }

  testWidgets('a registration logs nothing private', (tester) async {
    connect(tester, online: true);

    final log = await logged(
      () => answering(signedIn, 201, () async {
        await open(tester, const RegisterScreen());
        await fillRegister(
          tester,
          password: 'secret123',
          confirmation: 'secret123',
        );
        await submit(tester);
      }),
    );

    expectNoSecrets(log);
  });

  testWidgets('a failed registration is logged by its type only', (
    tester,
  ) async {
    connect(tester, online: true);

    final log = await logged(
      () => http.runWithClient(
        () async {
          await open(tester, const RegisterScreen());
          await fillRegister(
            tester,
            password: 'secret123',
            confirmation: 'secret123',
          );
          await submit(tester);
        },
        () =>
            MockClient((_) async => throw http.ClientException('ACCESS-MARK')),
      ),
    );

    expect(log, contains('Registration failed: ClientException'));
    expectNoSecrets(log);
  });

  testWidgets('an unreadable trail list is not quoted in the log', (
    tester,
  ) async {
    connect(tester, online: true);

    final log = await logged(
      () => answering('<html>ACCESS-MARK</html>', 200, () async {
        await open(
          tester,
          const TrailsListScreen(zone: {'id': 3, 'name': 'Faro'}),
        );
        await tester.pumpAndSettle();
      }),
    );

    expect(log, contains('Trails not read: FormatException'));
    expectNoSecrets(log);
  });

  for (final (name, reply) in [
    ('answered', '{"access": "ACCESS-MARK"}'),
    ('malformed', malformed),
  ]) {
    test('an $name token renewal logs nothing private', () async {
      SharedPreferences.setMockInitialValues({
        'auth_token': expiredToken(),
        'refresh_token': 'REFRESH-MARK',
      });

      final log = await logged(
        () => answering(reply, 200, () => AuthProvider().loadToken()),
      );

      expectNoSecrets(log);
    });
  }

  test('an unreadable stored token is not quoted in the log', () async {
    final payload = base64Url.encode(utf8.encode('ACCESS-MARK'));
    SharedPreferences.setMockInitialValues({
      'auth_token': 'header.$payload.signature',
    });

    final log = await logged(() => AuthProvider().loadToken());

    expectNoSecrets(log);
  });
}
