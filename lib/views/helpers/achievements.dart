import 'package:walk_algarve_app/views/helpers/translations_helper.dart';

enum BadgeTrack { distance, trails, reports }

enum BadgeTier { bronze, silver, gold }

/// One level of one badge track, as the API reports it.
class BadgeStatus {
  const BadgeStatus({
    required this.track,
    required this.tier,
    required this.goal,
    required this.progress,
    required this.unlockedAt,
  });

  final BadgeTrack track;
  final BadgeTier tier;
  final int goal;

  /// Kilometres for the distance track, a count for the others.
  final double progress;
  final DateTime? unlockedAt;

  bool get unlocked => unlockedAt != null;

  /// Identifies the badge in the sets of those already celebrated.
  String get key => '${track.name}:${tier.name}';

  /// Null for a track or tier this app version does not know.
  static BadgeStatus? tryParse(Map json) {
    final track = BadgeTrack.values.asNameMap()[json['track']];
    final tier = BadgeTier.values.asNameMap()[json['tier']];
    if (track == null || tier == null) return null;
    final unlockedAt = json['unlocked_at'];
    return BadgeStatus(
      track: track,
      tier: tier,
      goal: json['goal'] as int,
      progress: (json['progress'] as num).toDouble(),
      unlockedAt: unlockedAt == null
          ? null
          : DateTime.parse(unlockedAt as String),
    );
  }
}

/// A trail the user has completed, kept even if the trail is later removed.
class PassportStamp {
  const PassportStamp({
    required this.trailId,
    required this.trailName,
    required this.translations,
    required this.completedAt,
  });

  final int trailId;
  final String trailName;
  final List<Map> translations;
  final DateTime completedAt;

  factory PassportStamp.fromJson(Map json) => PassportStamp(
    trailId: json['trail_id'] as int,
    trailName: json['trail_name'] as String,
    translations: [
      for (final t in json['translations'] as List) Map.from(t as Map),
    ],
    completedAt: DateTime.parse(json['completed_at'] as String),
  );

  String name(String locale) => TranslationHelper.getValue(
    {
      'properties': {'name': trailName, 'translations': translations},
    },
    locale,
    'name',
    fallback: trailName,
  );
}

/// The reply of `GET /user/achievements/`.
class Achievements {
  const Achievements({
    required this.balance,
    required this.todayEarned,
    required this.dailyCap,
    required this.badges,
    required this.passport,
  });

  final int balance;
  final int todayEarned;
  final int dailyCap;
  final List<BadgeStatus> badges;

  /// Oldest stamp first.
  final List<PassportStamp> passport;

  /// Throws on anything else than the API's reply.
  factory Achievements.fromJson(Map json) {
    final today = json['today'] as Map;
    return Achievements(
      balance: json['balance'] as int,
      todayEarned: today['earned'] as int,
      dailyCap: today['cap'] as int,
      badges: [
        for (final badge in json['badges'] as List)
          ?BadgeStatus.tryParse(badge as Map),
      ],
      passport: [
        for (final stamp in json['passport'] as List)
          PassportStamp.fromJson(stamp as Map),
      ],
    );
  }

  bool get isEmpty =>
      balance == 0 && passport.isEmpty && !badges.any((b) => b.unlocked);

  List<BadgeStatus> track(BadgeTrack track) => [
    for (final tier in BadgeTier.values)
      ...badges.where((b) => b.track == track && b.tier == tier),
  ];
}

enum PointsKind { poiFirstVisit, trailCompletion, reportConfirmed, other }

class PointsEntry {
  const PointsEntry({
    required this.id,
    required this.kind,
    required this.points,
    required this.earnedAt,
    required this.trailId,
    required this.trailName,
  });

  final int id;
  final PointsKind kind;
  final int points;
  final DateTime earnedAt;
  final int? trailId;
  final String trailName;

  factory PointsEntry.fromJson(Map json) => PointsEntry(
    id: json['id'] as int,
    // A kind added to the API later still lists as points earned.
    kind: switch (json['kind']) {
      'poi_first_visit' => PointsKind.poiFirstVisit,
      'trail_completion' => PointsKind.trailCompletion,
      'report_confirmed' => PointsKind.reportConfirmed,
      _ => PointsKind.other,
    },
    points: json['points'] as int,
    earnedAt: DateTime.parse(json['earned_at'] as String),
    trailId: json['trail_id'] as int?,
    trailName: json['trail_name'] as String? ?? '',
  );
}

/// A page of the points ledger, newest first. [nextBefore] is the cursor of
/// the following page, null on the last.
class PointsPage {
  const PointsPage({required this.entries, required this.nextBefore});

  final List<PointsEntry> entries;
  final int? nextBefore;

  factory PointsPage.fromJson(Map json) => PointsPage(
    entries: [
      for (final entry in json['results'] as List)
        PointsEntry.fromJson(entry as Map),
    ],
    nextBefore: json['next_before'] as int?,
  );
}
