import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';

/// One walk of the history, completed or not.
class TrailWalk {
  const TrailWalk({
    required this.id,
    required this.trailId,
    required this.visitedAt,
    required this.completed,
    this.distanceKm,
    this.durationMin,
    this.rating,
    this.notes = '',
  });

  final Object? id;
  final Object? trailId;
  final DateTime visitedAt;
  final bool completed;
  final double? distanceKm;
  final int? durationMin;

  /// The user's own rating, from 1 to 5, and comment.
  final int? rating;
  final String notes;

  /// Null when the record has no usable start time.
  static TrailWalk? fromRecord(Map record) {
    final visitedAt = DateTime.tryParse('${record['visited_at']}');
    if (visitedAt == null) return null;
    final rating = int.tryParse('${record['rating']}');
    return TrailWalk(
      id: record['id'],
      trailId: record['trail'],
      visitedAt: visitedAt,
      completed: record['completed'] == true,
      // The API may send decimals as strings.
      distanceKm: double.tryParse('${record['distance_actual_km']}'),
      durationMin: num.tryParse('${record['duration_actual_min']}')?.round(),
      rating: rating != null && rating >= 1 && rating <= 5 ? rating : null,
      notes: (record['notes'] as Object?)?.toString().trim() ?? '',
    );
  }
}

/// The walks, newest first, with the trails they were on by id.
class TrailHistory {
  TrailHistory({required List<TrailWalk> walks, required this.trails})
    : walks = [...walks]
        ..sort((a, b) {
          final byDate = b.visitedAt.compareTo(a.visitedAt);
          if (byDate != 0) return byDate;
          final aId = int.tryParse('${a.id}');
          final bId = int.tryParse('${b.id}');
          if (aId != null && bId != null) return bId.compareTo(aId);
          return '${b.id}'.compareTo('${a.id}');
        });

  final List<TrailWalk> walks;
  final Map<String, Map> trails;

  String trailName(TrailWalk walk, String locale, String fallback) {
    final trail = trails['${walk.trailId}'];
    if (trail == null) return fallback;
    return TranslationHelper.getValue(
      trail,
      locale,
      'name',
      fallback: fallback,
    );
  }
}

enum HistoryStatus { loaded, offline, sessionExpired, failed }

/// [history] is null when nothing could be read, which offline means it was
/// never saved on this phone. A failed reading still carries the saved history.
class HistoryResult {
  const HistoryResult(this.status, [this.history]);

  final HistoryStatus status;
  final TrailHistory? history;
}

/// Reads the signed-in user's walk history, and keeps the last reading for
/// when the API can't be reached.
///
/// Walks still waiting on the phone to be sent are not part of it.
class TrailHistoryStore {
  TrailHistoryStore({required this.refreshToken});

  final Future<bool> Function() refreshToken;

  /// Holds every walk, unlike WalkStore's cache of completed ones only.
  static const cacheKey = 'cached_trail_history';

  Future<HistoryResult> load() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = signedInUserId(prefs);
    if (userId == null) return const HistoryResult(HistoryStatus.failed);

    final saved = _cached(prefs, userId);
    if (!await ConnectivityHelper.hasConnection()) {
      return HistoryResult(HistoryStatus.offline, saved);
    }

    try {
      final response = await _get('/users/$userId/history/');
      if (response.statusCode == 401 || response.statusCode == 403) {
        return const HistoryResult(HistoryStatus.sessionExpired);
      }
      if (response.statusCode != 200) {
        return HistoryResult(HistoryStatus.failed, saved);
      }

      // Throws on anything else, such as a Wi-Fi sign-in page. The reply
      // names no charset, and comments are UTF-8.
      final records = [
        for (final record
            in jsonDecode(utf8.decode(response.bodyBytes)) as List)
          Map<String, dynamic>.from(record as Map),
      ];
      final trails = await _trailNames(saved?.trails ?? const {}, records);
      final history = _build(records, trails);

      if (signedInUserId(prefs) == userId) {
        await prefs.setString(
          cacheKey,
          jsonEncode({
            'user_id': userId,
            'walks': records,
            'trails': trails,
          }),
        );
      }
      return HistoryResult(HistoryStatus.loaded, history);
    } on TimeoutException {
      return HistoryResult(HistoryStatus.offline, saved);
    } on http.ClientException {
      return HistoryResult(HistoryStatus.offline, saved);
    } catch (e) {
      DebugLogger.error('TrailHistoryStore', 'History not read', e);
      return HistoryResult(HistoryStatus.failed, saved);
    }
  }

  /// The trail list is heavy, so saved names are reused unless a walk is on a
  /// trail they don't have. A failing list leaves them as saved, never the
  /// history.
  Future<Map<String, Map>> _trailNames(
    Map<String, Map> saved,
    List<Map> records,
  ) async {
    final known = records.every(
      (r) => r['trail'] == null || saved.containsKey('${r['trail']}'),
    );
    if (saved.isNotEmpty && known) return saved;
    try {
      final response = await _get('/trails/');
      if (response.statusCode != 200) return saved;
      final decoded = jsonDecode(response.body);
      final trails = decoded is Map ? decoded['features'] : decoded;
      return {
        for (final trail in trails as List)
          if (trail is Map && trail['id'] != null)
            '${trail['id']}': _nameOnly(trail),
      };
    } catch (e) {
      DebugLogger.error('TrailHistoryStore', 'Trail names not read', e);
      return saved;
    }
  }

  /// Keeps the saved copy small: the trail list carries whole routes.
  static Map _nameOnly(Map trail) {
    final properties = (trail['properties'] as Map?) ?? const {};
    final translations = properties['translations'];
    return {
      'properties': {
        'name': properties['name'],
        if (translations is List)
          // Untyped, as decoded JSON is, which TranslationHelper relies on.
          'translations': <dynamic>[
            for (final t in translations)
              if (t is Map) {'language': t['language'], 'name': t['name']},
          ],
      },
    };
  }

  static TrailHistory _build(List<Map> records, Map<String, Map> trails) =>
      TrailHistory(
        walks: [for (final record in records) ?_walk(record)],
        trails: trails,
      );

  static TrailWalk? _walk(Map record) {
    final walk = TrailWalk.fromRecord(record);
    if (walk == null) {
      DebugLogger.warn(
        'TrailHistoryStore',
        'Skipped walk ${record['id']}: no usable visited_at',
      );
    }
    return walk;
  }

  /// The history as last saved for [userId], or null if none was.
  static TrailHistory? _cached(SharedPreferences prefs, Object? userId) {
    final saved = prefs.getString(cacheKey);
    if (saved == null) return null;
    try {
      final cached = jsonDecode(saved);
      if (cached['user_id'] != userId) return null;
      return _build(
        [for (final r in cached['walks'] as List) Map.from(r as Map)],
        {
          for (final e in (cached['trails'] as Map).entries)
            '${e.key}': e.value as Map,
        },
      );
    } catch (_) {
      return null;
    }
  }

  Future<http.Response> _get(String path) => sendAuthorized(
    (headers) => http.get(
      Uri.parse('${dotenv.env['API_BASE_URL']!}$path'),
      headers: headers,
    ),
    refreshToken,
  );
}
