import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/components/info_chip/info_chip_widget.dart';
import 'package:walk_algarve_app/views/components/photo_placeholder/photo_placeholder_widget.dart';
import 'package:walk_algarve_app/views/components/square_icon_button/square_icon_button_widget.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/utils/app_routes.dart';
import 'package:walk_algarve_app/utils/trail_helper.dart';
import 'package:walk_algarve_app/utils/translations_helper.dart';
import 'package:walk_algarve_app/views/screens/trail_details/components/conditions_section.dart';
import 'package:walk_algarve_app/views/screens/trail_details/components/offline_map_section.dart';
import 'package:walk_algarve_app/views/screens/trail_details/components/trail_fact_tiles.dart';
import 'package:walk_algarve_app/views/screens/trail_map/trail_map_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_reviews/trail_reviews_screen.dart';

class TrailDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> trail;

  const TrailDetailsScreen({super.key, required this.trail});

  @override
  State<TrailDetailsScreen> createState() => _TrailDetailsScreenState();
}

class _TrailDetailsScreenState extends State<TrailDetailsScreen> {
  Map<String, dynamic> get trail => widget.trail;

  static const _photoHeight = 300.0;

  /// How far the details panel covers the bottom of the photo.
  static const _overlap = 28.0;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    // Rebuilds on return, as a screen above may have changed the review summary.
    ModalRoute.isCurrentOf(context);

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _photoHeight,
            child: _buildPhoto(context),
          ),
          // Only the panel scrolls, so text never runs under the status bar.
          Positioned.fill(
            top: _photoHeight - _overlap,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(_overlap),
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: _buildDetails(context),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: SquareIconButtonWidget(
                  icon: Icons.chevron_left,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: FilledButton.icon(
            onPressed: () => pushScreen(context, TrailMapScreen(trail: trail)),
            icon: const Icon(Icons.map_outlined),
            label: Text(translations.view_map),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoto(BuildContext context) {
    final photo = TrailHelper.photo(trail);
    final placeholder = PhotoPlaceholderWidget(
      caption: AppLocalizations.of(context)!.trail_photo,
    );
    if (photo.isEmpty) return placeholder;

    return Image.network(
      photo,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const CenteredSpinner(),
      errorBuilder: (_, __, ___) => placeholder,
    );
  }

  Widget _buildDetails(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = context.watch<LocaleProvider>().locale.languageCode;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final distance = TrailHelper.distance(trail, locale);
    final duration = TrailHelper.duration(trail, locale);
    final type = TrailHelper.type(trail);
    final difficulty = TrailHelper.difficulty(trail, translations);
    final bikeFriendly = TrailHelper.bikeFriendly(trail);

    final facts = [
      if (distance != null) (Icons.route, distance),
      if (duration != null) (Icons.schedule, duration),
      if (type != null)
        (
          TrailHelper.isCircular(trail) ? Icons.loop : Icons.arrow_forward,
          type,
        ),
      if (difficulty != null) (Icons.terrain, difficulty),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          TranslationHelper.getValue(
            trail,
            locale,
            "name",
            fallback: translations.untitled_trail,
          ),
          style: theme.textTheme.titleLarge?.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 14),
        if (facts.isNotEmpty) ...[
          TrailFactTiles(facts: facts),
          const SizedBox(height: 14),
        ],
        // The reviews move below the bike label when both don't fit.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              if (bikeFriendly != null)
                InfoChipWidget(
                  icon: bikeFriendly ? Icons.pedal_bike : Icons.block,
                  label: bikeFriendly
                      ? translations.bike_friendly
                      : translations.no_bikes,
                  background: bikeFriendly
                      ? colors.primaryContainer
                      : colors.surfaceContainerHighest,
                  foreground: bikeFriendly
                      ? colors.onPrimaryContainer
                      : colors.onSurface,
                ),
              _buildReviewsLink(context, locale),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ConditionsSection(trail: trail),
        OfflineMapSection(trail: trail),
        Text(translations.description, style: theme.textTheme.titleMedium),
        const SizedBox(height: 14),
        Text(
          TranslationHelper.getValue(
            trail,
            locale,
            "description",
            fallback: trail["description"]?.toString() ??
                translations.no_description,
          ),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildReviewsLink(BuildContext context, String locale) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final average = TrailHelper.averageRating(trail);
    final count = TrailHelper.reviewCount(trail);

    final String label;
    if (average != null && count != null) {
      final rating = NumberFormat('0.0', locale).format(average);
      label = '$rating · ${translations.review_count(count)}';
    } else {
      label = count == 0 ? translations.reviews_none : translations.reviews;
    }

    return TextButton(
      onPressed: _openReviews,
      style: TextButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurface,
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        textStyle: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star, size: 18, color: theme.colorScheme.secondary),
          const SizedBox(width: 6),
          Flexible(child: Text(label)),
          const Icon(Icons.chevron_right, size: 18),
        ],
      ),
    );
  }

  void _openReviews() => pushScreen(context, TrailReviewsScreen(trail: trail));
}
