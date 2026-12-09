import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/load_failure/load_failure_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/context/achievements_provider.dart';
import 'package:walk_algarve_app/views/helpers/achievements.dart';
import 'package:walk_algarve_app/views/helpers/achievements_store.dart';
import 'package:walk_algarve_app/views/screens/achievements/badge_celebration.dart';
import 'package:walk_algarve_app/views/screens/achievements/badges_section.dart';
import 'package:walk_algarve_app/views/screens/achievements/passport_section.dart';
import 'package:walk_algarve_app/views/screens/achievements/points_history_screen.dart';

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
      appBar: CustomAppBarWidget(title: t.achievements_title),
      body: _body(t, result),
    );
  }

  Widget _body(AppLocalizations t, AchievementsResult? result) {
    if (result == null) {
      return _reading
          ? const Center(child: CircularProgressIndicator())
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
      padding: const EdgeInsets.all(16),
      children: [
        if (notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OfflineBannerWidget(message: notice!),
          ),
        _PointsCard(data: data),
        if (data.isEmpty) _HowToEarn(cap: data.dailyCap),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.receipt_long),
            title: Text(t.points_history),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PointsHistoryScreen()),
            ),
          ),
        ),
        heading(t.badges_title),
        BadgesSection(achievements: data),
        heading(t.passport_title),
        PassportSection(stamps: data.passport),
        const SizedBox(height: 16),
        Text(
          t.achievements_rewards_note,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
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
    final locale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final number = NumberFormat.decimalPattern(locale);
    final cap = data.dailyCap;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              number.format(data.balance),
              style: theme.textTheme.displayMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(t.points_balance_label, style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: cap == 0 ? 0 : (data.todayEarned / cap).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t.points_today(data.todayEarned, cap),
              style: theme.textTheme.bodySmall,
            ),
          ],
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
