import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';

/// A finished walk, ready to be saved to the user's trail history.
class Walk {
  Walk({
    required this.trailId,
    required this.startedAt,
    required this.endedAt,
    required this.distanceKm,
    required this.visitedPoiIds,
    required this.completed,
    this.rating,
    this.notes = '',
    String? clientUuid,
  }) : clientUuid = clientUuid ?? const Uuid().v4();

  final Object? trailId;
  final DateTime startedAt;
  final DateTime endedAt;
  final double distanceKm;
  final Iterable<Object?> visitedPoiIds;

  /// Whether the walk reached the end of the trail.
  final bool completed;
  final int? rating;
  final String notes;

  /// Lets the API recognise a walk it receives twice.
  final String clientUuid;

  /// The same walk, with what the user thought of it.
  Walk rated({required int? rating, required String notes}) => Walk(
    trailId: trailId,
    startedAt: startedAt,
    endedAt: endedAt,
    distanceKm: distanceKm,
    visitedPoiIds: visitedPoiIds,
    completed: completed,
    rating: rating,
    notes: notes,
    clientUuid: clientUuid,
  );

  Map<String, dynamic> toJson() => {
    'trail': trailId,
    'client_uuid': clientUuid,
    // Without the UTC marker the API would read local time as UTC.
    'visited_at': startedAt.toUtc().toIso8601String(),
    'ended_at': endedAt.toUtc().toIso8601String(),
    'duration_actual_min': endedAt.difference(startedAt).inMinutes,
    'distance_actual_km': double.parse(distanceKm.toStringAsFixed(3)),
    'pois_visited': visitedPoiIds.toList(),
    'completed': completed,
    if (rating != null) 'rating': rating,
    if (notes.isNotEmpty) 'notes': notes,
  };
}

/// What the user's completed walks add up to.
class WalkTotals {
  const WalkTotals({required this.distanceKm, required this.duration});

  final double distanceKm;
  final Duration duration;
}

/// Keeps finished walks on the phone until the API confirms them, along with
/// the completed ones it already has.
class WalkStore {
  WalkStore({required this.refreshToken});

  final Future<bool> Function() refreshToken;

  static const _key = 'pending_walks';
  static const _historyKey = 'cached_walk_history';
  static const _timeout = Duration(seconds: 15);

  /// Shared by every instance, so a walk is never sent twice at once, and a
  /// reading of the history can't miss one being sent.
  static Future<void>? _busy;

  /// Queues a walk, replacing any waiting version of it.
  Future<void> add(Walk walk) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = _userId(prefs);
    if (userId == null || walk.trailId == null) {
      DebugLogger.warn('WalkStore', 'Missing user or trail id');
      return;
    }
    final queue = _read(prefs);
    final entry = {...walk.toJson(), 'user_id': userId};
    final index = queue.indexWhere((w) => w['client_uuid'] == walk.clientUuid);
    index < 0 ? queue.add(entry) : queue[index] = entry;
    await _write(prefs, queue);
  }

  /// Sends the signed-in user's waiting walks, stopping if none can go out.
  Future<void> sync() => _oneAtATime(() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = _userId(prefs);
    for (final walk in _read(prefs).where((w) => w['user_id'] == userId)) {
      if (!await _send(walk)) return;
    }
  });

  /// Reads the completed walks from the API and keeps them for offline use.
  Future<void> refreshHistory() => _oneAtATime(() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = _userId(prefs);
    if (userId == null) return;

    try {
      final response = await _authorized(
        (headers) => http.get(_historyUrl(userId), headers: headers),
      );
      if (response.statusCode != 200) return;

      // Throws on anything else, such as a Wi-Fi sign-in page.
      final records = jsonDecode(response.body) as List;
      // The user may have signed out meanwhile.
      if (_userId(prefs) != userId) return;
      await _writeHistory(prefs, userId, [
        for (final record in records)
          if (record['completed'] == true) _summary(record),
      ]);
    } catch (e) {
      DebugLogger.error('WalkStore', 'History not read', e);
    }
  });

  /// Adds up the completed walks last read and those still waiting. Null if the
  /// history was never read, as the sum would leave walks out.
  Future<WalkTotals?> totals() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = _userId(prefs);
    final read = _readHistory(prefs, userId);
    if (read == null) return null;

    final readIds = {for (final walk in read) walk['client_uuid']};
    final walks = [
      ...read,
      ..._read(prefs).where(
        (w) =>
            w['user_id'] == userId &&
            w['completed'] == true &&
            !readIds.contains(w['client_uuid']),
      ),
    ];

    var km = 0.0;
    var minutes = 0;
    for (final walk in walks) {
      km += (walk['distance_actual_km'] as num?)?.toDouble() ?? 0;
      minutes += (walk['duration_actual_min'] as num?)?.toInt() ?? 0;
    }
    return WalkTotals(
      distanceKm: km,
      duration: Duration(minutes: minutes),
    );
  }

  /// False when the walks that follow couldn't be sent either.
  Future<bool> _send(Map<String, dynamic> walk) async {
    final history = _historyUrl(walk['user_id']);
    final details = {...walk}..remove('user_id');

    try {
      var response = await _authorized(
        (headers) =>
            http.post(history, headers: headers, body: jsonEncode(details)),
      );

      // An earlier attempt created the record, which the API leaves unchanged.
      final existing = response.statusCode == 200
          ? _recordId(response, walk)
          : null;
      if (existing != null) {
        details
          ..remove('trail')
          ..remove('client_uuid')
          ..remove('visited_at');
        response = await _authorized(
          (headers) => http.patch(
            history.resolve('$existing/'),
            headers: headers,
            body: jsonEncode(details),
          ),
        );
      }

      final status = response.statusCode;
      if (status == 401 || status == 403) return false;

      // Anything else, such as a Wi-Fi sign-in page, confirms nothing.
      final saved =
          (status == 200 || status == 201) && _recordId(response, walk) != null;
      final refused =
          status >= 400 && status < 500 && status != 408 && status != 429;
      if (refused) {
        DebugLogger.error('WalkStore', 'Walk refused: $status');
      }
      if (saved) await _remember(walk);
      if (saved || refused) await _remove(walk);
      return true;
    } catch (e) {
      DebugLogger.error('WalkStore', 'Send failed', e);
      return false;
    }
  }

  /// Retries once with a renewed token, since the old one lasts an hour.
  Future<http.Response> _authorized(
    Future<http.Response> Function(Map<String, String> headers) request,
  ) async {
    Future<http.Response> attempt() async {
      final prefs = await SharedPreferences.getInstance();
      final token =
          prefs.getString('auth_token')?.replaceAll('"', '').trim() ?? '';
      return request({
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      }).timeout(_timeout);
    }

    final response = await attempt();
    if (response.statusCode == 401 && await refreshToken()) {
      return attempt();
    }
    return response;
  }

  static int? _recordId(http.Response response, Map<String, dynamic> walk) {
    try {
      final record = jsonDecode(response.body);
      final id = record['id'];
      return record['client_uuid'] == walk['client_uuid'] && id is int
          ? id
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Reads again, as the queue may have changed while the request was out. A
  /// walk that has since gained a rating stays, to be sent again.
  Future<void> _remove(Map<String, dynamic> sent) async {
    final prefs = await SharedPreferences.getInstance();
    final version = jsonEncode(sent);
    await _write(
      prefs,
      _read(prefs)..removeWhere((w) => jsonEncode(w) == version),
    );
  }

  /// Counts a walk the API now has, without waiting for the next reading.
  Future<void> _remember(Map<String, dynamic> walk) async {
    final prefs = await SharedPreferences.getInstance();
    final read = _readHistory(prefs, walk['user_id']);
    if (read == null || walk['completed'] != true) return;

    read.removeWhere((w) => w['client_uuid'] == walk['client_uuid']);
    await _writeHistory(prefs, walk['user_id'], [...read, _summary(walk)]);
  }

  Future<void> _oneAtATime(Future<void> Function() action) async {
    while (_busy != null) {
      await _busy;
    }
    final done = Completer<void>();
    _busy = done.future;
    try {
      await action();
    } finally {
      _busy = null;
      done.complete();
    }
  }

  static Uri _historyUrl(Object? userId) =>
      Uri.parse('${dotenv.env['API_BASE_URL']!}/users/$userId/history/');

  /// The parts of a walk that the totals need.
  static Map<String, dynamic> _summary(dynamic walk) => {
    'client_uuid': walk['client_uuid'],
    'distance_actual_km': walk['distance_actual_km'],
    'duration_actual_min': walk['duration_actual_min'],
  };

  static List<Map<String, dynamic>>? _readHistory(
    SharedPreferences prefs,
    Object? userId,
  ) {
    final saved = prefs.getString(_historyKey);
    if (saved == null) return null;
    final history = jsonDecode(saved);
    return history['user_id'] == userId
        ? List<Map<String, dynamic>>.from(history['walks'])
        : null;
  }

  static Future<void> _writeHistory(
    SharedPreferences prefs,
    Object? userId,
    List<Map<String, dynamic>> walks,
  ) => prefs.setString(
    _historyKey,
    jsonEncode({'user_id': userId, 'walks': walks}),
  );

  static Object? _userId(SharedPreferences prefs) {
    final user = prefs.getString('user');
    return user == null ? null : jsonDecode(user)['id'];
  }

  static List<Map<String, dynamic>> _read(SharedPreferences prefs) {
    final saved = prefs.getString(_key);
    return saved == null
        ? []
        : List<Map<String, dynamic>>.from(jsonDecode(saved));
  }

  static Future<void> _write(
    SharedPreferences prefs,
    List<Map<String, dynamic>> queue,
  ) => prefs.setString(_key, jsonEncode(queue));
}
