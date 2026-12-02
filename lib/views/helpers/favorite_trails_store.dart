import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/favorites_store.dart';

enum FavoriteTrailsStatus { loaded, offline, sessionExpired, failed }

/// [trails] is null when there is no list to show. An offline or failed
/// reading carries the saved one.
class FavoriteTrailsResult {
  const FavoriteTrailsResult(this.status, [this.trails]);

  final FavoriteTrailsStatus status;
  final List<Map<String, dynamic>>? trails;
}

/// Reads the signed-in user's favorite trails, and keeps the last list for
/// when the API can't be reached.
class FavoriteTrailsStore {
  FavoriteTrailsStore({
    required this.ensureFreshToken,
    required this.refreshToken,
    required this.favorites,
  });

  final Future<bool> Function() ensureFreshToken;
  final Future<bool> Function() refreshToken;
  final FavoritesStore favorites;

  /// Not ProfileStats' `cached_favorite_trails`, which holds only ids.
  static const cacheKey = 'cached_favorite_list';

  Future<FavoriteTrailsResult> load() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == null) {
      return const FavoriteTrailsResult(FavoriteTrailsStatus.failed);
    }

    if (!await ConnectivityHelper.hasConnection()) {
      return await _saved(FavoriteTrailsStatus.offline, userId);
    }

    try {
      // First, so the list already includes the changes made offline.
      if (await ensureFreshToken()) await favorites.sync();
      // Read on both sides of the request: a change confirmed while it is out
      // may be missing from the reply.
      final before = await favorites.pending();
      final response = await sendAuthorized(
        (headers) => http.get(
          Uri.parse('${dotenv.env['API_BASE_URL']!}/user/favorites/'),
          headers: headers,
        ),
        refreshToken,
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        return const FavoriteTrailsResult(FavoriteTrailsStatus.sessionExpired);
      }
      if (response.statusCode != 200) {
        return await _saved(FavoriteTrailsStatus.failed, userId);
      }

      return FavoriteTrailsResult(
        FavoriteTrailsStatus.loaded,
        // Throws on anything else, such as a Wi-Fi sign-in page.
        _without(_trails(jsonDecode(response.body)), {
          ...before,
          ...await favorites.pending(),
        }),
      );
    } on TimeoutException {
      return await _saved(FavoriteTrailsStatus.offline, userId);
    } on http.ClientException {
      return await _saved(FavoriteTrailsStatus.offline, userId);
    } catch (e) {
      DebugLogger.error('FavoriteTrailsStore', 'Favorites not read', e);
      return await _saved(FavoriteTrailsStatus.failed, userId);
    }
  }

  /// Saves [trails] as the list of the signed-in user, if there is one.
  Future<void> save(List<Map<String, dynamic>> trails) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == null) return;
    await _write(prefs, userId, trails);
  }

  /// Drops a trail the server no longer holds as [userId]'s favorite, from
  /// whichever screen it was removed.
  static Future<void> forget(Object trailId, Object? userId) async {
    final prefs = await SharedPreferences.getInstance();
    final trails = _cached(prefs, userId);
    if (trails == null) return;
    trails.removeWhere((trail) => trail['id'] == trailId);
    await _write(prefs, userId, trails);
  }

  Future<FavoriteTrailsResult> _saved(
    FavoriteTrailsStatus status,
    Object userId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final trails = _cached(prefs, userId);
    return FavoriteTrailsResult(
      status,
      trails == null ? null : _without(trails, await favorites.pending()),
    );
  }

  static List<Map<String, dynamic>>? _cached(
    SharedPreferences prefs,
    Object? userId,
  ) {
    final saved = prefs.getString(cacheKey);
    if (saved == null) return null;
    try {
      final cached = jsonDecode(saved);
      return cached['user_id'] == userId ? _trails(cached['trails']) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(
    SharedPreferences prefs,
    Object? userId,
    List<Map<String, dynamic>> trails,
  ) =>
      prefs.setString(
        cacheKey,
        jsonEncode({'user_id': userId, 'trails': trails}),
      );

  static List<Map<String, dynamic>> _trails(Object? decoded) => [
    for (final trail in decoded as List)
      Map<String, dynamic>.from(trail as Map),
  ];

  /// [trails] without those whose waiting change removes them.
  static List<Map<String, dynamic>> _without(
    List<Map<String, dynamic>> trails,
    Map<Object?, bool> wanted,
  ) => [
    for (final trail in trails)
      if (wanted[trail['id']] != false) trail,
  ];
}
