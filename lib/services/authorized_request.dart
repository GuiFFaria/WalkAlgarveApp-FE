import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/services/api_client.dart';

/// Sends [request] signed in, once more with a renewed token if the API says
/// 401, since the token lasts an hour.
Future<http.Response> sendAuthorized(
  Future<http.Response> Function(Map<String, String> headers) request,
  Future<bool> Function() refreshToken, {
  Duration timeout = apiTimeout,
}) async {
  Future<http.Response> attempt() async {
    return request(await authHeaders()).timeout(timeout);
  }

  final response = await attempt();
  if (response.statusCode == 401 && await refreshToken()) {
    return attempt();
  }
  return response;
}

/// The id of the signed-in user, if any.
Object? signedInUserId(SharedPreferences prefs) {
  final user = prefs.getString('user');
  return user == null ? null : jsonDecode(user)['id'];
}
