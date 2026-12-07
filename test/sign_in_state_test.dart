import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';

String token(Object payload) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode(payload)))}.signature';

final valid = token({
  'exp':
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
          1000,
});

void main() {
  late AuthProvider auth;
  late int requests;
  late int notified;

  Future<T> withApi<T>(Future<T> Function() action) => http.runWithClient(
        action,
        () => MockClient((_) async {
          requests++;
          return http.Response('{"access": "renewed"}', 200);
        }),
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
    requests = 0;
    notified = 0;
    auth = AuthProvider()..addListener(() => notified++);
  });

  test('with nothing saved the app starts signed out', () async {
    await withApi(auth.loadToken);

    expect(auth.isLoggedIn, isFalse);
    expect(requests, 0);
    expect(notified, 1);
  });

  test('a token still valid is loaded without asking the API', () async {
    SharedPreferences.setMockInitialValues({'auth_token': valid});

    await withApi(auth.loadToken);

    expect(auth.token, valid);
    expect(requests, 0);
  });

  final unreadable = {
    'is not a token': 'a-saved-string-that-is-no-token',
    'does not decode': 'header.%%%%%%%%%%.signature',
    'has no expiry': token({'user_id': 7}),
  };
  unreadable.forEach((problem, saved) {
    test('a saved value that $problem is renewed', () async {
      SharedPreferences.setMockInitialValues({
        'auth_token': saved,
        'refresh_token': 'refresh',
      });

      await withApi(auth.loadToken);

      expect(auth.token, 'renewed');
    });
  });

  test('signing in saves both tokens and tells listeners', () async {
    await auth.setToken('access', refreshToken: 'refresh');

    final prefs = await SharedPreferences.getInstance();
    expect(auth.isLoggedIn, isTrue);
    expect(prefs.getString('auth_token'), 'access');
    expect(prefs.getString('refresh_token'), 'refresh');
    expect(notified, 1);
  });

  test('an empty token does not count as signed in', () async {
    await auth.setToken('');

    expect(auth.isLoggedIn, isFalse);
  });

  test('renewing with no refresh token asks nothing', () async {
    final renewed = await withApi(auth.tryRefreshAccessToken);

    expect(renewed, isFalse);
    expect(requests, 0);
  });
}
