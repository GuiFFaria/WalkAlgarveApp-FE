import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/info_chip/info_chip_widget.dart';
import 'package:walk_algarve_app/views/components/load_failure/load_failure_widget.dart';
import 'package:walk_algarve_app/views/components/star_rating/star_rating_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/data/stores/review_store.dart';
import 'package:walk_algarve_app/utils/trail_helper.dart';
import 'package:walk_algarve_app/utils/translations_helper.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// The reviews of one trail, the user's own first.
class TrailReviewsScreen extends StatefulWidget {
  const TrailReviewsScreen({super.key, required this.trail});

  /// Its review summary is updated when the whole list is read.
  final Map<String, dynamic> trail;

  @override
  State<TrailReviewsScreen> createState() => _TrailReviewsScreenState();
}

class _TrailReviewsScreenState extends State<TrailReviewsScreen> {
  late final ReviewStore _store = ReviewStore(
    refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
  );
  ReviewsResult? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await _store.load(widget.trail['id']);
    // A shorter list than the limit is the whole one, and newer than the
    // summary that came with the trail.
    if (result.status == ReviewsStatus.loaded &&
        result.reviews.length < ReviewStore.listLimit) {
      TrailHelper.setReviewSummary(widget.trail, [
        for (final review in result.reviews) review.rating,
      ]);
    }
    if (mounted) setState(() => _result = result);
  }

  void _retry() {
    setState(() => _result = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBarWidget(title: translations.reviews),
      body: SafeArea(top: false, child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final result = _result;
    if (result == null) {
      return const CenteredSpinner();
    }

    switch (result.status) {
      case ReviewsStatus.offline:
        return LoadFailureWidget(
          message: translations.reviews_offline,
          onRetry: _retry,
          icon: Icons.wifi_off,
        );
      case ReviewsStatus.failed:
        return LoadFailureWidget(
          message: translations.reviews_error,
          onRetry: _retry,
        );
      case ReviewsStatus.loaded:
        if (result.reviews.isEmpty) {
          return EmptyStateWidget(
            icon: Icons.star_border,
            title: translations.reviews_none,
            body: translations.reviews_empty_body,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                TranslationHelper.getValue(
                  widget.trail,
                  Localizations.localeOf(context).languageCode,
                  'name',
                  fallback: translations.untitled_trail,
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            _buildSummary(context, result.reviews),
            for (final review in result.reviews) _ReviewCard(review),
          ],
        );
    }
  }

  Widget _buildSummary(BuildContext context, List<TrailReview> reviews) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    // From the trail, which covers reviews beyond those listed.
    final count = TrailHelper.reviewCount(widget.trail) ?? reviews.length;
    final average =
        TrailHelper.averageRating(widget.trail) ??
        reviews.fold(0, (sum, r) => sum + r.rating) / reviews.length;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        // The stars move below the average when large text needs the room.
        child: Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              NumberFormat('0.0', locale).format(average),
              style: theme.textTheme.headlineMedium?.copyWith(fontSize: 44),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StarRatingWidget(rating: average.round()),
                const SizedBox(height: 4),
                Text(
                  translations.reviews_average(
                    translations.review_count(count),
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(this.review);

  final TrailReview review;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = Localizations.localeOf(context).languageCode;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: review.isOwn
          ? AppTheme.corners(
              20,
              side: BorderSide(color: colors.primary, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The date moves below a long name.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                if (review.isOwn)
                  InfoChipWidget(
                    label: translations.review_yours,
                    background: colors.primaryContainer,
                    foreground: colors.onPrimaryContainer,
                  )
                else
                  Text(
                    review.authorHidden
                        ? translations.hidden_author
                        : review.author,
                    style: theme.textTheme.titleMedium,
                  ),
                Text(
                  DateFormat.yMMMd(locale).format(review.createdAt.toLocal()),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: StarRatingWidget(rating: review.rating),
            ),
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(review.comment, style: theme.textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}
