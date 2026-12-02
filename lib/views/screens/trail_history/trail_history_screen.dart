import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/views/helpers/trail_history_store.dart';
import 'package:walk_algarve_app/views/helpers/walk_format.dart';

/// Every walk the user has made, newest first, finished or not.
class TrailHistoryScreen extends StatefulWidget {
  const TrailHistoryScreen({super.key, this.visible = true});

  /// False while another tab is shown; the history is read again on return.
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
    _load();
  }

  @override
  void didUpdateWidget(TrailHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _load();
  }

  Future<void> _load() async {
    // Only the latest reading counts, whatever order the replies come in.
    final reading = ++_reading;
    // A reload keeps the list on screen until the new one is in.
    final result = await _store.load();
    if (!mounted || reading != _reading) return;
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
      return const Center(child: CircularProgressIndicator());
    }

    final history = result.history;
    switch (result.status) {
      case HistoryStatus.sessionExpired:
        return _Failure(message: translations.session_expired, onRetry: _retry);
      case HistoryStatus.failed:
        return _Failure(
          message: translations.trail_history_error,
          onRetry: _retry,
        );
      case HistoryStatus.offline when history == null:
        return _Failure(
          message: translations.trail_history_offline_empty,
          onRetry: _retry,
          icon: Icons.wifi_off,
        );
      case HistoryStatus.offline || HistoryStatus.loaded:
        if (history!.walks.isEmpty) {
          return EmptyStateWidget(
            icon: Icons.history,
            title: translations.trail_history_empty,
          );
        }
        return _WalkList(
          history: history,
          offline: result.status == HistoryStatus.offline,
        );
    }
  }
}

class _Failure extends StatelessWidget {
  const _Failure({
    required this.message,
    required this.onRetry,
    this.icon = Icons.error_outline,
  });

  final String message;
  final VoidCallback onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: EmptyStateWidget(icon: icon, title: message)),
        TextButton(
          onPressed: onRetry,
          child: Text(AppLocalizations.of(context)!.retry),
        ),
      ],
    );
  }
}

class _WalkList extends StatelessWidget {
  const _WalkList({required this.history, required this.offline});

  final TrailHistory history;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (offline)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OfflineBannerWidget(message: translations.offline_saved_data),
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
        subtitle: Text(details),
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
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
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
