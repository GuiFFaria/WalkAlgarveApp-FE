import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/screen_header/screen_header_widget.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/services/debug_helper.dart';
import 'package:walk_algarve_app/utils/translations_helper.dart';

import 'package:walk_algarve_app/views/screens/compass/components/compass_dial.dart';
import 'package:walk_algarve_app/views/screens/compass/helpers/compass_math.dart';
import 'package:walk_algarve_app/models/compass_target.dart';
import 'package:walk_algarve_app/views/screens/compass/helpers/heading_source.dart';

class CompassScreen extends StatefulWidget {
  /// A phone without the sensor may simply never send a heading.
  static const sensorTimeout = Duration(seconds: 3);

  /// How long readings may stop before the last one is no longer believed. Long
  /// enough for iOS, which sends nothing while the heading holds still.
  static const staleAfter = Duration(seconds: 10);

  /// Followed rather than read here, so the walk keeps one location stream.
  final ValueListenable<CompassTarget> target;
  final HeadingSource headingSource;

  const CompassScreen({
    super.key,
    required this.target,
    this.headingSource = const DeviceHeadingSource(),
  });

  @override
  State<CompassScreen> createState() => _CompassScreenState();
}

/// [degrees] is null both while waiting and when there is no heading to show.
typedef _Heading = ({double? degrees, bool unavailable});

class _CompassScreenState extends State<CompassScreen>
    with WidgetsBindingObserver {
  final _heading = ValueNotifier<_Heading>((degrees: null, unavailable: false));
  StreamSubscription<double?>? _headings;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // In landscape iOS offsets its "no heading" value, which then looks real.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _listen();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _stopListening();
    } else if (state == AppLifecycleState.resumed && _headings == null) {
      // The last heading stays up until the first new one.
      _listen();
    }
  }

  void _listen() {
    _watch();
    _headings = widget.headingSource.headings().listen(
      (degrees) {
        _show(degrees);
        degrees == null ? _timeout?.cancel() : _watch();
      },
      onError: (Object error) {
        DebugLogger.error("Compass", "Heading stream", error);
        _timeout?.cancel();
        _show(null);
      },
    );
  }

  /// Gives up on the sensor if no reading follows soon.
  void _watch() {
    _timeout?.cancel();
    _timeout = Timer(
      _heading.value.degrees == null
          ? CompassScreen.sensorTimeout
          : CompassScreen.staleAfter,
      () => _show(null),
    );
  }

  void _stopListening() {
    _timeout?.cancel();
    _headings?.cancel();
    _headings = null;
  }

  void _show(double? degrees) {
    _heading.value = (degrees: degrees, unavailable: degrees == null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopListening();
    // The app sets no orientations of its own, so this restores its default.
    SystemChrome.setPreferredOrientations([]);
    _heading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The map under this screen may have asked for light status bar icons.
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ScreenHeaderWidget(
                title: translations.compass_title,
                leading: SquareIconButtonWidget(
                  icon: Icons.chevron_left,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: ValueListenableBuilder<CompassTarget>(
                    valueListenable: widget.target,
                    builder: (context, target, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ValueListenableBuilder<_Heading>(
                          valueListenable: _heading,
                          builder: (context, heading, _) =>
                              _buildHeading(context, heading, target),
                        ),
                        const SizedBox(height: 16),
                        _buildDetails(context, target),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeading(
    BuildContext context,
    _Heading heading,
    CompassTarget target,
  ) {
    final translations = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final degrees = heading.degrees;

    if (heading.unavailable) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Icon(
              Icons.explore_off_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                // iOS needs a location before it gives a heading.
                target.position == null
                    ? translations.compass_needs_location
                    : translations.compass_unavailable,
                textAlign: TextAlign.center,
                style: text.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }
    if (degrees == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 96),
        child: Center(
          child: CircularProgressIndicator(
            semanticsLabel: translations.compass_reading,
          ),
        ),
      );
    }

    final point = compassPoint(degrees);
    final name = translations.compass_direction_name(point);
    final position = target.position;
    final next = target.next;
    final bearing = position == null || next == null
        ? null
        : bearingBetween(position, next.location);
    // Read aloud in steps: every degree would be a new announcement.
    final spoken = coarseDegrees(degrees).toDouble();
    final description = [
      translations.compass_dial_label(
        spoken.round(),
        translations.compass_direction_name(compassPoint(spoken)),
      ),
      if (bearing != null)
        translations.compass_dial_point_label(
          next!.letter,
          coarseDegrees(bearing),
        ),
    ].join(' ');

    return Column(
      children: [
        // The dial's description already says this.
        ExcludeSemantics(
          child: Column(
            children: [
              Text(
                '${wholeDegrees(degrees)}°',
                style: text.headlineMedium?.copyWith(
                  fontSize: 52,
                  height: 1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '$name (${translations.compass_direction_short(point)})',
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          image: true,
          label: description,
          child: CompassDial(
            heading: degrees,
            cardinals: [
              for (final cardinal in ['n', 'e', 's', 'w'])
                translations.compass_direction_short(cardinal),
            ],
            bearing: bearing,
            letter: next?.letter,
          ),
        ),
      ],
    );
  }

  Widget _buildDetails(BuildContext context, CompassTarget target) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = theme.colorScheme;
    final position = target.position;
    final next = target.next;

    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          if (next != null) ...[
            _DetailRow(
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: colors.secondary,
                foregroundColor: colors.onSecondary,
                child: Text(
                  next.letter,
                  style: text.titleMedium?.copyWith(color: colors.onSecondary),
                ),
              ),
              label: translations.compass_next_point,
              value: TranslationHelper.getValue(
                next.poi,
                locale,
                'name',
                fallback: translations.poi_default_name,
              ),
              trailing: position == null
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatStraightDistance(
                            metresBetween(position, next.location),
                            locale,
                          ),
                          style: text.titleMedium,
                        ),
                        Text(
                          translations.compass_straight_line,
                          textAlign: TextAlign.end,
                          style: text.bodySmall,
                        ),
                      ],
                    ),
            ),
            const Divider(height: 1),
          ],
          _DetailRow(
            leading: Icon(Icons.location_on_outlined, color: colors.primary),
            label: translations.compass_your_coordinates,
            value: position == null
                ? translations.compass_no_location
                : formatCoordinates(position, locale, translations),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final Widget leading;
  final String label;
  final String value;
  final Widget? trailing;

  const _DetailRow({
    required this.leading,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(width: 32, child: Center(child: leading)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: text.bodySmall),
                  Text(
                    value,
                    style: text.titleMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: trailing,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
