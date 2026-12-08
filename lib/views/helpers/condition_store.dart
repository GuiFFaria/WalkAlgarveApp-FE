import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:walk_algarve_app/views/helpers/authorized_request.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/debug_helper.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

enum ConditionTag { good, muddy, overgrown, obstacle, other }

/// A walker's report on the state of a trail.
class ConditionReport {
  const ConditionReport({
    required this.id,
    required this.tag,
    required this.note,
    required this.author,
    required this.authorHidden,
    required this.createdAt,
    required this.isOwn,
    required this.stillThereCount,
    required this.myVote,
    required this.flagged,
  });

  final int id;
  final ConditionTag tag;
  final String note;
  final String author;
  final bool authorHidden;
  final DateTime createdAt;
  final bool isOwn;
  final int stillThereCount;

  /// `still_there`, `resolved` or null.
  final String? myVote;
  final bool flagged;

  /// Throws on anything else than a report of the API.
  factory ConditionReport.fromJson(Map json) => ConditionReport(
    id: json['id'] as int,
    // A tag added to the API later still reads as a problem.
    tag:
        ConditionTag.values.asNameMap()[json['tag'] as String] ??
        ConditionTag.other,
    note: json['note'] as String? ?? '',
    author: json['author'] as String,
    authorHidden: json['author_hidden'] == true,
    createdAt: DateTime.parse(json['created_at'] as String),
    isOwn: json['is_own'] == true,
    stillThereCount: json['still_there_count'] as int? ?? 0,
    myVote: json['my_vote'] as String?,
    flagged: json['flagged'] == true,
  );
}

enum ConditionsStatus { loaded, offline, failed }

/// Unless [status] is loaded, [reports] are those saved on the phone, and null
/// if the trail's were never read.
class ConditionsResult {
  const ConditionsResult(this.status, this.reports);

  final ConditionsStatus status;
  final List<ConditionReport>? reports;
}

/// The reply to publishing, answering or flagging.
enum ConditionOutcome {
  done,
  offline,
  signedOut,
  noRecentWalk,
  reportFlagged,
  ownReport,
  alreadyVoted,
  alreadyFlagged,
  gone,
  rateLimited,
  failed,
}

/// Reads and sends trail condition reports. Nothing is queued: a report made
/// later could describe a trail that has changed.
class ConditionStore {
  ConditionStore({required this.refreshToken});

  final Future<bool> Function() refreshToken;

  static const _prefix = 'cached_conditions_';

  /// The server's limit, counted in code points.
  static const maxNoteLength = 500;

  /// The most the API lists.
  static const listLimit = 100;

  static const _timeout = Duration(seconds: 15);

  /// The saved reports say what the account answered, so they leave with it.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      if (key.startsWith(_prefix)) await prefs.remove(key);
    }
  }

  Future<ConditionsResult> load(Object? trailId) async {
    var status = ConditionsStatus.failed;
    try {
      if (!await ConnectivityHelper.hasConnection()) {
        return await _saved(ConditionsStatus.offline, trailId);
      }
      final prefs = await SharedPreferences.getInstance();
      final userId = signedInUserId(prefs);
      var response = await sendAuthorized(
        (headers) => http.get(_url(trailId), headers: headers),
        refreshToken,
      );
      // Reading is public, so a session that has ended doesn't prevent it.
      if (response.statusCode == 401) {
        response = await http.get(_url(trailId)).timeout(_timeout);
      }
      if (response.statusCode == 200) {
        final body = utf8.decode(response.bodyBytes);
        final reports = _parse(body);
        if (signedInUserId(prefs) == userId) {
          await prefs.setString('$_prefix$trailId', body);
        }
        return ConditionsResult(ConditionsStatus.loaded, reports);
      }
    } on TimeoutException {
      status = ConditionsStatus.offline;
    } on http.ClientException {
      status = ConditionsStatus.offline;
    } catch (e) {
      DebugLogger.error('ConditionStore', 'Reports not read', e);
    }
    return _saved(status, trailId);
  }

  Future<ConditionOutcome> publish(
    Object? trailId, {
    required ConditionTag tag,
    required String note,
  }) async {
    // Only a walk the API knows of allows a report.
    try {
      if (await ConnectivityHelper.hasConnection()) {
        await WalkStore(refreshToken: refreshToken).sync();
      }
    } catch (e) {
      DebugLogger.error('ConditionStore', 'Walks not sent', e);
    }
    return _post(_url(trailId), {'tag': tag.name, 'note': note});
  }

  Future<ConditionOutcome> vote(int reportId, {required bool stillThere}) =>
      _post(_reportUrl(reportId, 'vote'), {
        'answer': stillThere ? 'still_there' : 'resolved',
      });

  Future<ConditionOutcome> flag(int reportId) =>
      _post(_reportUrl(reportId, 'flag'), const {});

  Future<ConditionOutcome> _post(Uri url, Map<String, dynamic> body) async {
    try {
      if (!await ConnectivityHelper.hasConnection()) {
        return ConditionOutcome.offline;
      }
      final response = await sendAuthorized(
        (headers) => http.post(url, headers: headers, body: jsonEncode(body)),
        refreshToken,
      );
      return _outcome(response);
    } on TimeoutException {
      return ConditionOutcome.offline;
    } on http.ClientException {
      return ConditionOutcome.offline;
    } catch (e) {
      DebugLogger.error('ConditionStore', 'Not sent', e);
      return ConditionOutcome.failed;
    }
  }

  static ConditionOutcome _outcome(http.Response response) {
    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    final code = json is Map ? json['code'] : null;
    return switch (response.statusCode) {
      // Other replies, such as a Wi-Fi sign-in page, are not a report.
      201 when json is Map && json['id'] is int => ConditionOutcome.done,
      401 => ConditionOutcome.signedOut,
      403 when code == 'no_recent_walk' => ConditionOutcome.noRecentWalk,
      403 when code == 'report_flagged' => ConditionOutcome.reportFlagged,
      403 when code == 'own_report' => ConditionOutcome.ownReport,
      404 => ConditionOutcome.gone,
      409 when code == 'already_voted' => ConditionOutcome.alreadyVoted,
      409 when code == 'already_flagged' => ConditionOutcome.alreadyFlagged,
      429 => ConditionOutcome.rateLimited,
      _ => ConditionOutcome.failed,
    };
  }

  static Future<ConditionsResult> _saved(
    ConditionsStatus status,
    Object? trailId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final body = prefs.getString('$_prefix$trailId');
      return ConditionsResult(status, body == null ? null : _parse(body));
    } catch (e) {
      DebugLogger.error('ConditionStore', 'Saved reports not read', e);
      return ConditionsResult(status, null);
    }
  }

  static List<ConditionReport> _parse(String body) => [
    for (final report in jsonDecode(body) as List)
      ConditionReport.fromJson(report as Map),
  ];

  static Uri _url(Object? trailId) =>
      Uri.parse('${dotenv.env['API_BASE_URL']!}/trails/$trailId/conditions/');

  static Uri _reportUrl(int reportId, String action) =>
      Uri.parse('${dotenv.env['API_BASE_URL']!}/conditions/$reportId/$action/');
}
