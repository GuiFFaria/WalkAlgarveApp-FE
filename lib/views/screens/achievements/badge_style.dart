import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';

/// How a badge is named and drawn, shared by the list and the celebration.
extension BadgeStyle on BadgeStatus {
  Color get tierColor => switch (tier) {
    BadgeTier.bronze => const Color(0xFFB26B3A),
    BadgeTier.silver => const Color(0xFF8A97A0),
    BadgeTier.gold => const Color(0xFFD9A400),
  };

  IconData get trackIcon => track.icon;

  String trackName(AppLocalizations t) => track.label(t);

  String tierName(AppLocalizations t) => tier.label(t);

  /// What the user did to earn the badge, for a sentence after its name.
  String achievement(AppLocalizations t) => switch (track) {
    BadgeTrack.distance => t.badge_achievement_distance(goal),
    BadgeTrack.trails => t.badge_achievement_trails(goal),
    BadgeTrack.reports => t.badge_achievement_reports(goal),
  };
}

extension BadgeTrackStyle on BadgeTrack {
  IconData get icon => switch (this) {
    BadgeTrack.distance => Icons.directions_walk,
    BadgeTrack.trails => Icons.route,
    BadgeTrack.reports => Icons.fact_check_outlined,
  };

  String label(AppLocalizations t) => switch (this) {
    BadgeTrack.distance => t.badge_track_distance,
    BadgeTrack.trails => t.badge_track_trails,
    BadgeTrack.reports => t.badge_track_reports,
  };
}

extension BadgeTierStyle on BadgeTier {
  String label(AppLocalizations t) => switch (this) {
    BadgeTier.bronze => t.badge_tier_bronze,
    BadgeTier.silver => t.badge_tier_silver,
    BadgeTier.gold => t.badge_tier_gold,
  };
}
