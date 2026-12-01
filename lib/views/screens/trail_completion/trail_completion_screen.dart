import 'dart:async';

import 'package:flutter/material.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/walk_save_notice/walk_save_notice.dart';
import 'package:walk_algarve_app/views/helpers/connectivity_helper.dart';
import 'package:walk_algarve_app/views/helpers/translations_helper.dart';
import 'package:walk_algarve_app/views/helpers/walk_format.dart';
import 'package:walk_algarve_app/views/helpers/walk_store.dart';

/// Sums up a completed walk and asks what the user thought of it.
class TrailCompletionScreen extends StatefulWidget {
  const TrailCompletionScreen({
    super.key,
    required this.trail,
    required this.walk,
    required this.walks,
  });

  final Map<String, dynamic> trail;

  /// Already queued to be saved; a rating or note is added to it.
  final Walk walk;
  final WalkStore walks;

  @override
  State<TrailCompletionScreen> createState() => _TrailCompletionScreenState();
}

class _TrailCompletionScreenState extends State<TrailCompletionScreen> {
  final _notes = TextEditingController();
  int? _rating;
  bool _offline = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _checkConnection();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _checkConnection() async {
    final online = await ConnectivityHelper.hasConnection();
    if (mounted) setState(() => _offline = !online);
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;

    final notes = _notes.text.trim();
    if (_rating != null || notes.isNotEmpty) {
      final notice = WalkSaveNotice.of(context);
      final rated = widget.walk.rated(rating: _rating, notes: notes);
      final stored = await widget.walks.add(rated);
      unawaited(notice.send(widget.walks, rated, stored: stored));
    }

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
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
              _buildRating(context),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: translations.finish_trail_notes_hint,
                ),
              ),
            ],
          ),
        ),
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
              children: [
                FilledButton(onPressed: _save, child: Text(translations.save)),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(translations.not_now),
                ),
              ],
            ),
          ),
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
                  onPressed: () => setState(() => _rating = star),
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
