import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/views/helpers/app_routes.dart';
import 'package:walk_algarve_app/views/helpers/code_point_limit.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/review_store.dart';
import 'package:walk_algarve_app/views/helpers/trail_helper.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';
import 'package:walk_algarve_app/views/helpers/walk_format.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_reviews/trail_reviews_screen.dart';

/// Sums up a completed walk and offers to publish a review of the trail.
class TrailCompletionScreen extends StatefulWidget {
  const TrailCompletionScreen({
    super.key,
    required this.trail,
    required this.walk,
    required this.walks,
  });

  final Map<String, dynamic> trail;

  /// Already queued to be saved; a published review is added to it.
  final Walk walk;
  final WalkStore walks;

  @override
  State<TrailCompletionScreen> createState() => _TrailCompletionScreenState();
}

class _TrailCompletionScreenState extends State<TrailCompletionScreen> {
  late final ReviewStore _reviews = ReviewStore(
    refreshToken: widget.walks.refreshToken,
  );
  final _comment = TextEditingController();
  int? _rating;
  bool _offline = false;

  /// Null until it is known.
  bool? _reviewed;
  bool _publishing = false;
  PublishOutcome? _outcome;

  /// The sending of the walk with its rating, once started.
  Future<void>? _walkSent;
  bool _openingHistory = false;
  // Held here too, so an expired session doesn't take the review away.
  late final AuthProvider _auth;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>()..holdExpiry();
    _checkConnection();
    _checkEarlierReview();
  }

  @override
  void dispose() {
    _comment.dispose();
    _auth.releaseExpiry();
    super.dispose();
  }

  Future<void> _checkConnection() async {
    final online = await ConnectivityHelper.hasConnection();
    if (mounted) setState(() => _offline = !online);
  }

  Future<void> _checkEarlierReview() async {
    final reviewed = await _reviews.hasReviewed(widget.walk.trailId);
    if (mounted) setState(() => _reviewed = reviewed);
  }

  Future<void> _publish() async {
    final rating = _rating;
    if (rating == null || _publishing) return;
    setState(() {
      _publishing = true;
      _outcome = null;
    });

    final comment = _comment.text.trim();
    // Taken now, as the screen may be gone by the time they are needed.
    final notice = WalkSaveNotice.of(context);
    final walks = widget.walks;

    final outcome = await _reviews.publish(
      widget.walk.trailId,
      rating: rating,
      comment: comment,
    );
    if (outcome == PublishOutcome.published) {
      TrailHelper.addRating(widget.trail, rating);
    }
    // The walk keeps them too, which is what History shows, unless the review
    // was turned down.
    if (outcome == PublishOutcome.published ||
        outcome == PublishOutcome.waiting) {
      final rated = widget.walk.rated(rating: rating, notes: comment);
      final stored = await walks.add(rated);
      _walkSent = notice.send(walks, rated, stored: stored);
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _publishing = false;
      _outcome = outcome;
      if (outcome == PublishOutcome.alreadyReviewed) _reviewed = true;
    });
  }

  Future<void> _viewHistory() async {
    setState(() => _openingHistory = true);
    // So the walk is not listed without its rating, if it can be sent soon.
    await _walkSent?.timeout(const Duration(seconds: 5), onTimeout: () {});
    if (mounted) _replaceWith(const TrailHistoryScreen());
  }

  /// Whether the review is out of the user's hands.
  bool get _done =>
      _outcome == PublishOutcome.published ||
      _outcome == PublishOutcome.waiting;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Leaving now would hide what became of the review.
      canPop: !_publishing,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _done ? _buildConfirmation(context) : _buildSummary(context),
      ),
      // Messages appear above this bar instead of covering the buttons.
      bottomNavigationBar: Padding(
        // The bar doesn't rise with the keyboard by itself.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _buildActions(context),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    void close() => Navigator.pop(context);

    if (_outcome == PublishOutcome.published) {
      return [
        FilledButton(
          onPressed: _openingHistory
              ? null
              : () => _replaceWith(TrailReviewsScreen(trail: widget.trail)),
          child: Text(translations.review_view_reviews),
        ),
        TextButton(
          onPressed: _openingHistory ? null : _viewHistory,
          child: _openingHistory
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(translations.review_view_history),
        ),
      ];
    }
    if (_done || _reviewed == true) {
      return [FilledButton(onPressed: close, child: Text(translations.close))];
    }
    final canPublish = _reviewed == false && _rating != null && !_publishing;
    return [
      // Next to the button, so it is in sight however far the form scrolls.
      Text(
        translations.review_visibility_notice,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: canPublish ? _publish : null,
        child: _publishing
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(translations.review_publish),
      ),
      TextButton(
        onPressed: _publishing ? null : close,
        child: Text(translations.not_now),
      ),
    ];
  }

  void _replaceWith(Widget screen) => replaceWithScreen(context, screen);

  Widget _buildSummary(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTitle(context),
          const SizedBox(height: 16),
          _buildStats(context),
          if (_offline) ...[
            const SizedBox(height: 12),
            OfflineBannerWidget(message: translations.completion_offline),
          ],
          const SizedBox(height: 16),
          ..._buildReview(context),
        ],
      ),
    );
  }

  List<Widget> _buildReview(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return switch (_reviewed) {
      null => const [Center(child: CircularProgressIndicator())],
      true => [
        Text(
          translations.review_already,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
      false => [
        _buildRating(context),
        const SizedBox(height: 12),
        TextField(
          controller: _comment,
          enabled: !_publishing,
          maxLines: 3,
          inputFormatters: [codePointLimit(ReviewStore.maxCommentLength)],
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: translations.review_comment_hint,
          ),
        ),
        if (_outcome == PublishOutcome.failed) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              translations.review_publish_failed,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
      ],
    };
  }

  Widget _buildConfirmation(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final published = _outcome == PublishOutcome.published;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
        child: Column(
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: Icon(published ? Icons.check : Icons.schedule, size: 40),
            ),
            const SizedBox(height: 14),
            Text(
              published
                  ? translations.review_published_title
                  : translations.review_waiting_title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              published
                  ? translations.review_published_body
                  : translations.review_waiting_body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitle(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final name = TranslationHelper.getValue(
      widget.trail,
      Localizations.localeOf(context).languageCode,
      'name',
    );

    return Column(
      children: [
        CircleAvatar(
          radius: 34,
          backgroundColor: theme.colorScheme.primaryContainer,
          foregroundColor: theme.colorScheme.onPrimaryContainer,
          child: const Icon(Icons.check, size: 36),
        ),
        const SizedBox(height: 8),
        Text(
          translations.trail_completed_title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 4),
        Text(
          name,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildStats(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final walk = widget.walk;

    final stats = [
      (
        WalkFormat.distance(walk.distanceKm, locale),
        translations.completion_distance,
      ),
      (
        WalkFormat.duration(walk.endedAt.difference(walk.startedAt)),
        translations.completion_duration,
      ),
      ('${walk.visitedPoiIds.length}', translations.completion_points),
    ];

    // The tiles stay equally tall when a label takes two lines.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (value, label)) in stats.indexed) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: _StatTile(value: value, label: label),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRating(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Column(
      children: [
        Text(
          translations.finish_trail_rating,
          style: theme.textTheme.labelLarge,
        ),
        // Shrinks on narrow screens, where five buttons don't fit.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var star = 1; star <= 5; star++)
                IconButton(
                  tooltip: translations.star_count(star),
                  isSelected: star <= (_rating ?? 0),
                  iconSize: 34,
                  color: theme.colorScheme.outline,
                  selectedIcon: Icon(
                    Icons.star,
                    color: theme.colorScheme.secondary,
                  ),
                  icon: const Icon(Icons.star_border),
                  onPressed: _publishing
                      ? null
                      : () => setState(() => _rating = star),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
