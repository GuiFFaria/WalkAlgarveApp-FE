import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';

/// A message left on a point of interest.
class PoiMessage {
  const PoiMessage({
    required this.id,
    required this.author,
    this.authorHidden = false,
    required this.text,
    required this.createdAt,
  });

  final int id;
  final String author;
  final bool authorHidden;
  final String text;
  final DateTime createdAt;

  /// Throws on anything else than a message of the API.
  factory PoiMessage.fromJson(Map json) => PoiMessage(
    id: json['id'] as int,
    author: json['author'] as String,
    authorHidden: json['author_hidden'] == true,
    text: json['text'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
}

enum PoiMessagesStatus { done, offline, sessionExpired, failed }

/// [messages] holds the point's messages, newest first, or the one just sent.
/// It is empty unless [status] is done.
class PoiMessagesResult {
  const PoiMessagesResult(this.status, [this.messages = const []]);

  final PoiMessagesStatus status;
  final List<PoiMessage> messages;
}

/// Reads and sends the messages of points of interest. Nothing is kept on the
/// phone.
class PoiMessagesStore {
  PoiMessagesStore({required this.refreshToken});

  final Future<bool> Function() refreshToken;

  /// The server's limit, counted in code points.
  static const maxTextLength = 500;

  Future<PoiMessagesResult> load(Object? poiId) => _call(
    (headers) => http.get(_url(poiId), headers: headers),
    expected: 200,
    read: (body) => [
      for (final message in body as List) PoiMessage.fromJson(message as Map),
    ],
  );

  Future<PoiMessagesResult> send(Object? poiId, String text) => _call(
    (headers) => http.post(
      _url(poiId),
      headers: headers,
      body: jsonEncode({'text': text}),
    ),
    expected: 201,
    read: (body) => [PoiMessage.fromJson(body as Map)],
    // The server may have saved it, so don't claim it wasn't sent.
    onTimeout: PoiMessagesStatus.failed,
  );

  Uri _url(Object? poiId) =>
      Uri.parse('${dotenv.env['API_BASE_URL']!}/pois/$poiId/messages/');

  Future<PoiMessagesResult> _call(
    Future<http.Response> Function(Map<String, String> headers) request, {
    required int expected,
    required List<PoiMessage> Function(Object? body) read,
    PoiMessagesStatus onTimeout = PoiMessagesStatus.offline,
  }) async {
    try {
      if (!await ConnectivityHelper.hasConnection()) {
        return const PoiMessagesResult(PoiMessagesStatus.offline);
      }
      final response = await sendAuthorized(request, refreshToken);
      if (response.statusCode == 401 || response.statusCode == 403) {
        return const PoiMessagesResult(PoiMessagesStatus.sessionExpired);
      }
      if (response.statusCode != expected) {
        return const PoiMessagesResult(PoiMessagesStatus.failed);
      }
      return PoiMessagesResult(
        PoiMessagesStatus.done,
        // The reply names no charset, and the text is UTF-8.
        read(jsonDecode(utf8.decode(response.bodyBytes))),
      );
    } on TimeoutException {
      return PoiMessagesResult(onTimeout);
    } on http.ClientException {
      return const PoiMessagesResult(PoiMessagesStatus.offline);
    } catch (e) {
      DebugLogger.error('PoiMessagesStore', 'Messages request failed', e);
      return const PoiMessagesResult(PoiMessagesStatus.failed);
    }
  }
}
