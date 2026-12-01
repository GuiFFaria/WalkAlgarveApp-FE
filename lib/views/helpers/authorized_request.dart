import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Sends [request] signed in, once more with a renewed token if the API says
/// 401, since the token lasts an hour.
Future<http.Response> sendAuthorized(
  Future<http.Response> Function(Map<String, String> headers) request,
  Future<bool> Function() refreshToken, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  Future<http.Response> attempt() async {
    final prefs = await SharedPreferences.getInstance();
    final token =
        prefs.getString('auth_token')?.replaceAll('"', '').trim() ?? '';
    return request({
      'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    }).timeout(timeout);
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
