import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How long a request to the API may take before it is given up on.
const apiTimeout = Duration(seconds: 15);

/// The full URL of an API [path] such as `/trails/`.
Uri apiUri(String path) => Uri.parse('${dotenv.env['API_BASE_URL']!}$path');

/// JSON headers, signed in when a token is stored.
Future<Map<String, String>> authHeaders() async {
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('auth_token')?.replaceAll('"', '').trim() ?? '';
  return {
    'Content-Type': 'application/json',
    if (token.isNotEmpty) 'Authorization': 'Bearer $token',
  };
}
