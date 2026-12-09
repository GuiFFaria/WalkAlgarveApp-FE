import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/map_attribution.dart';
import 'package:walk_algarve_app/utils/map_imagery.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/map_round_button.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/trail_header_card.dart';

/// The imagery credit, which the map must always show.
class ImageryAttribution extends StatelessWidget {
  const ImageryAttribution({super.key, required this.imagery});

  final MapImagery imagery;

  @override
  Widget build(BuildContext context) =>
      MapAttribution(text: imagery.attribution(AppLocalizations.of(context)!));
}

/// Back button and the trail card, which shows progress once walking.
class TrailMapHeader extends StatelessWidget {
  const TrailMapHeader({
    super.key,
    required this.trail,
    required this.started,
    required this.coveredKm,
    required this.elapsed,
    required this.imagery,
    required this.popupVisible,
  });

  final dynamic trail;
  final bool started;
  final double coveredKm;
  final Duration elapsed;
  final MapImagery imagery;
  final bool popupVisible;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SquareIconButtonWidget(
                    icon: Icons.chevron_left,
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: started
                        ? TrailProgressCard(
                            trail: trail,
                            coveredKm: coveredKm,
                            elapsed: elapsed,
                          )
                        : TrailInfoCard(trail: trail),
                  ),
                ],
              ),
              // Walking moves it to the bottom, unless a point covers that.
              if (!started || popupVisible) ...[
                const SizedBox(height: 12),
                ImageryAttribution(imagery: imagery),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Conditions, compass and, once walking, the credit and the finish button.
class TrailMapBottomControls extends StatelessWidget {
  const TrailMapBottomControls({
    super.key,
    required this.started,
    required this.imagery,
    required this.onConditions,
    required this.onCompass,
    required this.onFinish,
  });

  final bool started;
  final MapImagery imagery;
  final VoidCallback onConditions;
  final VoidCallback onCompass;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: MapRoundButton(
                icon: Icons.report_outlined,
                tooltip: translations.condition_reports,
                onPressed: onConditions,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: MapRoundButton(
                tooltip: translations.compass_open,
                onPressed: onCompass,
              ),
            ),
            if (started) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ImageryAttribution(imagery: imagery),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: onFinish,
                icon: const Icon(Icons.outlined_flag),
                label: Text(translations.finish_trail_button),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
