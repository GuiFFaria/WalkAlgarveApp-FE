import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/screens/achievements/badge_style.dart';

/// Congratulates the user on a badge just unlocked, until they close it.
Future<void> showBadgeCelebration(BuildContext context, BadgeStatus badge) =>
    showDialog<void>(
      context: context,
      builder: (_) => BadgeCelebration(badge: badge),
    );

class BadgeCelebration extends StatelessWidget {
  const BadgeCelebration({super.key, required this.badge});

  final BadgeStatus badge;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return AlertDialog(
      icon: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (context, scale, child) => Transform.scale(
          scale: scale,
          child: Opacity(opacity: scale.clamp(0.0, 1.0), child: child),
        ),
        child: CircleAvatar(
          radius: 44,
          backgroundColor: badge.tierColor,
          child: Icon(badge.trackIcon, size: 44, color: Colors.white),
        ),
      ),
      title: Text(t.badge_celebration_title, textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            badge.trackName(t),
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            badge.tierName(t),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: badge.tierColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.badge_celebration_close),
        ),
      ],
      actionsAlignment: MainAxisAlignment.center,
    );
  }
}
