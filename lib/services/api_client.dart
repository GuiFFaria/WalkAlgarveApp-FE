import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How long a request to the API may take before it is given up on.
const apiTimeout = Duration(seconds: 15);

/// The full URL of an API [path] such as `/trails/`.
Uri apiUri(String path) => Uri.parse('${dotenv.env['API_BASE_URL']!}$path');

/// The stored access token without stray quotes, or '' when signed out.
Future<String> _storedToken() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('auth_token')?.replaceAll('"', '').trim() ?? '';
}

/// Just the bearer header, empty when signed out.
Future<Map<String, String>> bearerHeaders() async {
  final token = await _storedToken();
  return {if (token.isNotEmpty) 'Authorization': 'Bearer $token'};
}

/// JSON headers, signed in when a token is stored.
Future<Map<String, String>> authHeaders() async => {
  'Content-Type': 'application/json',
  ...await bearerHeaders(),
};
