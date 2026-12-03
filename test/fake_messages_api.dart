import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> message(
  int id,
  String text, {
  String author = 'Ana',
  String createdAt = '2026-05-17T12:00:00Z',
}) => {'id': id, 'author': author, 'text': text, 'created_at': createdAt};

/// As the server sends it: UTF-8 bytes, without a charset.
http.Response reply(Object body, int status) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

/// The messages API, by point id.
class FakeMessagesApi {
  final messages = <int, List<Map<String, dynamic>>>{};
  final requests = <http.Request>[];

  /// How many of the next requests are refused with a 401.
  int unauthorized = 0;

  /// Instead of the usual 200 and 201.
  int? getStatus;
  int? postStatus;

  /// Thrown instead of answering.
  Object? getError;
  Object? postError;

  /// Keeps the replies back until completed, by point id.
  final holdGet = <int, Completer<void>>{};
  Completer<void>? holdPost;

  Iterable<http.Request> get posts => requests.where((r) => r.method == 'POST');

  int _nextId = 100;

  Future<T> run<T>(Future<T> Function() action) =>
      http.runWithClient(action, () => MockClient(handle));

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    if (unauthorized > 0) {
      unauthorized--;
      return reply({}, 401);
    }
    final segments = request.url.pathSegments;
    final poiId = int.parse(segments[segments.indexOf('pois') + 1]);
    final saved = messages.putIfAbsent(poiId, () => []);

    if (request.method == 'GET') {
      // Read before the wait: the reply may be older than a later message.
      final body = [...saved];
      await holdGet[poiId]?.future;
      if (getError != null) throw getError!;
      return reply(body, getStatus ?? 200);
    }

    await holdPost?.future;
    if (postError != null) throw postError!;
    if (postStatus != null) return reply({}, postStatus!);
    final created = message(_nextId++, jsonDecode(request.body)['text']);
    saved.insert(0, created);
    return reply(created, 201);
  }
}

void connect(bool online) {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => [online ? 'wifi' : 'none'],
      );
}

/// A signed-in user, online.
void signIn() {
  connect(true);
  SharedPreferences.setMockInitialValues({
    'auth_token': 'access',
    'user': '{"id": 7}',
  });
  dotenv.testLoad(fileInput: 'API_BASE_URL=http://api.test/api');
}

/// Lets a request and the changes it makes finish. Not for held replies, which
/// leave the spinner turning.
Future<void> settleRequest(WidgetTester tester) async {
  await flushRequest(tester);
  await tester.pumpAndSettle();
}

/// Lets a request move as far as it can.
Future<void> flushRequest(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump();
    // Parts of an HTTP reply complete outside the test's fake clock.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
  await tester.pump();
}
