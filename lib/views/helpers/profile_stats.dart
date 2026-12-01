import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/favorites_store.dart';
import 'package:walk_algarve_app/views/helpers/trail_helper.dart';

/// The account's favorite and owned-zone counts. A count is null when it can't
/// be known, which is not the same as none.
class ProfileStats {
  ProfileStats({required this.ensureFreshToken, required this.refreshToken});

  /// The API treats an expired token as a user without favorites, not as an error.
  final Future<bool> Function() ensureFreshToken;
  final Future<bool> Function() refreshToken;

  static const favoritesKey = 'cached_favorite_trails';
  static const zonesKey = 'cached_user_zones';
  static const _timeout = Duration(seconds: 15);

  /// Counts the changes that move a count, for screens that show them.
  static final changes = ValueNotifier<int>(0);

  /// Favorites come from the trail list until the API has a list of its own.
  Future<int?> favorites() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = _userId(prefs);
    var ids = _cachedFavorites(prefs, userId);

    try {
      if (await ensureFreshToken()) {
        final response = await _get('/trails/');
        if (response.statusCode == 200) {
          final fetched = _favoriteIds(jsonDecode(response.body));
          // The user may have signed out meanwhile.
          if (_userId(prefs) == userId) {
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

    final pending = await FavoritesStore(
      refreshToken: refreshToken,
    ).pending();
    final favorites = {...ids};
    pending.forEach((id, wanted) {
      wanted ? favorites.add(id) : favorites.remove(id);
    });
    return favorites.length;
  }

  /// The zones the user owns, as last read when the API can't be reached.
  Future<int?> zones() async {
    final prefs = await SharedPreferences.getInstance();
    var owned = _cachedZones(prefs);

    try {
      if (await ensureFreshToken()) {
        final response = await _get('/user/zones/');
        if (response.statusCode == 200) {
          final body = jsonDecode(response.body) as Map;
          owned = List<Object?>.from(body['zones_owned'] ?? const []);
          await prefs.setString(zonesKey, jsonEncode(owned));
        }
      }
    } catch (e) {
      DebugLogger.error('ProfileStats', 'Zones not read', e);
    }
    return owned?.toSet().length;
  }

  /// Retries once with a renewed token, since the old one lasts an hour.
  Future<http.Response> _get(String path) async {
    Future<http.Response> attempt() async {
      final prefs = await SharedPreferences.getInstance();
      final token =
          prefs.getString('auth_token')?.replaceAll('"', '').trim() ?? '';
      return http
          .get(
            Uri.parse('${dotenv.env['API_BASE_URL']!}$path'),
            headers: {if (token.isNotEmpty) 'Authorization': 'Bearer $token'},
          )
          .timeout(_timeout);
    }

    final response = await attempt();
    if (response.statusCode == 401 && await refreshToken()) {
      return attempt();
    }
    return response;
  }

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

  static List<Object?>? _cachedZones(SharedPreferences prefs) {
    final saved = prefs.getString(zonesKey);
    return saved == null ? null : List<Object?>.from(jsonDecode(saved));
  }

  static Object? _userId(SharedPreferences prefs) {
    final user = prefs.getString('user');
    return user == null ? null : jsonDecode(user)['id'];
  }
}
