import 'dart:async';
import 'dart:io';

import 'package:file/file.dart' as fs;
import 'package:file/memory.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// The image cache of the phone, with the network behind it.
class ImageStore implements BaseCacheManager {
  final files = <String, List<int>>{};
  final _disk = MemoryFileSystem();
  bool offline = false;
  bool full = false;
  Completer<void>? downloadGate;

  /// Addresses the image widget asked for.
  final shown = <String>[];

  Future<void> _download(String url) async {
    if (files.containsKey(url)) return;
    await downloadGate?.future;
    if (offline) throw const SocketException('offline');
    files[url] = File(
      'assets/images/profile_placeholder.jpg',
    ).readAsBytesSync();
  }

  @override
  Future<fs.File> getSingleFile(
    String url, {
    String? key,
    Map<String, String>? headers,
  }) async {
    await _download(url);
    return _file(url);
  }

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool? withProgress,
  }) async* {
    shown.add(url);
    await _download(url);
    yield FileInfo(_file(url), FileSource.Cache, DateTime(2100), url);
  }

  @override
  Future<fs.File> putFile(
    String url,
    Uint8List fileBytes, {
    String? key,
    String? eTag,
    Duration maxAge = const Duration(days: 30),
    String fileExtension = 'file',
  }) async {
    if (full) throw const FileSystemException('No space left');
    files[url] = fileBytes;
    return _file(url);
  }

  @override
  Future<void> removeFile(String key) async => files.remove(key);

  fs.File _file(String url) =>
      _disk.file('/${url.hashCode}')..writeAsBytesSync(files[url]!);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
