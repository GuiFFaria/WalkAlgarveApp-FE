import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';

/// A public review of a trail.
class TrailReview {
  const TrailReview({
    required this.id,
    required this.author,
    this.authorHidden = false,
    required this.rating,
    required this.comment,
    required this.createdAt,
    required this.isOwn,
  });

  final int id;
  final String author;
  final bool authorHidden;
  final int rating;
  final String comment;
  final DateTime createdAt;
  final bool isOwn;

  /// Throws on anything else than a review of the API.
  factory TrailReview.fromJson(Map json) => TrailReview(
    id: json['id'] as int,
    author: json['author'] as String,
    authorHidden: json['author_hidden'] == true,
    rating: json['rating'] as int,
    comment: json['comment'] as String? ?? '',
    createdAt: DateTime.parse(json['created_at'] as String),
    isOwn: json['is_own'] == true,
  );
}

enum ReviewsStatus { loaded, offline, failed }

/// [reviews] is empty unless [status] is loaded. The user's own comes first.
class ReviewsResult {
  const ReviewsResult(this.status, [this.reviews = const []]);

  final ReviewsStatus status;
  final List<TrailReview> reviews;
}

/// What has become of a review. With [alreadyReviewed] the API keeps an earlier
/// one instead. Only [waiting] ones stay on the phone.
enum PublishOutcome { published, alreadyReviewed, waiting, failed }

/// Reads trail reviews, and keeps the user's on the phone until the API
/// confirms or refuses them.
class ReviewStore {
  ReviewStore({required this.refreshToken});

  final Future<bool> Function() refreshToken;

  static const queueKey = 'pending_reviews';

  /// The server's limit, counted in code points.
  static const maxCommentLength = 500;

  /// The most the API lists, apart from the user's own.
  static const listLimit = 100;

  static const _timeout = Duration(seconds: 15);

  /// Reviews being published, which [sync] leaves alone: sending one twice
  /// would make it look like an earlier review.
  static final _publishing = <String>{};

  /// Shorter, as the user is waiting for the form.
  static const _checkTimeout = Duration(seconds: 5);

  Future<ReviewsResult> load(Object? trailId) async {
    try {
      if (!await ConnectivityHelper.hasConnection()) {
        return const ReviewsResult(ReviewsStatus.offline);
      }
      var response = await _get(trailId, _timeout);
      // Reading is public, so a session that has ended doesn't prevent it.
      if (response.statusCode == 401) {
        response = await http.get(_url(trailId)).timeout(_timeout);
      }
      if (response.statusCode != 200) {
        return const ReviewsResult(ReviewsStatus.failed);
      }
      final reviews = _reviews(response);
      return ReviewsResult(ReviewsStatus.loaded, [
        ...reviews.where((r) => r.isOwn),
        ...reviews.where((r) => !r.isOwn),
      ]);
    } on TimeoutException {
      return const ReviewsResult(ReviewsStatus.offline);
    } on http.ClientException {
      return const ReviewsResult(ReviewsStatus.offline);
    } catch (e) {
      DebugLogger.error('ReviewStore', 'Reviews not read', e);
      return const ReviewsResult(ReviewsStatus.failed);
    }
  }

  /// Whether the user has a review of the trail, published or waiting. False
  /// when that can't be told, as offline.
  Future<bool> hasReviewed(Object? trailId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = signedInUserId(prefs);
      if (userId == null) return false;
      if (_read(
        prefs,
      ).any((r) => r['user_id'] == userId && r['trail'] == trailId)) {
        return true;
      }
      if (!await ConnectivityHelper.hasConnection()) return false;
      final response = await _get(trailId, _checkTimeout);
      return response.statusCode == 200 &&
          _reviews(response).any((r) => r.isOwn);
    } catch (e) {
      DebugLogger.error('ReviewStore', 'Earlier review not checked', e);
      return false;
    }
  }

  /// Queues a review and tries to send it at once.
  Future<PublishOutcome> publish(
    Object? trailId, {
    required int rating,
    required String comment,
  }) async {
    final Map<String, dynamic> review;
    String? version;
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = signedInUserId(prefs);
      if (userId == null || trailId == null) return PublishOutcome.failed;
      review = {
        'user_id': userId,
        'trail': trailId,
        'rating': rating,
        'comment': comment,
      };
      // Before it is queued, so that no sync can pick it up first.
      version = jsonEncode(review);
      _publishing.add(version);
      final queue = _read(prefs)
        ..removeWhere((r) => r['user_id'] == userId && r['trail'] == trailId)
        ..add(review);
      if (!await _write(prefs, queue)) return PublishOutcome.failed;
      return await _send(review);
    } catch (e) {
      DebugLogger.error('ReviewStore', 'Review not stored', e);
      return PublishOutcome.failed;
    } finally {
      _publishing.remove(version);
    }
  }

  /// Sends the signed-in user's waiting reviews. One sent twice is published
  /// once, as the API keeps one per user and trail.
  Future<void> sync() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    for (final review in _read(prefs).where((r) => r['user_id'] == userId)) {
      if (!_publishing.contains(jsonEncode(review))) await _send(review);
    }
  }

  Future<PublishOutcome> _send(Map<String, dynamic> review) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final response = await sendAuthorized((headers) {
        // The address names no user, so another account would get the review.
        if (signedInUserId(prefs) != review['user_id']) {
          throw StateError('The account changed');
        }
        return http.post(
          _url(review['trail']),
          headers: headers,
          body: jsonEncode({
            'rating': review['rating'],
            'comment': review['comment'],
          }),
        );
      }, refreshToken);

      final status = response.statusCode;
      if (status == 401 || status == 403 || status == 408 || status == 429) {
        return PublishOutcome.waiting;
      }
      final PublishOutcome outcome;
      if (status == 201 && _isReview(response)) {
        outcome = PublishOutcome.published;
      } else if (status == 409 && _isAlreadyReviewed(response)) {
        outcome = PublishOutcome.alreadyReviewed;
      } else if (status >= 400 && status < 500) {
        DebugLogger.error('ReviewStore', 'Review refused: $status');
        outcome = PublishOutcome.failed;
      } else {
        return PublishOutcome.waiting;
      }
      await _remove(review);
      return outcome;
    } catch (e) {
      DebugLogger.error('ReviewStore', 'Send failed', e);
      return PublishOutcome.waiting;
    }
  }

  Future<http.Response> _get(Object? trailId, Duration timeout) =>
      sendAuthorized(
        (headers) => http.get(_url(trailId), headers: headers),
        refreshToken,
        timeout: timeout,
      );

  static Uri _url(Object? trailId) =>
      Uri.parse('${dotenv.env['API_BASE_URL']!}/trails/$trailId/reviews/');

  /// The reply names no charset, and the text is UTF-8.
  static Object? _decode(http.Response response) =>
      jsonDecode(utf8.decode(response.bodyBytes));

  static List<TrailReview> _reviews(http.Response response) => [
    for (final review in _decode(response) as List)
      TrailReview.fromJson(review as Map),
  ];

  /// False for other replies, such as a Wi-Fi sign-in page.
  static bool _isReview(http.Response response) {
    try {
      TrailReview.fromJson(_decode(response) as Map);
      return true;
    } catch (_) {
      return false;
    }
  }

  static bool _isAlreadyReviewed(http.Response response) {
    try {
      return (_decode(response) as Map)['code'] == 'already_reviewed';
    } catch (_) {
      return false;
    }
  }

  static Future<void> _remove(Map<String, dynamic> sent) async {
    final prefs = await SharedPreferences.getInstance();
    final version = jsonEncode(sent);
    await _write(
      prefs,
      _read(prefs)..removeWhere((r) => jsonEncode(r) == version),
    );
  }

  static List<Map<String, dynamic>> _read(SharedPreferences prefs) {
    final saved = prefs.getString(queueKey);
    return saved == null
        ? []
        : List<Map<String, dynamic>>.from(jsonDecode(saved));
  }

  static Future<bool> _write(
    SharedPreferences prefs,
    List<Map<String, dynamic>> queue,
  ) => prefs.setString(queueKey, jsonEncode(queue));
}
