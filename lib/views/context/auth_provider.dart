import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/achievements_store.dart';
import 'package:walk_algarve_app/views/helpers/condition_store.dart';
import 'package:walk_algarve_app/views/helpers/favorite_trails_store.dart';
import 'package:walk_algarve_app/views/helpers/profile_picture_store.dart';
import 'package:walk_algarve_app/views/helpers/trail_cache.dart';
import 'package:walk_algarve_app/views/helpers/trail_history_store.dart';

enum _Renewal { renewed, rejected, unavailable }

class AuthProvider extends ChangeNotifier {
  String? _token;
  String? _refreshToken;
  int _expiryHolds = 0;
  bool _expiryWaiting = false;
  bool _sessionExpired = false;

  String? get token => _token;
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  /// 🔹 Carrega tokens do SharedPreferences ao iniciar
  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    _refreshToken = prefs.getString('refresh_token');

    print("🔄 [AuthProvider] Loading saved tokens...");
    if (_token != null) {
      print("✅ Access token found: ${_token!.substring(0, 15)}...");
      if (_isTokenExpired(_token!)) {
        print("⚠️ Access token expired. Attempting refresh...");
        await tryRefreshAccessToken();
      } else {
        print("🟢 Access token is still valid.");
      }
    } else {
      print("❌ No access token found.");
    }

    notifyListeners();
  }

  /// 🔹 Guarda tokens após login
  Future<void> setToken(String accessToken, {String? refreshToken}) async {
    _expiryWaiting = false;
    _token = accessToken;
    _refreshToken = refreshToken ?? _refreshToken;

    final prefs = await SharedPreferences.getInstance();
    // The refresh token goes first, here and at logout: a renewal reply landing
    // between the writes then sees that its session is over.
    if (_refreshToken != null) {
      await prefs.setString('refresh_token', _refreshToken!);
    }
    await prefs.setString('auth_token', _token!);

    print("💾 Tokens saved to SharedPreferences.");
    notifyListeners();
  }

  /// 🔹 Remove tokens e dados da conta (logout)
  Future<void> logout() async {
    _expiryWaiting = false;
    _token = null;
    _refreshToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('refresh_token');
    await prefs.remove('auth_token');
    await prefs.remove('user');
    await prefs.remove('cached_user_zones');
    await prefs.remove('cached_favorite_trails');
    await prefs.remove(FavoriteTrailsStore.cacheKey);
    await prefs.remove('cached_walk_history');
    await prefs.remove(ProfilePictureStore.cacheKey);
    await prefs.remove(TrailHistoryStore.cacheKey);
    await TrailCache.clear();
    await ConditionStore.clear();
    await AchievementsStore.clear();
    print("🚪 Logged out, tokens cleared.");
    notifyListeners();
  }

  /// 🔹 Verifica se o token expirou
  bool _isTokenExpired(String token, {Duration within = Duration.zero}) {
    print("⏱️ Checking if token is expired...");
    try {
      final parts = token.split('.');
      if (parts.length != 3) {
        print("❌ Invalid token format.");
        return true;
      }

      final payload =
          jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = payload['exp'];
      print("🧾 Token payload exp: $exp");

      if (exp == null) {
        print("⚠️ No expiration time found in token.");
        return true;
      }

      final expiryDate = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      final now = DateTime.now();

      print("🕒 Token expires at: $expiryDate");
      print("🕒 Current time: $now");

      final expired = now.add(within).isAfter(expiryDate);
      print(expired ? "❌ Token expired." : "✅ Token still valid.");
      return expired;
    } catch (e) {
      print("❌ Error decoding token: $e");
      return true;
    }
  }

  /// Renews an access token that has expired or is about to, and says whether
  /// there is one to use. For calls the API answers without a 401.
  Future<bool> ensureFreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    const margin = Duration(minutes: 1);
    if (token != null && !_isTokenExpired(token, within: margin)) return true;
    return tryRefreshAccessToken();
  }

  /// Renews the access token. A rejected session is ended, while one that only
  /// couldn't be renewed, as when offline, is kept.
  Future<bool> tryRefreshAccessToken() async {
    final renewal = await _renew();
    if (renewal == _Renewal.rejected) await _expire();
    return renewal == _Renewal.renewed;
  }

  /// Puts off signing out an expired session until [releaseExpiry], so a walk
  /// in progress is not interrupted.
  void holdExpiry() => _expiryHolds++;

  Future<void> releaseExpiry() async {
    _expiryHolds--;
    if (_expiryWaiting) await _expire();
  }

  /// True once after an expired session was signed out.
  bool takeSessionExpired() {
    final expired = _sessionExpired;
    _sessionExpired = false;
    return expired;
  }

  Future<void> _expire() async {
    if (_token == null) return;
    if (_expiryHolds > 0) {
      _expiryWaiting = true;
      return;
    }
    // logout clears the token at once, so another rejection stops above.
    await logout();
    _sessionExpired = true;
    notifyListeners();
  }

  Future<_Renewal> _renew() async {
    // Login writes the refresh token straight to storage, so read it from there.
    final prefs = await SharedPreferences.getInstance();
    final refresh = prefs.getString('refresh_token');
    if (refresh == null || refresh.isEmpty) return _Renewal.rejected;

    final url = Uri.parse("${dotenv.env['API_BASE_URL']!}/auth/token/refresh/");

    try {
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refresh': refresh}),
          )
          .timeout(const Duration(seconds: 15));

      // A reply for a session that was signed out or replaced meanwhile.
      if (prefs.getString('refresh_token') != refresh) {
        return _Renewal.unavailable;
      }

      if (response.statusCode != 200) {
        print("❌ Failed to refresh token: ${response.statusCode}");
        return response.statusCode == 401
            ? _Renewal.rejected
            : _Renewal.unavailable;
      }

      final access = jsonDecode(response.body)['access'];
      if (access is! String || access.isEmpty) return _Renewal.unavailable;

      // No await since the session check, so a logout cannot slip in between.
      _token = access;
      await prefs.setString('auth_token', access);
      notifyListeners();
      return _Renewal.renewed;
    } catch (e) {
      print("❌ Exception while refreshing token: $e");
      return _Renewal.unavailable;
    }
  }
}
