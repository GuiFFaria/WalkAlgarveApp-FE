import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/services/api_client.dart';
import 'package:walk_algarve_app/services/authorized_request.dart';

const _json = {'Content-Type': 'application/json'};

/// Signs in with [email] and [password].
Future<http.Response> loginRequest(String email, String password) =>
    http.post(
      apiUri('/auth/login/'),
      headers: _json,
      body: jsonEncode({'email': email, 'password': password}),
    );

/// Creates an account.
Future<http.Response> registerRequest(
  String username,
  String email,
  String password,
) => http.post(
  apiUri('/auth/register/'),
  headers: _json,
  body: jsonEncode({
    'username': username,
    'email': email,
    'password': password,
  }),
);

/// Changes the signed-in user's password.
Future<http.Response> changePasswordRequest(
  String current,
  String next,
  Future<bool> Function() refreshToken,
) => sendAuthorized(
  (headers) => http.post(
    apiUri('/auth/change-password/'),
    headers: headers,
    body: jsonEncode({'current_password': current, 'new_password': next}),
  ),
  refreshToken,
);
