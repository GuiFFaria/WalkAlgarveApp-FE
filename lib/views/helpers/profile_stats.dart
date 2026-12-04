import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/favorites_store.dart';
import 'package:walk_algarve_app/views/helpers/trail_helper.dart';

bool _always() => true;

/// The account's favorite and owned-zone counts. A count is null when it can't
/// be known, which is not the same as none.
///
/// Both counts take an [isCurrent] check, so a reply that a newer reading has
/// overtaken is left out of the saved counts.
class ProfileStats {
  ProfileStats({required this.ensureFreshToken, required this.refreshToken});

  /// The API treats an expired token as a user without favorites, not as an error.
  final Future<bool> Function() ensureFreshToken;
  final Future<bool> Function() refreshToken;

  static const favoritesKey = 'cached_favorite_trails';
  static const zonesKey = 'cached_user_zones';

  /// Unlocks confirmed while the app runs, as (account, zone).
  static final _unlocks = <(Object?, Object?)>[];

  /// Taken before asking for the owned zones, for [withUnlocksSince].
  static int get unlockMark => _unlocks.length;

  static void recordUnlock(Object? userId, Object? zoneId) =>
      _unlocks.add((userId, zoneId));

  /// [zones] plus what [userId] unlocked after [mark], which a reply to an
  /// earlier request may lack.
  static List<Object?> withUnlocksSince(
    int mark,
    Object? userId,
    List<Object?> zones,
  ) => {
    ...zones,
    for (final (account, zone) in _unlocks.skip(mark))
      if (account == userId) zone,
  }.toList();

  /// Favorites come from the trail list until the API has a list of its own.
  Future<int?> favorites({bool Function() isCurrent = _always}) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    var ids = _cachedFavorites(prefs, userId);
    // Before the request: a change confirmed while it is out is then in the
    // reply, and one that was not yet is still here, never neither.
    final pending = await FavoritesStore.pendingChanges();

    try {
      if (await ensureFreshToken()) {
        final response = await _get('/trails/');
        if (response.statusCode == 200) {
          final fetched = _favoriteIds(jsonDecode(response.body));
          if (isCurrent() && signedInUserId(prefs) == userId) {
            await prefs.setString(
              favoritesKey,
              jsonEncode({'user_id': userId, 'ids': fetched.toList()}),
            );
          }
          ids = fetched;
        }
      }
    } catch (e) {
      DebugLogger.error('ProfileStats', 'Favorites not read', e);
    }
    if (ids == null) return null;

    final favorites = {...ids};
    pending.forEach((id, wanted) {
      wanted ? favorites.add(id) : favorites.remove(id);
    });
    return favorites.length;
  }

  /// The zones the user owns, as last read when the API can't be reached.
  Future<int?> zones({bool Function() isCurrent = _always}) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    var owned = cachedZones(prefs);
    final mark = unlockMark;

    try {
      if (await ensureFreshToken()) {
        final response = await _get('/user/zones/');
        if (response.statusCode == 200) {
          final body = jsonDecode(response.body) as Map;
          owned = withUnlocksSince(
            mark,
            userId,
            List<Object?>.from(body['zones_owned'] ?? const []),
          );
          if (isCurrent()) await saveZones(owned, userId);
        }
      }
    } catch (e) {
      DebugLogger.error('ProfileStats', 'Zones not read', e);
    }
    return owned?.toSet().length;
  }

  /// The signed-in user's zones as last saved, or null if none were.
  static List<Object?>? cachedZones(SharedPreferences prefs) {
    final saved = prefs.getString(zonesKey);
    if (saved == null) return null;
    final cached = jsonDecode(saved);
    // Zones saved by earlier versions were a bare list, for no account.
    if (cached is! Map || cached['user_id'] != signedInUserId(prefs)) {
      return null;
    }
    return List<Object?>.from(cached['zones']);
  }

  /// Saves [zones] for [userId], unless that user has signed out meanwhile.
  static Future<void> saveZones(List<Object?> zones, Object? userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (userId == null || signedInUserId(prefs) != userId) return;
    await prefs.setString(
      zonesKey,
      jsonEncode({'user_id': userId, 'zones': zones}),
    );
  }

  Future<http.Response> _get(String path) => sendAuthorized(
    (headers) => http.get(
      Uri.parse('${dotenv.env['API_BASE_URL']!}$path'),
      headers: headers,
    ),
    refreshToken,
  );

  static Set<Object?> _favoriteIds(dynamic decoded) {
    final trails = decoded is Map ? decoded['features'] : decoded;
    return {
      for (final trail in List<Map<String, dynamic>>.from(trails as List))
        if (TrailHelper.isFavorite(trail)) trail['id'],
    };
  }

  static Set<Object?>? _cachedFavorites(
    SharedPreferences prefs,
    Object? userId,
  ) {
    final saved = prefs.getString(favoritesKey);
    if (saved == null) return null;
    final cached = jsonDecode(saved);
    return cached['user_id'] == userId
        ? Set<Object?>.from(cached['ids'])
        : null;
  }
}
