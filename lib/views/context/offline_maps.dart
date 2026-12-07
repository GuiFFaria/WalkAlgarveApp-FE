import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/tile_grid.dart';

/// A trail's map, complete on the phone.
class OfflineMap {
  final int trailId;

  /// The trail's `properties` that name it, for [TranslationHelper].
  final Map<String, dynamic> names;
  final int bytes;
  final DateTime downloadedAt;
  final Directory directory;

  const OfflineMap({
    required this.trailId,
    required this.names,
    required this.bytes,
    required this.downloadedAt,
    required this.directory,
  });
}

enum DownloadFailure { offline, storage, service }

class _Download {
  final client = http.Client();
  double progress = 0;
  bool cancelled = false;
  DownloadFailure? failure;

  bool get stopped => cancelled || failure != null;

  /// The first problem is the one reported. Closing the client aborts the
  /// other requests.
  void fail(DownloadFailure reason) {
    if (stopped) return;
    failure = reason;
    client.close();
  }
}

/// The downloaded maps and the downloads in progress, which go on when the
/// screen that started them closes. They belong to the phone, not the account.
class OfflineMaps extends ChangeNotifier {
  OfflineMaps({this.retryDelay = const Duration(seconds: 1)});

  static OfflineMaps instance = OfflineMaps();

  static const _manifest = 'manifest.json';
  static const _partial = '.partial';
  static const _workers = 4;
  static const _attempts = 3;
  static const _timeout = Duration(seconds: 20);

  final Duration retryDelay;

  /// Null until [init], and where the platform has no such folder.
  Directory? root;

  final Map<int, _Download> _downloads = {};
  final Map<int, DownloadFailure> _failures = {};

  Future<void> init() async {
    try {
      final support = await getApplicationSupportDirectory();
      root = Directory('${support.path}/offline_maps');
      _removeUnfinished();
    } catch (e) {
      DebugLogger.error("OfflineMaps", "Storage unavailable", e);
    }
  }

  // Left behind when the app closes during a download.
  void _removeUnfinished() {
    final folder = root!;
    if (!folder.existsSync()) return;
    for (final entry in folder.listSync()) {
      if (entry.path.endsWith(_partial)) entry.deleteSync(recursive: true);
    }
  }

  /// From 0 to 1, or null when the trail is not being downloaded.
  double? progress(int trailId) => _downloads[trailId]?.progress;

  /// Why the latest download of the trail ended, if it failed.
  DownloadFailure? failure(int trailId) => _failures[trailId];

  OfflineMap? find(int trailId) {
    final folder = root;
    if (folder == null) return null;
    return _read(Directory('${folder.path}/$trailId'));
  }

  /// Newest first.
  List<OfflineMap> all() {
    final folder = root;
    if (folder == null || !folder.existsSync()) return [];
    return folder
        .listSync()
        .whereType<Directory>()
        .where((entry) => !entry.path.endsWith(_partial))
        .map(_read)
        .nonNulls
        .toList()
      ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
  }

  OfflineMap? _read(Directory directory) {
    try {
      final file = File('${directory.path}/$_manifest');
      if (!file.existsSync()) return null;
      final saved = jsonDecode(file.readAsStringSync());
      return OfflineMap(
        trailId: saved['trail_id'],
        names: Map<String, dynamic>.from(saved['names']),
        bytes: saved['bytes'],
        downloadedAt: DateTime.parse(saved['downloaded_at']),
        directory: directory,
      );
    } catch (e) {
      DebugLogger.error("OfflineMaps", "Unreadable map", e);
      return null;
    }
  }

  void delete(int trailId) {
    final map = find(trailId);
    if (map == null) return;
    try {
      // First, so files left by a failed delete are never listed as a map.
      File('${map.directory.path}/$_manifest').deleteSync();
      map.directory.deleteSync(recursive: true);
    } on FileSystemException catch (e) {
      DebugLogger.error("OfflineMaps", "Delete", e);
    }
    notifyListeners();
  }

  void cancel(int trailId) {
    final download = _downloads[trailId];
    if (download == null) return;
    download.cancelled = true;
    // Aborts the requests under way.
    download.client.close();
  }

  Future<void> download({
    required int trailId,
    required Map<String, dynamic> names,
    required List<LatLng> path,
  }) async {
    if (_downloads.containsKey(trailId)) return;
    final download = _downloads[trailId] = _Download();
    _failures.remove(trailId);
    notifyListeners();

    Directory? partial;
    try {
      if (!await _online()) {
        download.failure = DownloadFailure.offline;
        return;
      }
      if (root == null) await init();
      final folder = root;
      if (folder == null) {
        download.failure = DownloadFailure.storage;
        return;
      }
      final tiles = tilesAlong(path).toList();
      if (tiles.isEmpty) {
        download.failure = DownloadFailure.service;
        return;
      }

      partial = Directory('${folder.path}/$trailId$_partial');
      if (partial.existsSync()) partial.deleteSync(recursive: true);
      partial.createSync(recursive: true);

      final bytes = await _fetch(download, tiles, partial);
      if (download.stopped) return;

      File('${partial.path}/$_manifest').writeAsStringSync(
        jsonEncode({
          'trail_id': trailId,
          'names': names,
          'source': 'DGT Ortofotos 2025',
          'bytes': bytes,
          'downloaded_at': DateTime.now().toIso8601String(),
        }),
      );
      final complete = Directory('${folder.path}/$trailId');
      if (complete.existsSync()) complete.deleteSync(recursive: true);
      partial.renameSync(complete.path);
    } on FileSystemException catch (e) {
      DebugLogger.error("OfflineMaps", "Save", e);
      download.failure = DownloadFailure.storage;
    } catch (e) {
      DebugLogger.error("OfflineMaps", "Download", e);
      download.failure = DownloadFailure.service;
    } finally {
      download.client.close();
      try {
        if (partial != null && partial.existsSync()) {
          partial.deleteSync(recursive: true);
        }
      } on FileSystemException catch (e) {
        DebugLogger.error("OfflineMaps", "Clean up", e);
      }
      _downloads.remove(trailId);
      final failure = download.failure;
      if (failure != null && !download.cancelled) _failures[trailId] = failure;
      notifyListeners();
    }
  }

  /// Saves [tiles] into [folder] and returns their size. A problem is recorded
  /// on [download], and stops the other requests.
  Future<int> _fetch(
    _Download download,
    List<Tile> tiles,
    Directory folder,
  ) async {
    var next = 0;
    var done = 0;
    var bytes = 0;

    Future<void> work() async {
      while (!download.stopped && next < tiles.length) {
        final tile = tiles[next++];
        try {
          final image = await _image(download, tile);
          if (download.stopped) return;
          File('${folder.path}/${tileFileName(tile)}').writeAsBytesSync(image);
          bytes += image.length;
          download.progress = ++done / tiles.length;
          notifyListeners();
        } on FileSystemException catch (e) {
          if (download.stopped) return;
          DebugLogger.error("OfflineMaps", "Save tile", e);
          download.fail(DownloadFailure.storage);
        } catch (e) {
          if (download.stopped) return;
          DebugLogger.error("OfflineMaps", "Fetch tile", e);
          final online = await _online();
          download.fail(
            online ? DownloadFailure.service : DownloadFailure.offline,
          );
        }
      }
    }

    await Future.wait([for (var i = 0; i < _workers; i++) work()]);
    return bytes;
  }

  Future<Uint8List> _image(_Download download, Tile tile) async {
    for (var attempt = 1; ; attempt++) {
      try {
        final response = await download.client
            .get(dgtTileUri(tile))
            .timeout(_timeout);
        // A WMS can report an error as XML with status 200.
        final type = response.headers['content-type'] ?? '';
        final body = response.bodyBytes;
        if (response.statusCode != 200 ||
            !type.startsWith('image/jpeg') ||
            body.length < 2 ||
            body[0] != 0xFF ||
            body[1] != 0xD8) {
          throw http.ClientException(
            'Not a tile: ${response.statusCode} $type',
          );
        }
        return body;
      } catch (_) {
        if (attempt == _attempts || download.stopped) rethrow;
        await Future<void>.delayed(retryDelay * attempt);
        // Stopped while waiting: the client is closed.
        if (download.stopped) rethrow;
      }
    }
  }

  Future<bool> _online() async {
    try {
      return await ConnectivityHelper.hasConnection();
    } catch (e) {
      // Unknown: let the requests tell.
      DebugLogger.error("OfflineMaps", "Connectivity check", e);
      return true;
    }
  }
}
