import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/services/api_client.dart';

/// The trails of [zoneId], with favorites when signed in.
Future<http.Response> fetchTrailsOfZone(Object? zoneId) async =>
    http.get(apiUri('/trails/?zone=$zoneId'), headers: await bearerHeaders());
