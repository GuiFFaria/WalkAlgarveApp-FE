import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/list_skeleton/list_skeleton_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/load_failure/load_failure_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/star_rating/star_rating_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/data/stores/trail_history_store.dart';
import 'package:walk_algarve_app/utils/walk_format.dart';
import 'package:walk_algarve_app/views/theme/app_theme.dart';

/// Every walk the user has made, newest first, finished or not.
class TrailHistoryScreen extends StatefulWidget {
  const TrailHistoryScreen({super.key, this.visible = true});

  /// False while another tab is shown: nothing is read until it is first
  /// shown, and again on each return.
  final bool visible;

  @override
  State<TrailHistoryScreen> createState() => _TrailHistoryScreenState();
}

class _TrailHistoryScreenState extends State<TrailHistoryScreen> {
  late final TrailHistoryStore _store = TrailHistoryStore(
    refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
  );
  HistoryResult? _result;
  int _reading = 0;

  @override
  void initState() {
    super.initState();
    if (widget.visible) _load();
  }

  @override
  void didUpdateWidget(TrailHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _load();
  }

  Future<void> _load() async {
    // Only the latest reading counts, whatever order the replies come in.
    final reading = ++_reading;
    var result = await _store.load();
    if (!mounted || reading != _reading) return;
    // A reload that fails keeps the list already on screen.
    final shown = _result?.history;
    if (result.history == null && shown != null) {
      final status = result.status;
      if (status == HistoryStatus.failed || status == HistoryStatus.offline) {
        result = HistoryResult(status, shown);
      }
    }
    setState(() => _result = result);
  }

  void _retry() {
    setState(() => _result = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBarWidget(title: translations.history),
      body: _body(translations),
    );
  }

  Widget _body(AppLocalizations translations) {
    final result = _result;
    if (result == null) {
      // Nothing is being read under a tab nobody has opened.
      return widget.visible
          ? const ListSkeletonWidget.rows()
          : const SizedBox.shrink();
    }

    final history = result.history;
    switch (result.status) {
      case HistoryStatus.sessionExpired:
        // Retrying with the same session would fail again.
        return LoadFailureWidget(message: translations.session_expired);
      case HistoryStatus.failed when history == null:
        return LoadFailureWidget(
          message: translations.trail_history_error,
          onRetry: _retry,
        );
      case HistoryStatus.offline when history == null:
        return LoadFailureWidget(
          message: translations.trail_history_offline_empty,
          onRetry: _retry,
          icon: Icons.wifi_off,
        );
      case HistoryStatus.offline ||
          HistoryStatus.failed ||
          HistoryStatus.loaded:
        if (history!.walks.isEmpty) {
          return EmptyStateWidget(
            icon: Icons.history,
            title: translations.trail_history_empty,
          );
        }
        return _WalkList(
          history: history,
          notice: switch (result.status) {
            HistoryStatus.offline => translations.offline_saved_data,
            HistoryStatus.failed => translations.trail_history_refresh_failed,
            _ => null,
          },
        );
    }
  }
}

class _WalkList extends StatelessWidget {
  const _WalkList({required this.history, this.notice});

  final TrailHistory history;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OfflineBannerWidget(message: notice!),
          ),
        for (final walk in history.walks)
          _WalkTile(
            title: history.trailName(
              walk,
              locale,
              translations.untitled_trail,
            ),
            walk: walk,
            locale: locale,
          ),
      ],
    );
  }
}

class _WalkTile extends StatelessWidget {
  const _WalkTile({
    required this.title,
    required this.walk,
    required this.locale,
  });

  final String title;
  final TrailWalk walk;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final distance = walk.distanceKm;
    final minutes = walk.durationMin;
    final details = [
      DateFormat.yMMMd(locale).format(walk.visitedAt.toLocal()),
      if (distance != null) WalkFormat.distance(distance, locale),
      if (minutes != null) WalkFormat.duration(Duration(minutes: minutes)),
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(details),
            if (walk.rating case final rating?) ...[
              const SizedBox(height: 4),
              StarRatingWidget(rating: rating),
            ],
            if (walk.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(walk.notes),
            ],
          ],
        ),
        trailing: _StatusBadge(
          completed: walk.completed,
          label: walk.completed
              ? translations.completed
              : translations.trail_history_incomplete,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.completed, required this.label});

  final bool completed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = completed
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;
    final foreground = completed
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: background,
        shape: AppTheme.corners(12),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
