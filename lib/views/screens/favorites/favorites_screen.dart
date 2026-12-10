import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/app_snack_bar/app_snack_bar.dart';
import 'package:walk_algarve_app/views/components/list_skeleton/list_skeleton_widget.dart';
import 'package:walk_algarve_app/views/components/custom_appbar/custom_appbar_widget.dart';
import 'package:walk_algarve_app/views/components/empty_state/empty_state_widget.dart';
import 'package:walk_algarve_app/views/components/load_failure/load_failure_widget.dart';
import 'package:walk_algarve_app/views/components/offline_banner/offline_banner_widget.dart';
import 'package:walk_algarve_app/views/components/trail_card/trail_card_widget.dart';
import 'package:walk_algarve_app/views/context/auth_provider.dart';
import 'package:walk_algarve_app/data/stores/favorite_trails_store.dart';
import 'package:walk_algarve_app/data/stores/favorites_store.dart';

/// The user's favorite trails, newest favorite first.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.visible = true});

  /// False while another tab is shown: nothing is read until it is first
  /// shown, and again on each return.
  final bool visible;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final FavoritesStore _favorites;
  late final FavoriteTrailsStore _store;
  FavoriteTrailsResult? _result;
  int _reading = 0;

  /// Removed since the latest reading began, which may not know of it.
  final _removed = <Object?>{};

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _favorites = FavoritesStore(refreshToken: auth.tryRefreshAccessToken);
    _store = FavoriteTrailsStore(
      ensureFreshToken: auth.ensureFreshToken,
      refreshToken: auth.tryRefreshAccessToken,
      favorites: _favorites,
    );
    if (widget.visible) _load();
  }

  @override
  void didUpdateWidget(FavoritesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _load();
  }

  Future<void> _load() async {
    // Only the latest reading counts, whatever order the replies come in.
    final reading = ++_reading;
    _removed.clear();
    final result = await _store.load();
    if (!mounted || reading != _reading) return;
    result.trails?.removeWhere((t) => _removed.contains(t['id']));
    setState(() => _result = result);
    await _save();
  }

  void _retry() {
    setState(() => _result = null);
    _load();
  }

  Future<void> _save() async {
    final trails = _result?.trails;
    if (trails != null) await _store.save(trails);
  }

  Future<void> _remove(Map<String, dynamic> trail) async {
    final trailId = trail['id'];
    final shown = _result!.trails!;
    final index = shown.indexOf(trail);
    _removed.add(trailId);
    setState(() => shown.remove(trail));
    await _save();

    final outcome = await _favorites.setFavorite(trailId, false);

    if (!mounted) return;
    if (outcome == FavoriteOutcome.rejected) {
      await _restore(trail, index);
      return;
    }

    final translations = AppLocalizations.of(context)!;
    showAppSnackBar(
      context,
      switch (outcome) {
        FavoriteOutcome.saved => translations.favorite_removed,
        FavoriteOutcome.queued => translations.favorite_removed_offline,
        _ => translations.session_expired,
      },
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _restore(Map<String, dynamic> trail, int index) async {
    final current = _result?.trails;
    if (current != null && !current.any((t) => t['id'] == trail['id'])) {
      setState(() => current.insert(min(index, current.length), trail));
      await _save();
    }
    // A reading begun before the refusal would still leave the trail out.
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final translations = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBarWidget(title: translations.favorites),
      body: _body(translations),
    );
  }

  Widget _body(AppLocalizations translations) {
    final result = _result;
    if (result == null) {
      // Nothing is being read under a tab nobody has opened.
      return widget.visible
          ? const ListSkeletonWidget.cards(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
            )
          : const SizedBox.shrink();
    }

    // Retrying with the same session would fail again.
    if (result.status == FavoriteTrailsStatus.sessionExpired) {
      return LoadFailureWidget(message: translations.session_expired);
    }

    final offline = result.status == FavoriteTrailsStatus.offline;
    final trails = result.trails;
    if (trails == null) {
      return LoadFailureWidget(
        message: offline
            ? translations.favorites_offline_empty
            : translations.favorites_error,
        icon: offline ? Icons.wifi_off : Icons.error_outline,
        onRetry: _retry,
      );
    }

    final notice = switch (result.status) {
      FavoriteTrailsStatus.offline => translations.offline_saved_data,
      FavoriteTrailsStatus.failed => translations.favorites_refresh_failed,
      _ => null,
    };
    final banner = notice == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: OfflineBannerWidget(message: notice),
          );

    if (trails.isEmpty) {
      return Column(
        children: [
          if (banner != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: banner,
            ),
          Expanded(
            child: EmptyStateWidget(
              icon: Icons.favorite_border,
              title: translations.favorites_empty,
            ),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        children: [
          ?banner,
          for (final trail in trails)
            TrailCardWidget(
              trail,
              key: ValueKey(trail['id']),
              onFavoritePressed: () => _remove(trail),
            ),
        ],
      ),
    );
  }
}
