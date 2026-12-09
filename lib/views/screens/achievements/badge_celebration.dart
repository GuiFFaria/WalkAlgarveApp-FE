import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/screens/achievements/badge_style.dart';

/// Congratulates the user on a badge just unlocked, on a page of its own that
/// completes when it is left. [onViewAchievements] opens the achievements
/// screen in its place; without it the button just closes the page.
Future<void> showBadgeCelebration(
  BuildContext context,
  BadgeStatus badge, {
  VoidCallback? onViewAchievements,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) =>
        BadgeCelebration(badge: badge, onViewAchievements: onViewAchievements),
  ),
);

class BadgeCelebration extends StatelessWidget {
  const BadgeCelebration({
    super.key,
    required this.badge,
    this.onViewAchievements,
  });

  final BadgeStatus badge;
  final VoidCallback? onViewAchievements;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.elasticOut,
                        builder: (context, scale, child) => Transform.scale(
                          scale: scale,
                          child: Opacity(
                            opacity: scale.clamp(0.0, 1.0),
                            child: child,
                          ),
                        ),
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badge.tierColor.withValues(alpha: 0.18),
                            border: Border.all(
                              color: badge.tierColor,
                              width: 6,
                            ),
                          ),
                          child: Icon(
                            badge.trackIcon,
                            size: 48,
                            color: badge.tierColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        t.badge_celebration_title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t.badge_celebration_line(
                          badge.trackName(t),
                          badge.tierName(t),
                          badge.achievement(t),
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed:
                      onViewAchievements ?? () => Navigator.of(context).pop(),
                  child: Text(t.badge_celebration_view),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
