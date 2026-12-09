import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/utils/app_routes.dart';
import 'package:walk_algarve_app/utils/code_point_limit.dart';
import 'package:walk_algarve_app/services/connectivity_helper.dart';
import 'package:walk_algarve_app/data/stores/review_store.dart';
import 'package:walk_algarve_app/utils/trail_helper.dart';
import 'package:walk_algarve_app/data/stores/walk_store.dart';
import 'package:walk_algarve_app/views/screens/trail_history/trail_history_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_reviews/trail_reviews_screen.dart';

import 'package:walk_algarve_app/views/screens/trail_completion/components/completion_widgets.dart';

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
    if (mounted) replaceWithScreen(context, const TrailHistoryScreen());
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
        child: _done
            ? CompletionConfirmation(
                published: _outcome == PublishOutcome.published,
              )
            : _buildSummary(context),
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
              : () => replaceWithScreen(
                  context,
                  TrailReviewsScreen(trail: widget.trail),
                ),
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

  Widget _buildSummary(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CompletionTitle(trail: widget.trail),
          const SizedBox(height: 16),
          CompletionStats(walk: widget.walk),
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
      null => const [CenteredSpinner()],
      true => [
        Text(
          translations.review_already,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
      false => [
        RatingPicker(
          rating: _rating,
          enabled: !_publishing,
          onChanged: (star) => setState(() => _rating = star),
        ),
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
}
