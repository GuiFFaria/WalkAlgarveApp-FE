import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';

enum PictureUpload { uploaded, unsupported, offline, sessionExpired, failed }

/// Sends the signed-in user's profile picture, and keeps its address and image
/// for when the API can't be reached. An address is saved only once its image
/// is on the phone.
class ProfilePictureStore {
  ProfilePictureStore({required this.refreshToken});

  final Future<bool> Function() refreshToken;

  static const cacheKey = 'cached_profile_picture';

  /// Only the latest reading or upload is saved, whatever order replies come in.
  static int _latest = 0;

  /// The signed-in user's picture as last saved, or null if none was.
  static String? cached(SharedPreferences prefs) {
    final saved = prefs.getString(cacheKey);
    if (saved == null) return null;
    final cached = jsonDecode(saved);
    return cached['user_id'] == signedInUserId(prefs) ? cached['url'] : null;
  }

  /// Where cached_network_image looks for what it has downloaded.
  static BaseCacheManager get _images =>
      CachedNetworkImageProvider.defaultCacheManager;

  /// Reads the picture from the API, keeping the saved one if that fails.
  Future<void> refresh() async {
    final userId = signedInUserId(await SharedPreferences.getInstance());
    if (userId == null) return;
    final reading = ++_latest;

    try {
      final response = await sendAuthorized(
        (headers) => http.get(_endpoint(userId), headers: headers),
        refreshToken,
      );
      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body) as Map;
      if (!body.containsKey('url') || reading != _latest) return;
      final url = body['url'] as String?;
      final prefs = await SharedPreferences.getInstance();
      if (url != null && url.isNotEmpty && url != cached(prefs)) {
        await _keepImage(
          userId,
          url,
          () => _images.getSingleFile(url).timeout(const Duration(seconds: 60)),
        );
      }
      if (reading == _latest) await _save(userId, url);
    } catch (e) {
      DebugLogger.error('ProfilePictureStore', 'Picture not read', e);
    }
  }

  /// Uploads the image at [path] as [userId]'s picture.
  Future<PictureUpload> upload(Object userId, String path) async {
    final extension = path.split('.').last.toLowerCase();
    // iOS hands a GIF over as it is, and the API does not accept it.
    if (extension == 'gif') return PictureUpload.unsupported;
    try {
      if (!await ConnectivityHelper.hasConnection()) {
        return PictureUpload.offline;
      }
      final response = await sendAuthorized(
        (headers) => _send(userId, path, headers),
        refreshToken,
        timeout: const Duration(seconds: 60),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        return PictureUpload.sessionExpired;
      }
      if (response.statusCode != 200) return PictureUpload.failed;
      final url = jsonDecode(response.body)['url'];
      if (url is! String || url.isEmpty) return PictureUpload.failed;
      // A reply for a previous account must not overtake the new one's reading.
      final prefs = await SharedPreferences.getInstance();
      if (signedInUserId(prefs) == userId) {
        _latest++;
        await _keepImage(
          userId,
          url,
          () async => _images.putFile(
            url,
            await File(path).readAsBytes(),
            fileExtension: _imageType(path).subtype,
          ),
        );
        await _save(userId, url);
      }
      return PictureUpload.uploaded;
    } catch (e) {
      DebugLogger.error('ProfilePictureStore', 'Picture not sent', e);
      return PictureUpload.failed;
    }
  }

  /// A multipart request can be sent only once, so each attempt builds one.
  Future<http.Response> _send(
    Object userId,
    String path,
    Map<String, String> headers,
  ) async {
    // A retry after an account switch would carry the other account's token.
    if (signedInUserId(await SharedPreferences.getInstance()) != userId) {
      throw StateError('The account changed');
    }
    final request = http.MultipartRequest('POST', _endpoint(userId))
      // The request sets its own multipart Content-Type.
      ..headers.addAll({...headers}..remove('Content-Type'))
      ..files.add(
        await http.MultipartFile.fromPath(
          'picture',
          path,
          contentType: _imageType(path),
        ),
      );
    return http.Response.fromStream(await request.send());
  }

  static MediaType _imageType(String path) {
    final extension = path.split('.').last.toLowerCase();
    return MediaType('image', switch (extension) {
      'png' || 'webp' => extension,
      _ => 'jpeg',
    });
  }

  static Uri _endpoint(Object userId) => Uri.parse(
    '${dotenv.env['API_BASE_URL']!}/users/$userId/profile-picture/',
  );

  /// Runs [keep] while [userId] is signed in, and removes the image if they
  /// sign out meanwhile.
  static Future<void> _keepImage(
    Object userId,
    String url,
    Future<Object?> Function() keep,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    if (signedInUserId(prefs) != userId) return;
    await keep();
    if (signedInUserId(prefs) != userId) await _images.removeFile(url);
  }

  /// Saves [url] for [userId], unless that user has signed out meanwhile.
  static Future<void> _save(Object userId, String? url) async {
    final prefs = await SharedPreferences.getInstance();
    if (signedInUserId(prefs) != userId) return;
    if (url == null || url.isEmpty) {
      await prefs.remove(cacheKey);
    } else {
      await prefs.setString(
        cacheKey,
        jsonEncode({'user_id': userId, 'url': url}),
      );
    }
  }
}
