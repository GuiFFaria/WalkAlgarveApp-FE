import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/profile_changes.dart';
import 'package:walk_algarve_app/views/helpers/profile_stats.dart';

enum UnlockOutcome { unlocked, sessionExpired, failed }

/// Grants the zone to the signed-in user and adds it to the saved owned zones. A
/// zone already owned counts as unlocked.
Future<UnlockOutcome> unlockZone(
  Object? zoneId, {
  required Future<bool> Function() refreshToken,
}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == null) return UnlockOutcome.sessionExpired;

    final response = await sendAuthorized(
      (headers) => http.post(
        Uri.parse('${dotenv.env['API_BASE_URL']!}/zones/$zoneId/unlock/'),
        headers: headers,
      ),
      refreshToken,
    );

    // The reply is for an account that has since signed out.
    if (signedInUserId(prefs) != userId) return UnlockOutcome.sessionExpired;
    if (response.statusCode == 401) return UnlockOutcome.sessionExpired;
    if ((response.statusCode != 200 && response.statusCode != 201) ||
        jsonDecode(response.body)['owned'] != true) {
      return UnlockOutcome.failed;
    }

    ProfileStats.recordUnlock(userId, zoneId);
    // A list never read stays unknown: this zone alone is not all of it.
    final saved = ProfileStats.cachedZones(prefs);
    if (saved != null) {
      await ProfileStats.saveZones({...saved, zoneId}.toList(), userId);
    }
    profileChanges.value++;
    return UnlockOutcome.unlocked;
  } catch (e) {
    DebugLogger.error('ZoneUnlock', 'Zone not unlocked', e);
    return UnlockOutcome.failed;
  }
}
