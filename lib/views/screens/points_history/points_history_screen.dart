import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/load_failure/load_failure_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/models/achievements.dart';
import 'package:walk_algarve_app/data/stores/achievements_store.dart';

/// Every points entry of the user, newest first, read a page at a time.
class PointsHistoryScreen extends StatefulWidget {
  const PointsHistoryScreen({super.key});

  @override
  State<PointsHistoryScreen> createState() => _PointsHistoryScreenState();
}

class _PointsHistoryScreenState extends State<PointsHistoryScreen> {
  late final AchievementsStore _store = AchievementsStore(
    refreshToken: context.read<AuthProvider>().tryRefreshAccessToken,
  );
  AchievementsStatus? _status;
  final List<PointsEntry> _entries = [];
  int? _nextBefore;
  bool _loadingMore = false;
  bool _hasPage = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = null);
    final result = await _store.loadPoints();
    if (!mounted) return;
    setState(() {
      _status = result.status;
      _entries
        ..clear()
        ..addAll(result.page?.entries ?? const []);
      _nextBefore = result.page?.nextBefore;
      _hasPage = result.page != null;
    });
  }

  Future<void> _loadMore() async {
    final before = _nextBefore;
    if (before == null || _loadingMore) return;
    setState(() {
      _loadingMore = true;
    });
    final result = await _store.loadPoints(before: before);
    if (!mounted) return;
    final page = result.page;
    setState(() {
      _loadingMore = false;
      if (page == null) {
        return;
      }
      _entries.addAll(page.entries);
      _nextBefore = page.nextBefore;
    });
    if (page == null) {
      showAppSnackBar(
        context,
        AppLocalizations.of(context)!.points_load_more_failed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final balance = context.read<AchievementsProvider>().result?.data?.balance;
    return Scaffold(
      appBar: CustomAppBarWidget(
        title: t.points_screen_title,
        subtitle: balance == null ? null : t.points_total(balance),
      ),
      body: _body(t),
    );
  }

  Widget _body(AppLocalizations t) {
    final status = _status;
    if (status == null) return const CenteredSpinner();
    if (status == AchievementsStatus.sessionExpired) {
      return LoadFailureWidget(message: t.session_expired);
    }
    if (!_hasPage) {
      return status == AchievementsStatus.offline
          ? LoadFailureWidget(
              message: t.points_history_offline_empty,
              onRetry: _load,
              icon: Icons.wifi_off,
            )
          : LoadFailureWidget(message: t.points_history_error, onRetry: _load);
    }
    if (_entries.isEmpty) {
      return EmptyStateWidget(
        icon: Icons.receipt_long,
        title: t.points_history_empty,
        body: t.points_history_empty_body,
      );
    }
    final notice = switch (status) {
      AchievementsStatus.offline => t.offline_saved_data,
      AchievementsStatus.failed => t.achievements_refresh_failed,
      _ => null,
    };
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OfflineBannerWidget(message: notice),
          ),
        for (final entry in _entries) _EntryTile(entry: entry),
        if (_nextBefore != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _loadingMore
                ? const CenteredSpinner()
                : TextButton(
                    onPressed: _loadMore,
                    child: Text(t.points_load_more),
                  ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            t.points_footer_note,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final PointsEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final colors = Theme.of(context).colorScheme;
    final date = DateFormat.yMMMd(locale).format(entry.earnedAt.toLocal());

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(switch (entry.kind) {
          PointsKind.poiFirstVisit => t.points_kind_poi_first_visit,
          PointsKind.trailCompletion => t.points_kind_trail_completion,
          PointsKind.reportConfirmed => t.points_kind_report_confirmed,
          PointsKind.other => t.points_kind_other,
        }),
        subtitle: Text(
          [if (entry.trailName.isNotEmpty) entry.trailName, date].join(' · '),
        ),
        trailing: Text(
          t.points_amount(entry.points),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: colors.tertiary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
