import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';

enum AchievementsStatus { loaded, offline, sessionExpired, failed }

/// [data] is null when nothing could be read, which offline means it was never
/// saved on this phone. A failed reading still carries the saved copy.
class AchievementsResult {
  const AchievementsResult(this.status, [this.data]);

  final AchievementsStatus status;
  final Achievements? data;
}

class PointsResult {
  const PointsResult(this.status, [this.page]);

  final AchievementsStatus status;
  final PointsPage? page;
}

/// Reads the signed-in user's points, badges and passport. The last reading of
/// the totals and of the newest points entries is kept for when the API can't
/// be reached.
class AchievementsStore {
  AchievementsStore({required this.refreshToken});

  final Future<bool> Function() refreshToken;

  static const achievementsKey = 'cached_achievements';
  static const pointsKey = 'cached_points_first_page';
  static const _seenPrefix = 'seen_badges_';

  static const pageSize = 20;

  /// The saved readings say what the account earned, so they leave with it.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(achievementsKey);
    await prefs.remove(pointsKey);
  }

  /// The badges already shown to [userId], or null if none were ever read. Kept
  /// after sign-out so signing back in does not repeat a celebration.
  static Set<String>? seenBadges(SharedPreferences prefs, Object? userId) {
    final seen = prefs.getStringList('$_seenPrefix$userId');
    return seen?.toSet();
  }

  static Future<void> saveSeenBadges(
    SharedPreferences prefs,
    Object? userId,
    Set<String> keys,
  ) => prefs.setStringList('$_seenPrefix$userId', keys.toList()..sort());

  Future<AchievementsResult> loadAchievements() async {
    final read = await _read<Achievements>(
      path: '/user/achievements/',
      cacheKey: achievementsKey,
      parse: (json) => Achievements.fromJson(json as Map),
      keepCopy: true,
    );
    return AchievementsResult(read.status, read.value);
  }

  /// The page after [before], or the newest when it is null. Only the newest
  /// is saved, since the rest would grow without bound.
  Future<PointsResult> loadPoints({int? before}) async {
    final read = await _read<PointsPage>(
      path:
          '/user/points/?limit=$pageSize${before == null ? '' : '&before=$before'}',
      cacheKey: pointsKey,
      parse: (json) => PointsPage.fromJson(json as Map),
      keepCopy: before == null,
    );
    return PointsResult(read.status, read.value);
  }

  Future<({AchievementsStatus status, T? value})> _read<T>({
    required String path,
    required String cacheKey,
    required T Function(Object? json) parse,
    required bool keepCopy,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == null) return (status: AchievementsStatus.failed, value: null);

    T? saved() => keepCopy ? _cached(prefs, userId, cacheKey, parse) : null;

    if (!await ConnectivityHelper.hasConnection()) {
      return (status: AchievementsStatus.offline, value: saved());
    }
    try {
      final response = await sendAuthorized(
        (headers) => http.get(
          Uri.parse('${dotenv.env['API_BASE_URL']!}$path'),
          headers: headers,
        ),
        refreshToken,
      );
      // 403 is not a sign-out here: only a rejected renewal is.
      if (response.statusCode == 401) {
        return (status: AchievementsStatus.sessionExpired, value: null);
      }
      if (response.statusCode != 200) {
        return (status: AchievementsStatus.failed, value: saved());
      }
      // Throws on anything else, such as a Wi-Fi sign-in page.
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      final value = parse(body);
      if (keepCopy && signedInUserId(prefs) == userId) {
        await prefs.setString(
          cacheKey,
          jsonEncode({'user_id': userId, 'body': body}),
        );
      }
      return (status: AchievementsStatus.loaded, value: value);
    } on TimeoutException {
      return (status: AchievementsStatus.offline, value: saved());
    } on http.ClientException {
      return (status: AchievementsStatus.offline, value: saved());
    } catch (e) {
      DebugLogger.error('AchievementsStore', '$path not read', e);
      return (status: AchievementsStatus.failed, value: saved());
    }
  }

  static T? _cached<T>(
    SharedPreferences prefs,
    Object? userId,
    String key,
    T Function(Object? json) parse,
  ) {
    final saved = prefs.getString(key);
    if (saved == null) return null;
    try {
      final cached = jsonDecode(saved);
      return cached['user_id'] == userId ? parse(cached['body']) : null;
    } catch (_) {
      return null;
    }
  }
}
