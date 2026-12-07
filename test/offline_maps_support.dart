import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/views/context/offline_maps.dart';

/// Gives the app an empty map folder for the running test.
OfflineMaps useTemporaryMaps() {
  final folder = Directory.systemTemp.createTempSync('offline_maps');
  final maps = OfflineMaps(retryDelay: Duration.zero)..root = folder;
  OfflineMaps.instance = maps;
  addTearDown(() {
    OfflineMaps.instance = OfflineMaps();
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });
  return maps;
}

void saveMap(
  OfflineMaps maps,
  int trailId, {
  String name = 'Test trail',
  int bytes = 4200000,
}) {
  final folder = Directory('${maps.root!.path}/$trailId')
    ..createSync(recursive: true);
  File('${folder.path}/manifest.json').writeAsStringSync(
    jsonEncode({
      'trail_id': trailId,
      'names': {
        'name': name,
        'translations': [
          {'language': 'pt', 'name': '$name PT'},
        ],
      },
      'bytes': bytes,
      'downloaded_at': '2026-12-07T10:00:00',
    }),
  );
}

void mockConnection(bool Function() online) {
  const channel = MethodChannel('dev.fluttercommunity.plus/connectivity');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    channel,
    (_) async => [online() ? 'wifi' : 'none'],
  );
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

http.Response jpeg() => http.Response.bytes(
  [0xFF, 0xD8, 0xFF, 0xD9],
  200,
  headers: {'content-type': 'image/jpeg'},
);
