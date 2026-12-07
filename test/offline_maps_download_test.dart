import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:walk_algarve_app/views/context/offline_maps.dart';
import 'package:walk_algarve_app/views/helpers/offline_maps/tile_grid.dart';

import 'offline_maps_support.dart';

const path = [LatLng(37.09, -8.41), LatLng(37.09, -8.412)];

Future<void> download(
  OfflineMaps maps,
  Future<http.Response> Function(http.Request) answer,
) => http.runWithClient(
  () => maps.download(trailId: 6, names: {'name': 'Trail'}, path: path),
  () => MockClient(answer),
);

List<String> contents(OfflineMaps maps) => maps.root!
    .listSync()
    .map((e) => e.uri.pathSegments.reversed.elementAt(1))
    .toList();

class _ClosingClient extends MockClient {
  _ClosingClient(super.fn);

  int asked = 0;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    asked++;
    return super.send(request);
  }

  @override
  void close() => closed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tiles = tilesAlong(path);

  late OfflineMaps maps;
  var online = true;

  setUp(() {
    online = true;
    maps = useTemporaryMaps();
    mockConnection(() => online);
  });

  void expectNothingSaved() {
    expect(maps.find(6), isNull);
    expect(maps.root!.listSync(), isEmpty);
    expect(maps.progress(6), isNull);
  }

  test('saves every tile, with the size and name of the map', () async {
    final progress = <double>[];
    maps.addListener(() {
      if (maps.progress(6) case final value?) progress.add(value);
    });

    await download(maps, (_) async => jpeg());

    final saved = maps.find(6)!;
    expect(saved.bytes, tiles.length * 4);
    expect(saved.names['name'], 'Trail');
    expect(
      File('${saved.directory.path}/${tileFileName(tiles.first)}').existsSync(),
      isTrue,
    );
    expect(progress.last, 1);
    expect(maps.failure(6), isNull);
    expect(maps.all().single.trailId, 6);
  });

  test('without a connection nothing is asked for', () async {
    online = false;
    var asked = 0;

    await download(maps, (_) async {
      asked++;
      return jpeg();
    });

    expect(asked, 0);
    expect(maps.failure(6), DownloadFailure.offline);
    expectNothingSaved();
  });

  test('a connection lost midway leaves nothing behind', () async {
    var asked = 0;

    await download(maps, (_) async {
      if (++asked > 5) {
        online = false;
        throw http.ClientException('lost');
      }
      return jpeg();
    });

    expect(maps.failure(6), DownloadFailure.offline);
    expectNothingSaved();
  });

  for (final (name, answer) in [
    (
      'an XML error with status 200',
      http.Response('<error/>', 200, headers: {'content-type': 'text/xml'}),
    ),
    ('a server error', http.Response('', 503)),
    (
      'an empty body',
      http.Response('', 200, headers: {'content-type': 'image/jpeg'}),
    ),
    (
      'a body that is not a JPEG',
      http.Response('oops', 200, headers: {'content-type': 'image/jpeg'}),
    ),
  ]) {
    test('$name fails the download', () async {
      await download(maps, (_) async => answer);

      expect(maps.failure(6), DownloadFailure.service);
      expectNothingSaved();
    });
  }

  test('a tile that fails once is asked for again', () async {
    final seen = <Uri>{};

    await download(
      maps,
      (request) async =>
          seen.add(request.url) ? http.Response('', 503) : jpeg(),
    );

    expect(maps.find(6), isNotNull);
  });

  test('the first failure closes the client and nothing is retried', () async {
    final held = <Completer<http.Response>>[];
    final client = _ClosingClient((_) {
      held.add(Completer());
      return held.last.future;
    });
    final running = http.runWithClient(
      () => maps.download(trailId: 6, names: {}, path: path),
      () => client,
    );
    while (held.length < 4) {
      await Future<void>.delayed(Duration.zero);
    }

    // The first tile uses up its attempts while the other three wait.
    for (var attempt = 0; attempt < 3; attempt++) {
      held
          .removeAt(attempt == 0 ? 0 : held.length - 1)
          .complete(http.Response('', 503));
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(client.closed, isTrue);

    final asked = client.asked;
    for (final request in held) {
      request.completeError(http.ClientException('aborted'));
    }
    await running;

    expect(client.asked, asked);
    expect(maps.failure(6), DownloadFailure.service);
    expectNothingSaved();
  });

  test('start up removes unfinished downloads and keeps the maps', () async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final support = Directory.systemTemp.createTempSync('support');
    messenger.setMockMethodCallHandler(channel, (_) async => support.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      support.deleteSync(recursive: true);
    });
    maps.root = Directory('${support.path}/offline_maps');
    saveMap(maps, 6);
    final partial = Directory('${maps.root!.path}/7.partial')..createSync();
    File('${partial.path}/12_1_1.jpg').writeAsBytesSync([0xFF, 0xD8]);
    maps.root = null;

    await maps.init();

    expect(partial.existsSync(), isFalse);
    expect(maps.find(6), isNotNull);
  });

  test('a folder that cannot be written is reported as storage', () async {
    await download(maps, (_) async {
      final partial = Directory('${maps.root!.path}/6.partial');
      if (partial.existsSync()) partial.deleteSync(recursive: true);
      return jpeg();
    });

    expect(maps.failure(6), DownloadFailure.storage);
    expectNothingSaved();
  });

  test('a cancelled download leaves nothing and no failure', () async {
    final answer = Completer<http.Response>();
    final asked = Completer<void>();
    final running = download(maps, (_) {
      if (!asked.isCompleted) asked.complete();
      return answer.future;
    });
    await asked.future;

    maps.cancel(6);
    answer.complete(jpeg());
    await running;

    expect(maps.failure(6), isNull);
    expectNothingSaved();
  });

  test('deleting removes the files of that trail only', () {
    saveMap(maps, 6);
    saveMap(maps, 7);

    maps.delete(6);

    expect(contents(maps), ['7']);
  });

  test('a folder without a readable manifest is not a map', () {
    Directory('${maps.root!.path}/6').createSync();
    File('${maps.root!.path}/6/manifest.json').writeAsStringSync('{');

    expect(maps.find(6), isNull);
    expect(maps.all(), isEmpty);
  });
}
