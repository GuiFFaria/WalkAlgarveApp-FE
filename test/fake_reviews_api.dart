import 'dart:convert';

import 'package:http/http.dart' as http;

Map<String, dynamic> review(
  int id, {
  String author = 'maria',
  int rating = 5,
  String comment = 'Lovely',
  bool own = false,
}) => {
  'id': id,
  'author': author,
  'rating': rating,
  'comment': comment,
  'created_at': '2026-11-18T10:00:00Z',
  'is_own': own,
};

/// UTF-8 without a charset, as the API replies.
http.Response reply(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

/// Keeps one review per trail, as the real API does for a user, and confirms
/// walks.
class FakeReviewsApi {
  final published = <String, Map<String, dynamic>>{};
  final requests = <http.Request>[];
  final walks = <Map<String, dynamic>>[];

  List<http.Request> get posted => [
    for (final request in requests)
      if (request.method == 'POST' && request.url.path.endsWith('/reviews/'))
        request,
  ];

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final path = request.url.path;
    if (!path.endsWith('/reviews/')) {
      if (request.method == 'GET') {
        return reply(path.endsWith('/history/') ? walks : []);
      }
      final sent = jsonDecode(request.body) as Map;
      walks.add({...sent.cast<String, dynamic>(), 'id': 31});
      return reply({'id': 31, 'client_uuid': sent['client_uuid']}, 201);
    }
    if (request.method == 'GET') return reply([...published.values]);
    if (published.containsKey(path)) {
      return reply({'code': 'already_reviewed'}, 409);
    }
    final sent = jsonDecode(request.body) as Map<String, dynamic>;
    published[path] = review(
      published.length + 1,
      rating: sent['rating'],
      comment: sent['comment'],
      own: true,
    );
    return reply(published[path], 201);
  }
}

Future<http.Response> unreachable(http.Request _) async =>
    throw http.ClientException('offline');
