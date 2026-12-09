import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/services/api_client.dart';

/// Every zone.
Future<http.Response> fetchZones() => http.get(apiUri('/zones/'));

/// The zones the signed-in user has unlocked.
Future<http.Response> fetchUserZones() async =>
    http.get(apiUri('/user/zones/'), headers: await bearerHeaders());
