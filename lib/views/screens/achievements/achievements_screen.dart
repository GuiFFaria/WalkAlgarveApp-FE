import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/centered_spinner/centered_spinner_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/load_failure/load_failure_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/models/achievements.dart';
import 'package:walk_algarve_app/data/stores/achievements_store.dart';
import 'package:walk_algarve_app/utils/app_routes.dart';
import 'package:walk_algarve_app/views/screens/achievements/components/badge_celebration.dart';
import 'package:walk_algarve_app/views/screens/achievements/components/badges_section.dart';
import 'package:walk_algarve_app/views/screens/achievements/components/passport_section.dart';
import 'package:walk_algarve_app/views/screens/points_history/points_history_screen.dart';

/// The user's points, badges and passport stamps.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late final AchievementsProvider _provider = context
      .read<AchievementsProvider>();
  bool _reading = true;
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    _provider.addListener(_celebrate);
    _load();
  }

  @override
  void dispose() {
    _provider.removeListener(_celebrate);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _reading = true);
    await _provider.refresh();
    if (!mounted) return;
    setState(() => _reading = false);
    _celebrate();
  }

  Future<void> _celebrate() async {
    if (_celebrating || !mounted) return;
    _celebrating = true;
    try {
      while (_provider.pending.isNotEmpty) {
        if (!mounted) break;
        final badge = _provider.pending.first;
        final userId = _provider.userId;
        await showBadgeCelebration(context, badge);
        await _provider.acknowledge(badge, userId);
        if (!mounted) break;
      }
    } finally {
      _celebrating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final result = context.watch<AchievementsProvider>().result;

    return Scaffold(
      appBar: CustomAppBarWidget(title: t.achievements_screen_title),
      body: _body(t, result),
    );
  }

  Widget _body(AppLocalizations t, AchievementsResult? result) {
    if (result == null) {
      return _reading
          ? const CenteredSpinner()
          : LoadFailureWidget(message: t.achievements_error, onRetry: _load);
    }
    final data = result.data;
    switch (result.status) {
      case AchievementsStatus.sessionExpired:
        // Retrying with the same session would fail again.
        return LoadFailureWidget(message: t.session_expired);
      case AchievementsStatus.failed when data == null:
        return LoadFailureWidget(message: t.achievements_error, onRetry: _load);
      case AchievementsStatus.offline when data == null:
        return LoadFailureWidget(
          message: t.achievements_offline_empty,
          onRetry: _load,
          icon: Icons.wifi_off,
        );
      case AchievementsStatus.offline ||
          AchievementsStatus.failed ||
          AchievementsStatus.loaded:
        return _Content(
          data: data!,
          notice: switch (result.status) {
            AchievementsStatus.offline => t.offline_saved_data,
            AchievementsStatus.failed => t.achievements_refresh_failed,
            _ => null,
          },
        );
    }
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.data, this.notice});

  final Achievements data;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
      child: Text(text, style: theme.textTheme.titleLarge),
    );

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
            child: OfflineBannerWidget(message: notice!),
          ),
        _PointsCard(data: data),
        if (data.isEmpty) _HowToEarn(cap: data.dailyCap),
        heading(t.passport_title),
        PassportSection(stamps: data.passport),
        heading(t.badges_title),
        BadgesSection(achievements: data),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.data});

  final Achievements data;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      color: colors.primaryContainer,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => pushScreen(context, const PointsHistoryScreen()),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.points_total(data.balance),
                style: textTheme.headlineMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t.points_today(data.todayEarned, data.dailyCap),
                style: textTheme.bodySmall?.copyWith(color: colors.primary),
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  text: '${t.achievements_rewards_note} ',
                  children: [
                    TextSpan(
                      text: t.points_see_history,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                style: textTheme.bodyMedium?.copyWith(color: colors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HowToEarn extends StatelessWidget {
  const _HowToEarn({required this.cap});

  final int cap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.achievements_how_title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t.achievements_how_body(cap),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
