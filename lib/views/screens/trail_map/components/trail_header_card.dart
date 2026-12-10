import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/utils/trail_helper.dart';
import 'package:walk_algarve_app/utils/translations_helper.dart';
import 'package:walk_algarve_app/utils/walk_format.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// The trail's name and facts, shown before the walk starts.
class TrailInfoCard extends StatelessWidget {
  final Map<String, dynamic> trail;

  const TrailInfoCard({super.key, required this.trail});

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final text = Theme.of(context).textTheme;
    final facts = [
      TrailHelper.distance(trail, locale),
      TrailHelper.duration(trail, locale),
      TrailHelper.type(trail),
      TrailHelper.difficulty(trail, translations),
    ].nonNulls.join(' · ');

    return _HeaderCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            TranslationHelper.getValue(trail, locale, 'name'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium,
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(facts, style: text.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// Distance and time of the walk in progress.
class TrailProgressCard extends StatelessWidget {
  final Map<String, dynamic> trail;
  final double coveredKm;
  final Duration elapsed;

  const TrailProgressCard({
    super.key,
    required this.trail,
    required this.coveredKm,
    required this.elapsed,
  });

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = theme.colorScheme;
    final total = TrailHelper.distance(trail, locale);
    final totalKm =
        (trail['properties']['distance_km'] as num?)?.toDouble() ?? 0;
    final value = text.titleLarge?.copyWith(
      fontSize: 22,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return _HeaderCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final label in [
                translations.trail_progress,
                translations.trail_time,
              ])
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: WalkFormat.distance(coveredKm, locale),
                        style: value?.copyWith(color: colors.primary),
                      ),
                      if (total != null)
                        TextSpan(
                          text: ' ${translations.trail_progress_total(total)}',
                          style: text.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(_clock(elapsed), style: value),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: totalKm > 0 ? (coveredKm / totalKm).clamp(0.0, 1.0) : 0,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            color: colors.primary,
            backgroundColor: colors.surfaceContainerHighest,
          ),
        ],
      ),
    );
  }

  static String _clock(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final time =
        '${two(d.inMinutes.remainder(60))}:'
        '${two(d.inSeconds.remainder(60))}';
    return d.inHours > 0 ? '${two(d.inHours)}:$time' : time;
  }
}

class _HeaderCard extends StatelessWidget {
  final Widget child;

  const _HeaderCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: ShapeDecoration(
        color: colors.surface,
        shape: AppTheme.corners(
          18,
          side: BorderSide(color: colors.outlineVariant),
        ),
        shadows: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}
